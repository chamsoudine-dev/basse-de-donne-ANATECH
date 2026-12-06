import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../engine/database.dart';
import '../engine/query.dart';
import '../engine/schema.dart';
import '../engine/types.dart';
import '../errors.dart';
import '../util/identifiers.dart';
import 'csv.dart';
import 'xlsx.dart';

enum ImportFormat { csv, xlsx, json }

/// A tabular source (CSV, XLSX sheet, JSON array of objects).
abstract class ImportSource {
  ImportFormat get format;
  List<String> get sheets => const [];

  /// Raw rows, header row included when present.
  Iterable<List<Object?>> rows({String? sheet});
  void close() {}

  static ImportSource open(String path, {String? csvDelimiter}) {
    final ext = p.extension(path).toLowerCase();
    if (!File(path).existsSync()) {
      throw AnatechException(AnatechErrorCode.notFound, 'File not found: $path');
    }
    return switch (ext) {
      '.csv' || '.txt' || '.tsv' => CsvSource(path, delimiter: csvDelimiter),
      '.xlsx' => XlsxSource(path),
      '.json' => JsonSource(path),
      _ => throw AnatechException(
        AnatechErrorCode.formatError,
        'Unsupported import format "$ext" (use .xlsx, .csv or .json)',
      ),
    };
  }
}

class CsvSource extends ImportSource {
  CsvSource(this.path, {this.delimiter});
  final String path;
  final String? delimiter;
  @override
  ImportFormat get format => ImportFormat.csv;

  @override
  Iterable<List<Object?>> rows({String? sheet}) sync* {
    final raf = File(path).openSync();
    try {
      final head = raf.readSync(8192);
      var d = delimiter ?? Csv.detectDelimiter(utf8.decode(head, allowMalformed: true));
      if (p.extension(path).toLowerCase() == '.tsv') d = '\t';
      raf.setPositionSync(0);
      final parser = CsvParser(d);
      final decoder = const Utf8Decoder(allowMalformed: true);
      final out = <List<String>>[];
      final sink = decoder.startChunkedConversion(_StringSink((s) => parser.add(s, out.add)));
      var first = true;
      while (true) {
        var bytes = raf.readSync(1 << 16);
        if (bytes.isEmpty) break;
        if (first &&
            bytes.length >= 3 &&
            bytes[0] == 0xEF &&
            bytes[1] == 0xBB &&
            bytes[2] == 0xBF) {
          bytes = bytes.sublist(3);
        }
        first = false;
        sink.add(bytes);
        yield* out;
        out.clear();
      }
      sink.close();
      parser.close(out.add);
      yield* out;
    } finally {
      raf.closeSync();
    }
  }
}

class _StringSink implements Sink<String> {
  _StringSink(this.onData);
  final void Function(String) onData;
  @override
  void add(String data) => onData(data);
  @override
  void close() {}
}

class XlsxSource extends ImportSource {
  XlsxSource(String path) : _reader = XlsxReader.open(path);
  final XlsxReader _reader;
  @override
  ImportFormat get format => ImportFormat.xlsx;
  @override
  List<String> get sheets => [for (final s in _reader.sheets) s.name];
  @override
  Iterable<List<Object?>> rows({String? sheet}) => _reader.rows(sheet);
  @override
  void close() => _reader.close();
}

/// JSON: an array of objects, or `{"<name>": [objects...], ...}` (one
/// "sheet" per key).
class JsonSource extends ImportSource {
  JsonSource(String path) {
    try {
      _data = jsonDecode(File(path).readAsStringSync());
    } on FormatException catch (e) {
      throw AnatechException(AnatechErrorCode.formatError, 'Invalid JSON: ${e.message}');
    }
    if (_data is! List && _data is! Map) {
      throw AnatechException(
        AnatechErrorCode.formatError,
        'JSON import expects an array of objects or an object of arrays',
      );
    }
  }
  late final Object? _data;

  @override
  ImportFormat get format => ImportFormat.json;

  @override
  List<String> get sheets {
    final data = _data;
    return data is Map
        ? [
            for (final e in data.entries)
              if (e.value is List) '${e.key}',
          ]
        : const [];
  }

  @override
  Iterable<List<Object?>> rows({String? sheet}) sync* {
    final List<dynamic> list;
    final data = _data;
    if (data is List) {
      list = data;
    } else {
      final m = data as Map;
      final key = sheet ?? (sheets.isEmpty ? null : sheets.first);
      list = (m[key] as List?) ?? const [];
    }
    final headers = <String>[];
    for (final o in list) {
      if (o is! Map) continue;
      for (final k in o.keys) {
        if (!headers.contains('$k')) headers.add('$k');
      }
    }
    yield headers;
    for (final o in list) {
      if (o is! Map) {
        yield [o];
        continue;
      }
      yield [
        for (final h in headers)
          switch (o[h]) {
            Map<Object?, Object?> m => jsonEncode(m),
            List<Object?> l => jsonEncode(l),
            final v => v,
          },
      ];
    }
  }
}

