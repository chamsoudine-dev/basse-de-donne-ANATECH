import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../container/container.dart';
import '../engine/database.dart';
import '../engine/query.dart';
import '../engine/schema.dart';
import '../engine/types.dart';
import '../errors.dart';
import '../util/text_writer.dart';
import 'csv.dart';
import 'xlsx.dart';

enum ExportFormat { csv, xlsx, json }

class ExportResult {
  ExportResult(this.path, this.rows, this.tables);
  final String path;
  final int rows;
  final int tables;
}

/// ANATECH EXCEL BRIDGE — export side.
class ExportEngine {
  static const jsonFormat = 'anatech.export';
  static const jsonVersion = 1;

  static List<String> _headers(TableDef def, bool withSystem) => [
    if (withSystem) ...['_id', '_version', '_created_at', '_updated_at'],
    for (final c in def.columns) c.name,
  ];

  static Object? _xlsxValue(ColumnDef c, Object? v) {
    if (v == null) return null;
    switch (c.type) {
      case FieldType.decimal:
        final s = v as String;
        return s.replaceAll(RegExp(r'[-.]'), '').length <= 15 ? double.parse(s) : s;
      case FieldType.date:
        return DateTime.parse('${v}T00:00:00Z');
      case FieldType.datetime:
        return DateTime.parse(v as String);
      case FieldType.json:
        return jsonEncode(v);
      case FieldType.blob:
        return base64Encode(v as List<int>);
      default:
        return v;
    }
  }

  static Object? _textValue(ColumnDef c, Object? v) {
    if (v == null) return null;
    if (c.type == FieldType.json) return jsonEncode(v);
    if (c.type == FieldType.blob) return base64Encode(v as List<int>);
    return v;
  }

  static Object? _jsonValue(ColumnDef c, Object? v) =>
      v is List<int> && c.type == FieldType.blob ? base64Encode(v) : v;

  static List<Object?> _row(
    TableDef def,
    Record r,
    bool withSystem,
    Object? Function(ColumnDef, Object?) conv,
  ) => [
    if (withSystem) ...[r.id, r.version, r.createdAt, r.updatedAt],
    for (final c in def.columns) conv(c, r[c.name]),
  ];

  /// Exports one table (optionally filtered) to CSV, XLSX or JSON.
  static Future<ExportResult> exportTable(
    AnatechDatabase db,
    String table,
    String path,
    ExportFormat format, {
    List<Filter> where = const [],
    bool includeSystemColumns = true,
    String csvDelimiter = ',',
    bool protectFormulas = true,
  }) async {
    final def = db.table(table);
    var n = 0;
    Directory(p.dirname(path)).createSync(recursive: true);
    switch (format) {
      case ExportFormat.csv:
        final sink = SyncTextWriter(path);
        try {
          Csv.write(sink, [_headers(def, includeSystemColumns)], delimiter: csvDelimiter);
          for (final r in db.scan(table, where: where)) {
            sink.write(
              Csv.encodeRow(
                _row(def, r, includeSystemColumns, _textValue),
                delimiter: csvDelimiter,
                protectFormulas: protectFormulas,
              ),
            );
            sink.write('\r\n');
            n++;
          }
        } finally {
          sink.close();
        }
      case ExportFormat.xlsx:
        final w = XlsxWriter(path)..beginSheet(def.label ?? table);
        w.addRow(_headers(def, includeSystemColumns), header: true);
        for (final r in db.scan(table, where: where)) {
          w.addRow(_row(def, r, includeSystemColumns, _xlsxValue));
          n++;
        }
        await w.close();
      case ExportFormat.json:
        final sink = SyncTextWriter(path);
        try {
          sink.write('[');
          for (final r in db.scan(table, where: where)) {
            if (n > 0) sink.write(',');
            sink.write('\n');
            sink.write(
              jsonEncode({
                if (includeSystemColumns) ...{
                  '_id': r.id,
                  '_version': r.version,
                  '_created_at': r.createdAt,
                  '_updated_at': r.updatedAt,
                },
                for (final c in def.columns) c.name: _jsonValue(c, r[c.name]),
              }),
            );
            n++;
          }
          sink.write('\n]\n');
        } finally {
          sink.close();
        }
    }
    db.audit('export.table', table, {'format': format.name, 'rows': n});
    return ExportResult(path, n, 1);
  }

