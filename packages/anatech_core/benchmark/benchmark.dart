// ANATECH CORE benchmarks. Every figure printed is measured on the machine
// running this script; nothing is extrapolated.
//
//   dart run benchmark/benchmark.dart [--rows 100000] [--out results.json]
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:anatech_core/anatech_core.dart';
import 'package:path/path.dart' as p;

final results = <String, Object?>{};

T measure<T>(String name, T Function() f, {int? ops, String unit = 'ops'}) {
  final sw = Stopwatch()..start();
  final r = f();
  sw.stop();
  final ms = sw.elapsedMicroseconds / 1000;
  final entry = <String, Object?>{'ms': double.parse(ms.toStringAsFixed(1))};
  var line = '${name.padRight(52)} ${ms.toStringAsFixed(1).padLeft(10)} ms';
  if (ops != null && ms > 0) {
    final rate = ops / (ms / 1000);
    entry['ops'] = ops;
    entry['per_second'] = rate.round();
    line += '   ${rate.round().toString().padLeft(9)} $unit/s';
  }
  results[name] = entry;
  stdout.writeln(line);
  return r;
}

Future<T> measureAsync<T>(String name, Future<T> Function() f, {int? ops}) async {
  final sw = Stopwatch()..start();
  final r = await f();
  sw.stop();
  final ms = sw.elapsedMicroseconds / 1000;
  final entry = <String, Object?>{'ms': double.parse(ms.toStringAsFixed(1))};
  var line = '${name.padRight(52)} ${ms.toStringAsFixed(1).padLeft(10)} ms';
  if (ops != null && ms > 0) {
    entry['ops'] = ops;
    entry['per_second'] = (ops / (ms / 1000)).round();
    line += '   ${(ops / (ms / 1000)).round().toString().padLeft(9)} ops/s';
  }
  results[name] = entry;
  stdout.writeln(line);
  return r;
}

TableDef productTable() => TableDef(
  'produits',
  columns: const [
    ColumnDef('code', FieldType.text, required: true, unique: true),
    ColumnDef('libelle', FieldType.text, required: true),
    ColumnDef('categorie', FieldType.text),
    ColumnDef('prix', FieldType.decimal, scale: 0),
    ColumnDef('stock', FieldType.integer, merge: MergeStrategy.additive),
    ColumnDef('actif', FieldType.boolean),
    ColumnDef('cree_le', FieldType.date),
  ],
  indexes: const [
    IndexDef('par_categorie', ['categorie']),
  ],
);

Map<String, Object?> productRow(int i, Random r) => {
  'code': 'P${i.toString().padLeft(8, '0')}',
  'libelle': 'Produit numéro $i ${r.nextInt(1 << 30).toRadixString(36)}',
  'categorie': 'cat${i % 50}',
  'prix': 100 + r.nextInt(1000000),
  'stock': r.nextInt(500),
  'actif': i.isEven,
  'cree_le': '2026-${(1 + i % 12).toString().padLeft(2, '0')}-15',
};