class ImportPreview {
  ImportPreview(this.headers, this.sample, this.suggestedTypes, this.sheets, this.sampledRows);
  final List<String> headers;
  final List<List<Object?>> sample;
  final Map<String, FieldType> suggestedTypes;
  final List<String> sheets;
  final int sampledRows;

  /// Suggested ANATECH column names derived from headers.
  Map<String, String> get suggestedColumnNames => {for (final h in headers) h: columnNameFor(h)};
}

/// Converts a free-form header ("Prix unitaire (FCFA)") into a valid
/// column name ("prix_unitaire_fcfa").
String columnNameFor(String header) {
  const accents = {
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'á': 'a',
    'ç': 'c',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'î': 'i',
    'ï': 'i',
    'í': 'i',
    'ô': 'o',
    'ö': 'o',
    'ó': 'o',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ú': 'u',
    'ÿ': 'y',
    'ñ': 'n',
    'œ': 'oe',
    'æ': 'ae',
  };
  var s = header.toLowerCase().split('').map((c) => accents[c] ?? c).join();
  s = s.replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  if (s.isEmpty) s = 'col';
  if (!RegExp(r'^[a-z]').hasMatch(s)) s = 'c_$s';
  if (s.length > 63) s = s.substring(0, 63);
  if (!Identifiers.isValid(s)) s = 'c_$s';
  return s;
}

enum DuplicateMode {
  /// Insert every row (no duplicate detection).
  insertAll,

  /// Rows whose key already exists are skipped.
  skip,

  /// Rows whose key already exists update the existing record.
  update,

  /// Any duplicate aborts the whole import.
  fail,
}

enum ErrorMode {
  /// Any invalid row cancels the whole import (nothing is written).
  abortAll,

  /// Invalid rows are skipped and reported; valid rows are imported.
  skipInvalid,
}

class ImportPlan {
  ImportPlan({
    required this.table,
    required this.mapping,
    this.createTable = false,
    this.columnTypes = const {},
    this.keyColumns = const [],
    this.duplicateMode = DuplicateMode.skip,
    this.errorMode = ErrorMode.abortAll,
    this.dryRun = false,
    this.sheet,
    this.hasHeaderRow = true,
    this.decimalScale = const {},
  });

  final String table;

  /// target column -> source header.
  final Map<String, String> mapping;
  final bool createTable;

  /// Types used when [createTable] is true (target column -> type).
  final Map<String, FieldType> columnTypes;
  final Map<String, int> decimalScale;

  /// Columns identifying a duplicate (empty = no duplicate detection).
  final List<String> keyColumns;
  final DuplicateMode duplicateMode;
  final ErrorMode errorMode;

  /// Run everything, report, then roll back.
  final bool dryRun;
  final String? sheet;
  final bool hasHeaderRow;
}

class RowError {
  RowError(this.row, this.message, {this.column});

  /// 1-based line number in the source (header = line 1).
  final int row;
  final String? column;
  final String message;
  Map<String, Object?> toJson() => {'row': row, 'column': column, 'message': message};
  @override
  String toString() => 'line $row${column == null ? '' : ' [$column]'}: $message';
}

class ImportReport {
  int totalRows = 0;
  int inserted = 0;
  int updated = 0;
  int skippedDuplicates = 0;
  int invalid = 0;
  final List<RowError> errors = [];
  bool dryRun = false;
  bool rolledBack = false;
  bool tableCreated = false;
  Duration duration = Duration.zero;

  bool get success => !rolledBack || dryRun;

  Map<String, Object?> toJson() => {
    'totalRows': totalRows,
    'inserted': inserted,
    'updated': updated,
    'skippedDuplicates': skippedDuplicates,
    'invalid': invalid,
    'dryRun': dryRun,
    'rolledBack': rolledBack,
    'tableCreated': tableCreated,
    'durationMs': duration.inMilliseconds,
    'errors': [for (final e in errors.take(1000)) e.toJson()],
  };
}

class _Rollback implements Exception {}

/// ANATECH EXCEL BRIDGE — import side.
class ImportEngine {
  static const maxReportedErrors = 1000;