  /// Exports the whole database: XLSX (one sheet per table + "_schema") or
  /// JSON (schema with relations + data, re-importable with
  /// [importDatabaseJson]).
  static Future<ExportResult> exportDatabase(
    AnatechDatabase db,
    String path,
    ExportFormat format,
  ) async {
    final tables = orderByDependencies(db.tables);
    var rows = 0;
    Directory(p.dirname(path)).createSync(recursive: true);
    if (format == ExportFormat.xlsx) {
      final w = XlsxWriter(path);
      w.beginSheet('_schema');
      w.addRow([
        'table',
        'column',
        'type',
        'required',
        'unique',
        'references',
        'on_delete',
        'scale',
      ], header: true);
      for (final t in tables) {
        for (final c in t.columns) {
          w.addRow([
            t.name,
            c.name,
            c.type.name,
            c.required,
            c.unique,
            c.references?.table,
            c.references?.onDelete.name,
            c.type == FieldType.decimal ? c.scale : null,
          ]);
        }
      }
      for (final t in tables) {
        w.beginSheet(t.name);
        w.addRow(_headers(t, true), header: true);
        for (final r in db.scan(t.name)) {
          w.addRow(_row(t, r, true, _xlsxValue));
          rows++;
        }
      }
      await w.close();
    } else if (format == ExportFormat.json) {
      final sink = SyncTextWriter(path);
      try {
        sink.write(
          '{"format":"$jsonFormat","version":$jsonVersion,'
          '"exportedAt":${jsonEncode(nowIso())},"schema":',
        );
        sink.write(jsonEncode([for (final t in tables) t.toJson()]));
        sink.write(',"data":{');
        var first = true;
        for (final t in tables) {
          if (!first) sink.write(',');
          first = false;
          sink.write('\n${jsonEncode(t.name)}:[');
          var n = 0;
          for (final r in db.scan(t.name)) {
            if (n++ > 0) sink.write(',');
            sink.write('\n');
            sink.write(
              jsonEncode({
                '_id': r.id,
                for (final c in t.columns) c.name: _jsonValue(c, r[c.name]),
              }),
            );
            rows++;
          }
          sink.write(']');
        }
        sink.write('}}\n');
      } finally {
        sink.close();
      }
    } else {
      invalidArg('Use exportTable for CSV (one file per table)');
    }
    db.audit('export.database', path, {'format': format.name, 'rows': rows});
    return ExportResult(path, rows, tables.length);
  }

  /// Exports every table as one CSV file in [directory].
  static Future<ExportResult> exportDatabaseCsv(AnatechDatabase db, String directory) async {
    var rows = 0;
    for (final t in db.tables) {
      rows += (await exportTable(
        db,
        t.name,
        p.join(directory, '${t.name}.csv'),
        ExportFormat.csv,
      )).rows;
    }
    return ExportResult(directory, rows, db.tables.length);
  }

  /// Recreates tables and records (ids preserved) from a JSON export into an
  /// empty or compatible database, in one transaction.
  static int importDatabaseJson(AnatechDatabase db, String path) {
    final j = (jsonDecode(File(path).readAsStringSync()) as Map).cast<String, Object?>();
    if (j['format'] != jsonFormat) {
      throw AnatechException(AnatechErrorCode.formatError, 'Not an ANATECH JSON export');
    }
    if ((j['version'] as int) > jsonVersion) {
      throw AnatechException(AnatechErrorCode.unsupportedVersion, 'Export is too new');
    }
    final schema = [for (final t in (j['schema'] as List)) TableDef.fromJson((t as Map).cast())];
    final data = (j['data'] as Map).cast<String, Object?>();
    var n = 0;
    db.transaction(() {
      for (final t in orderByDependencies(schema)) {
        if (!db.hasTable(t.name)) db.createTable(t);
      }
      for (final t in orderByDependencies(schema)) {
        for (final row in (data[t.name] as List? ?? const [])) {
          final m = Map<String, Object?>.of((row as Map).cast());
          final id = m.remove('_id') as String?;
          db.insert(t.name, m, id: id, lenient: true);
          n++;
        }
      }
      db.audit('import.database', path, {'rows': n});
    });
    return n;
  }

  /// Tables sorted so that referenced tables come first.
  static List<TableDef> orderByDependencies(List<TableDef> tables) {
    final byName = {for (final t in tables) t.name: t};
    final out = <TableDef>[];
    final state = <String, int>{};
    void visit(TableDef t) {
      if (state[t.name] == 2) return;
      if (state[t.name] == 1) return; // cycle: keep current order
      state[t.name] = 1;
      for (final c in t.columns) {
        final ref = c.references?.table;
        if (ref != null && ref != t.name && byName[ref] != null) visit(byName[ref]!);
      }
      state[t.name] = 2;
      out.add(t);
    }

    for (final t in tables) {
      visit(t);
    }
    return out;
  }

  /// Copies the files linked to records of [table] into
  /// `<directory>/<table>/<recordId>/`.
  static Future<int> exportMedia(AfdbContainer c, String table, String directory) async {
    var n = 0;
    for (final r in c.db.scan(table)) {
      for (final f in c.files.filesOf(table, r.id)) {
        await c.files.exportFile(f.id, p.join(directory, table, r.id));
        n++;
      }
    }
    return n;
  }
}
