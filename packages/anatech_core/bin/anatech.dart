// ANATECH command-line tool (administration, scripting, recovery).
//
// Encryption keys and passwords are read from environment variables
// (ANATECH_KEY, ANATECH_BACKUP_PASSWORD) or from files (--key-file,
// --password-file), never from the command line, to keep them out of shell
// history and process lists.
import 'dart:convert';
import 'dart:io';

import 'package:anatech_core/anatech_core.dart';
import 'package:path/path.dart' as p;

const _deviceId = 'anatech-cli';

void _usage([String? error]) {
  if (error != null) stderr.writeln('Error: $error\n');
  stdout.writeln('''
ANATECH DATABASE CLI $anatechEngineVersion

  anatech info <db.afdb>                    Manifest, sizes, tables and row counts
  anatech check <db.afdb>                   Full integrity check (exit 1 on problem)
  anatech backup <db.afdb> <dir> [--no-media]
  anatech verify-backup <pack.afdbpack>
  anatech restore <pack.afdbpack> <target.afdb>
  anatech export <db.afdb> <table|--all> <file.csv|.xlsx|.json>
  anatech import <db.afdb> <file> <table>   Creates <table> if missing (inferred types)
  anatech sql <db.afdb> "<SELECT …>"        Read-only query, JSON output

Options: --key-file <f> (or env ANATECH_KEY), --password-file <f> (or env
ANATECH_BACKUP_PASSWORD) for encrypted backups.''');
  exit(error == null ? 0 : 64);
}

String? _secret(Map<String, String> o, String fileOpt, String env) {
  final f = o[fileOpt];
  if (f != null) return File(f).readAsStringSync().trim();
  final v = Platform.environment[env];
  return (v == null || v.isEmpty) ? null : v;
}

Future<void> main(List<String> argv) async {
  final o = <String, String>{};
  final args = <String>[];
  for (var i = 0; i < argv.length; i++) {
    final a = argv[i];
    if (a == '--no-media' || a == '--all') {
      o[a.substring(2)] = 'true';
      if (a == '--all') args.add(a);
    } else if (a.startsWith('--')) {
      if (i + 1 >= argv.length) _usage('missing value for $a');
      o[a.substring(2)] = argv[++i];
    } else {
      args.add(a);
    }
  }
  if (args.isEmpty || args.first == 'help') _usage();
  final key = _secret(o, 'key-file', 'ANATECH_KEY');
  final password = _secret(o, 'password-file', 'ANATECH_BACKUP_PASSWORD');
  AfdbContainer open(String path) =>
      AfdbContainer.open(path, deviceId: _deviceId, encryptionKey: key);
  void need(int n) {
    if (args.length < n) _usage('missing argument');
  }

  try {
    switch (args.first) {
      case 'info':
        need(2);
        final c = open(args[1]);
        final info = c.info();
        final st = c.db.stats();
        stdout.writeln(
          const JsonEncoder.withIndent('  ').convert({
            'path': info.path,
            'manifest': info.manifest.toJson(),
            'databaseBytes': info.databaseBytes,
            'mediaBytes': info.mediaBytes,
            'files': st.fileCount,
            'tables': {for (final t in st.tables) t.name: t.rows},
          }),
        );
        c.close();
      case 'check':
        need(2);
        final c = open(args[1]);
        final r = c.db.checkIntegrity();
        final f = await c.files.verify();
        c.close();
        for (final x in r.problems) {
          stdout.writeln('PROBLEM: $x');
        }
        for (final x in r.warnings) {
          stdout.writeln('warning: $x');
        }
        for (final x in f.missing) {
          stdout.writeln('PROBLEM: missing file $x');
        }
        for (final x in f.corrupted) {
          stdout.writeln('PROBLEM: corrupted file $x');
        }
        final ok = r.ok && f.ok;
        stdout.writeln(ok ? 'OK' : 'PROBLEMS FOUND');
        exit(ok ? 0 : 1);
      case 'backup':
        need(3);
        final c = open(args[1]);
        final r = BackupEngine.createBackup(
          c,
          args[2],
          options: BackupOptions(includeMedia: o['no-media'] != 'true', password: password),
        );
        c.close();
        stdout.writeln('${r.path} (${r.bytes} bytes, verified: ${r.verified})');
      case 'verify-backup':
        need(2);
        final v = BackupEngine.verifyPack(args[1], password: password);
        stdout.writeln(
          v.ok
              ? 'OK: ${v.info!.containerName}, ${v.info!.createdAt}, ${v.info!.rows} rows'
              : 'INVALID:\n${v.problems.join('\n')}',
        );
        exit(v.ok ? 0 : 1);
      case 'restore':
        need(3);
        final out = BackupEngine.restore(args[1], args[2], password: password, encryptionKey: key);
        stdout.writeln('Restored to $out');
      case 'export':
        need(4);
        final c = open(args[1]);
        final out = args[3];
        final fmt = switch (p.extension(out).toLowerCase()) {
          '.csv' => ExportFormat.csv,
          '.xlsx' => ExportFormat.xlsx,
          '.json' => ExportFormat.json,
          _ => throw AnatechException(AnatechErrorCode.invalidArgument, 'Use .csv, .xlsx or .json'),
        };
        final r = args[2] == '--all'
            ? (fmt == ExportFormat.csv
                  ? await ExportEngine.exportDatabaseCsv(c.db, out)
                  : await ExportEngine.exportDatabase(c.db, out, fmt))
            : await ExportEngine.exportTable(c.db, args[2], out, fmt);
        c.close();
        stdout.writeln('${r.rows} rows from ${r.tables} table(s) -> ${r.path}');
      case 'import':
        need(4);
        final c = open(args[1]);
        final src = ImportSource.open(args[2]);
        final pv = ImportEngine.preview(src);
        src.close();
        final table = args[3];
        final exists = c.db.tables.any((t) => t.name == table);
        final mapping = exists
            ? {
                for (final col in c.db.table(table).columns)
                  if (pv.headers.any((h) => columnNameFor(h) == col.name))
                    col.name: pv.headers.firstWhere((h) => columnNameFor(h) == col.name),
              }
            : {
                for (final h in pv.headers)
                  if (!h.startsWith('_')) columnNameFor(h): h,
              };
        final src2 = ImportSource.open(args[2]);
        final ImportReport r;
        try {
          r = ImportEngine.run(
            c.db,
            src2,
            ImportPlan(
              table: table,
              mapping: mapping,
              createTable: !exists,
              columnTypes: {
                for (final e in mapping.entries)
                  e.key: pv.suggestedTypes[e.value] ?? FieldType.text,
              },
            ),
          );
        } finally {
          src2.close();
          c.close();
        }
        stdout.writeln(const JsonEncoder.withIndent('  ').convert(r.toJson()));
        exit(r.errors.isEmpty ? 0 : 1);
      case 'sql':
        need(3);
        final c = open(args[1]);
        final rows = c.db.selectSql(args[2]);
        c.close();
        stdout.writeln(const JsonEncoder.withIndent('  ').convert(rows));
      default:
        _usage('unknown command ${args.first}');
    }
  } on AnatechException catch (e) {
    stderr.writeln('${e.code.name}: ${e.message}');
    exit(2);
  }
}