  static ImportPreview preview(
    ImportSource source, {
    String? sheet,
    int sampleSize = 50,
    bool hasHeaderRow = true,
  }) {
    final it = source.rows(sheet: sheet).iterator;
    List<String> headers;
    final sample = <List<Object?>>[];
    if (!it.moveNext()) {
      return ImportPreview(const [], const [], const {}, source.sheets, 0);
    }
    if (hasHeaderRow) {
      headers = _uniqueHeaders(it.current);
    } else {
      sample.add(it.current);
      headers = [for (var i = 0; i < it.current.length; i++) 'Column ${i + 1}'];
    }
    while (sample.length < sampleSize && it.moveNext()) {
      if (it.current.every((v) => v == null || '$v'.trim().isEmpty)) continue;
      sample.add(it.current);
    }
    for (final r in sample) {
      while (headers.length < r.length) {
        headers.add('Column ${headers.length + 1}');
      }
    }
    final types = <String, FieldType>{
      for (var i = 0; i < headers.length; i++)
        headers[i]: inferType([for (final r in sample) i < r.length ? r[i] : null]),
    };
    return ImportPreview(headers, sample, types, source.sheets, sample.length);
  }

  static List<String> _uniqueHeaders(List<Object?> raw) {
    final out = <String>[];
    for (var i = 0; i < raw.length; i++) {
      var h = (raw[i]?.toString().trim() ?? '');
      if (h.isEmpty) h = 'Column ${i + 1}';
      var u = h;
      var n = 2;
      while (out.contains(u)) {
        u = '$h ($n)';
        n++;
      }
      out.add(u);
    }
    return out;
  }

  /// Infers the narrowest type accepting every non-empty sample value.
  static FieldType inferType(List<Object?> values) {
    final v = values.where((x) => x != null && '$x'.trim().isNotEmpty).toList();
    if (v.isEmpty) return FieldType.text;
    bool all(bool Function(Object) f) => v.every((x) => f(x!));
    final intRe = RegExp(r'^[+-]?\d{1,18}$');
    final decRe = RegExp(r'^[+-]?\d+([.,]\d+)?$');
    if (all(
      (x) =>
          x is bool ||
          const {
            'true',
            'false',
            'oui',
            'non',
            'yes',
            'no',
            'vrai',
            'faux',
          }.contains('$x'.trim().toLowerCase()),
    )) {
      return FieldType.boolean;
    }
    if (all(
      (x) =>
          x is int ||
          (x is String && intRe.hasMatch(x.trim()) && !x.trim().startsWith('0') || x == '0'),
    )) {
      return FieldType.integer;
    }
    bool leadingZero(String t) => RegExp(r'^[+-]?0\d').hasMatch(t);
    if (all(
      (x) =>
          x is num ||
          (x is String && decRe.hasMatch(x.trim().replaceAll(' ', '')) && !leadingZero(x.trim())),
    )) {
      return FieldType.decimal;
    }
    if (all(
      (x) =>
          x is DateTime && x.hour == 0 && x.minute == 0 && x.second == 0 ||
          x is String && RegExp(r'^(\d{4}-\d{2}-\d{2}|\d{1,2}/\d{1,2}/\d{4})$').hasMatch(x.trim()),
    )) {
      return FieldType.date;
    }
    if (all(
      (x) =>
          x is DateTime ||
          x is String && RegExp(r'^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}').hasMatch(x.trim()),
    )) {
      return FieldType.datetime;
    }
    return FieldType.text;
  }

  /// Required decimal scale for sampled values (max decimals, 2..6).
  static int inferScale(List<Object?> values) {
    var s = 2;
    for (final x in values) {
      final t = '$x'.replaceAll(',', '.');
      final i = t.indexOf('.');
      if (i >= 0) {
        final d = t.length - i - 1;
        if (d > s) s = d;
      }
    }
    return s.clamp(0, 6);
  }

  static ImportReport run(AnatechDatabase db, ImportSource source, ImportPlan plan) {
    final sw = Stopwatch()..start();
    final report = ImportReport()..dryRun = plan.dryRun;
    try {
      db.transaction(() {
        _run(db, source, plan, report);
        if (plan.dryRun) throw _Rollback();
        if (plan.errorMode == ErrorMode.abortAll && report.errors.isNotEmpty) {
          throw _Rollback();
        }
        db.audit('import', plan.table, {
          'format': source.format.name,
          'inserted': report.inserted,
          'updated': report.updated,
          'invalid': report.invalid,
        });
      });
    } on _Rollback {
      report.rolledBack = true;
    } on AnatechException catch (e) {
      report.rolledBack = true;
      report.errors.add(RowError(0, e.message));
    }
    report.duration = sw.elapsed;
    return report;
  }