Future<void> main(List<String> args) async {
  var rows = 100000;
  String? out;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--rows') rows = int.parse(args[++i]);
    if (args[i] == '--out') out = args[++i];
  }
  final dir = Directory.systemTemp.createTempSync('anatech_bench_');
  final r = Random(42);
  stdout.writeln(
    'ANATECH CORE benchmark — $rows rows — ${Platform.operatingSystem} '
    '${Platform.numberOfProcessors} CPU — Dart ${Platform.version.split(' ').first}',
  );
  stdout.writeln('SQLite: ${SqliteFiles.cipherLibraryVersion()}');
  results['environment'] = {
    'rows': rows,
    'os': Platform.operatingSystem,
    'os_version': Platform.operatingSystemVersion,
    'cpus': Platform.numberOfProcessors,
    'dart': Platform.version.split(' ').first,
    'sqlite': SqliteFiles.cipherLibraryVersion(),
    'date': DateTime.now().toUtc().toIso8601String(),
  };
  try {
    final c = AfdbContainer.create(
      p.join(dir.path, 'BENCH'),
      name: 'BENCH',
      deviceId: 'bench-device-a',
    );
    final db = c.db;
    db.createTable(productTable());

    final ids = <String>[];
    measure(
      'insert $rows rows (1 transaction)',
      () {
        db.transaction(() {
          for (var i = 0; i < rows; i++) {
            ids.add(db.insert('produits', productRow(i, r)).id);
          }
        });
      },
      ops: rows,
      unit: 'rows',
    );

    const single = 500;
    measure(
      'insert $single rows (1 transaction each, fsync)',
      () {
        for (var i = 0; i < single; i++) {
          db.insert('produits', productRow(rows + i, r));
        }
      },
      ops: single,
      unit: 'rows',
    );

    final sample = List.generate(20000, (_) => ids[r.nextInt(ids.length)]);
    measure('get by id x20000 (random ids, mostly cache misses)', () {
      for (final id in sample) {
        db.get('produits', id);
      }
    }, ops: sample.length);
    final hot = ids.take(1000).toList();
    for (final id in hot) {
      db.get('produits', id);
    }
    measure('get by id x20000 (1000 hot ids, L1 cache hits)', () {
      for (var i = 0; i < 20000; i++) {
        db.get('produits', hot[i % hot.length]);
      }
    }, ops: 20000);
    measure(
      'query indexed filter (categorie = cat7), 100 rows',
      () {
        for (var i = 0; i < 100; i++) {
          db.query('produits', Query(where: [Filter.eq('categorie', 'cat${i % 50}')], limit: 100));
        }
      },
      ops: 100,
      unit: 'queries',
    );
    measure(
      'query unique key (code = …) x1000',
      () {
        for (var i = 0; i < 1000; i++) {
          db.query(
            'produits',
            Query(where: [Filter.eq('code', 'P${r.nextInt(rows).toString().padLeft(8, '0')}')]),
          );
        }
      },
      ops: 1000,
      unit: 'queries',
    );
    measure('query non-indexed range (prix < 5000) + total', () {
      db.query(
        'produits',
        Query(where: [Filter('prix', FilterOp.lt, 5000)], limit: 50, withTotal: true),
      );
    });
    measure('text search "numéro 4242" (LIKE, full scan)', () {
      db.query('produits', const Query(search: 'numéro 4242', limit: 50));
    });
    measure('page at offset ${rows ~/ 2} (OFFSET)', () {
      db.query('produits', Query(limit: 50, offset: rows ~/ 2));
    });
    measure(
      'scan all rows (keyset pagination)',
      () {
        var n = 0;
        for (final _ in db.scan('produits')) {
          n++;
        }
        return n;
      },
      ops: rows,
      unit: 'rows',
    );
    measure('count(*)', () => db.count('produits'));

    final upd = min(10000, rows);
    measure(
      'update $upd rows (1 transaction)',
      () {
        db.transaction(() {
          for (var i = 0; i < upd; i++) {
            db.update('produits', ids[i], {'stock': i});
          }
        });
      },
      ops: upd,
      unit: 'rows',
    );

    // Exports / imports.
    final csvPath = p.join(dir.path, 'produits.csv');
    final xlsxPath = p.join(dir.path, 'produits.xlsx');
    await measureAsync(
      'export CSV ($rows rows)',
      () => ExportEngine.exportTable(db, 'produits', csvPath, ExportFormat.csv),
      ops: rows,
    );
    await measureAsync(
      'export XLSX ($rows rows)',
      () => ExportEngine.exportTable(db, 'produits', xlsxPath, ExportFormat.xlsx),
      ops: rows,
    );
    results['export_sizes'] = {
      'csv_bytes': File(csvPath).lengthSync(),
      'xlsx_bytes': File(xlsxPath).lengthSync(),
    };

    final c2 = AfdbContainer.create(
      p.join(dir.path, 'IMPORT'),
      name: 'IMPORT',
      deviceId: 'bench-device-a',
    );
    for (final (label, path) in [('CSV', csvPath), ('XLSX', xlsxPath)]) {
      final src = ImportSource.open(path);
      final pv = ImportEngine.preview(src);
      final mapping = {
        for (final h in pv.headers)
          if (!h.startsWith('_')) columnNameFor(h): h,
      };
      final table = 'imp_${label.toLowerCase()}';
      final rep = measure(
        'import $label ($rows rows, new table, 1 transaction)',
        () {
          return ImportEngine.run(
            c2.db,
            ImportSource.open(path),
            ImportPlan(
              table: table,
              mapping: mapping,
              createTable: true,
              columnTypes: {
                for (final e in mapping.entries)
                  e.key: pv.suggestedTypes[e.value] ?? FieldType.text,
              },
            ),
          );
        },
        ops: rows,
        unit: 'rows',
      );
      results['import_${label.toLowerCase()}_inserted'] = rep.inserted;
      src.close();
    }
    c2.close();

    // Media.
    final blob = List<int>.generate(1 << 20, (i) => (i * 31) & 0xff);
    const mediaCount = 50;
    measure(
      'import $mediaCount files of 1 MB (hash + copy)',
      () {
        for (var i = 0; i < mediaCount; i++) {
          blob[0] = i;
          c.files.importBytes(blob, 'f$i.bin');
        }
      },
      ops: mediaCount,
      unit: 'files',
    );

    // Backup / verify / restore.
    final st = db.stats();
    results['database_bytes'] = st.fileBytes;
    final b = measure(
      'backup (snapshot + pack + verify)',
      () => BackupEngine.createBackup(c, p.join(dir.path, 'backups')),
    );
    results['backup_bytes'] = b.bytes;
    measure('verify backup', () => BackupEngine.verifyPack(b.path));
    final restored = measure(
      'restore backup into new location',
      () => BackupEngine.restore(b.path, p.join(dir.path, 'RESTORED')),
    );
    final rc = AfdbContainer.open(restored, deviceId: 'bench-device-a');
    results['restored_rows'] = rc.db.count('produits');
    rc.close();
    final be = measure(
      'encrypted backup (password)',
      () => BackupEngine.createBackup(
        c,
        p.join(dir.path, 'backups'),
        options: const BackupOptions(password: 'bench-password'),
      ),
    );
    results['encrypted_backup_bytes'] = be.bytes;

    // Encryption overhead.
    final ce = AfdbContainer.create(
      p.join(dir.path, 'ENC'),
      name: 'ENC',
      deviceId: 'bench-device-a',
      encryptionKey: 'bench-key-123',
    );
    ce.db.createTable(productTable());
    final encRows = min(rows, 50000);
    measure(
      'insert $encRows rows encrypted (1 transaction)',
      () {
        ce.db.transaction(() {
          for (var i = 0; i < encRows; i++) {
            ce.db.insert('produits', productRow(i, r));
          }
        });
      },
      ops: encRows,
      unit: 'rows',
    );
    measure(
      'scan $encRows encrypted rows',
      () {
        var n = 0;
        for (final _ in ce.db.scan('produits')) {
          n++;
        }
        return n;
      },
      ops: encRows,
      unit: 'rows',
    );
    ce.close();

    // Sync: tracked changes, bundle build and apply on a copy.
    final cs = AfdbContainer.create(
      p.join(dir.path, 'SYNC_A'),
      name: 'SYNC',
      deviceId: 'bench-device-a',
    );
    cs.db.createTable(productTable());
    SyncEngine(cs, deviceName: 'A').enable();
    cs.close();
    AfdbContainer.copy(p.join(dir.path, 'SYNC_A.afdb'), p.join(dir.path, 'SYNC_B.afdb'));
    final a = AfdbContainer.open(p.join(dir.path, 'SYNC_A'), deviceId: 'bench-device-a');
    final bC = AfdbContainer.open(p.join(dir.path, 'SYNC_B'), deviceId: 'bench-device-b');
    final syncA = SyncEngine(a, deviceName: 'A');
    final syncB = SyncEngine(bC, deviceName: 'B')..enable();
    final syncRows = min(rows, 20000);
    measure(
      'insert $syncRows rows with change tracking',
      () {
        a.db.transaction(() {
          for (var i = 0; i < syncRows; i++) {
            a.db.insert('produits', productRow(i, r));
          }
        });
      },
      ops: syncRows,
      unit: 'rows',
    );
    final bundle = measure('build sync bundle ($syncRows changes)', () => syncA.buildBundle(null));
    final rep = measure(
      'apply sync bundle on other device',
      () => syncB.applyBundle(bundle),
      ops: syncRows,
      unit: 'changes',
    );
    results['sync_applied'] = rep.applied;
    final again = measure('re-apply same bundle (idempotence)', () => syncB.applyBundle(bundle));
    results['sync_reapplied_already_known'] = again.alreadyKnown;
    a.close();
    bC.close();

    measure('integrity check (full)', () => db.checkIntegrity());
    c.close();
  } finally {
    dir.deleteSync(recursive: true);
  }
  if (out != null) {
    File(out).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(results));
    stdout.writeln('Results written to $out');
  }
}