  static void _run(AnatechDatabase db, ImportSource source, ImportPlan plan, ImportReport report) {
    final it = source.rows(sheet: plan.sheet).iterator;
    if (!it.moveNext()) return;
    var line = 1;
    List<String> headers;
    List<Object?>? firstData;
    if (plan.hasHeaderRow) {
      headers = _uniqueHeaders(it.current);
    } else {
      firstData = it.current;
      headers = [for (var i = 0; i < it.current.length; i++) 'Column ${i + 1}'];
      line = 0;
    }
    final index = <String, int>{};
    for (final e in plan.mapping.entries) {
      final i = headers.indexOf(e.value);
      if (i < 0) {
        throw AnatechException(
          AnatechErrorCode.invalidArgument,
          'Source column "${e.value}" not found in file',
        );
      }
      index[e.key] = i;
    }
    if (plan.createTable && !db.hasTable(plan.table)) {
      db.createTable(
        TableDef(
          plan.table,
          columns: [
            for (final col in plan.mapping.keys)
              ColumnDef(
                col,
                plan.columnTypes[col] ?? FieldType.text,
                scale: plan.decimalScale[col] ?? 2,
              ),
          ],
          indexes: [
            if (plan.keyColumns.isNotEmpty)
              IndexDef(
                'import_key',
                plan.keyColumns,
                unique: plan.duplicateMode != DuplicateMode.insertAll,
              ),
          ],
        ),
      );
      report.tableCreated = true;
    }
    final def = db.table(plan.table);
    for (final k in plan.keyColumns) {
      def.requireColumn(k);
      if (!plan.mapping.containsKey(k)) {
        invalidArg('Key column "$k" must be mapped');
      }
    }
    final seenKeys = <String>{};

    void handle(List<Object?> raw) {
      line++;
      if (raw.every((v) => v == null || '$v'.trim().isEmpty)) return;
      report.totalRows++;
      final values = <String, Object?>{};
      for (final e in index.entries) {
        var v = e.value < raw.length ? raw[e.value] : null;
        if (v is String) {
          v = v.trim();
          if (v == '') v = null; // empty cell = no value
        }
        final col = def.requireColumn(e.key);
        if (v is DateTime && col.type == FieldType.text) v = formatDateTime(v);
        if (v is DateTime && col.type == FieldType.date) {
          v = formatDateTime(v).substring(0, 10);
        }
        values[e.key] = v;
      }
      String? existingId;
      if (plan.keyColumns.isNotEmpty) {
        final keyValues = [for (final k in plan.keyColumns) values[k]];
        final key = jsonEncode(keyValues.map((v) => '$v').toList());
        if (!seenKeys.add(key)) {
          if (plan.duplicateMode == DuplicateMode.fail) {
            throw AnatechException(
              AnatechErrorCode.validationFailed,
              'Duplicate key in file at line $line',
            );
          }
          if (plan.duplicateMode == DuplicateMode.skip) {
            report.skippedDuplicates++;
            return;
          }
        }
        if (plan.duplicateMode != DuplicateMode.insertAll) {
          try {
            final found = db.query(
              plan.table,
              Query(where: [for (final k in plan.keyColumns) Filter.eq(k, values[k])], limit: 1),
            );
            if (found.records.isNotEmpty) existingId = found.records.first.id;
          } on AnatechException catch (e) {
            _error(report, line, e);
            return;
          }
        }
      }
      if (existingId != null) {
        switch (plan.duplicateMode) {
          case DuplicateMode.skip:
            report.skippedDuplicates++;
            return;
          case DuplicateMode.fail:
            throw AnatechException(
              AnatechErrorCode.validationFailed,
              'Line $line duplicates an existing record',
            );
          case DuplicateMode.update:
          case DuplicateMode.insertAll:
            break;
        }
      }
      try {
        db.transaction(() {
          if (existingId != null) {
            db.update(plan.table, existingId, values, lenient: true);
            report.updated++;
          } else {
            db.insert(plan.table, values, lenient: true);
            report.inserted++;
          }
        });
      } on AnatechException catch (e) {
        _error(report, line, e);
      }
    }

    if (firstData != null) handle(firstData);
    while (it.moveNext()) {
      handle(it.current);
      if (plan.errorMode == ErrorMode.abortAll && report.errors.length >= maxReportedErrors) {
        break;
      }
    }
  }

  static void _error(ImportReport r, int line, AnatechException e) {
    r.invalid++;
    if (r.errors.length < maxReportedErrors) {
      r.errors.add(RowError(line, e.message, column: e.details?['column'] as String?));
    }
  }
}
