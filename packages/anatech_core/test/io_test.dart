import 'dart:convert';
import 'dart:io';

import 'package:anatech_core/anatech_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'helpers.dart';

bool get _hasPython {
  try {
    return Process.runSync('python3', ['-c', 'import openpyxl']).exitCode == 0;
  } on ProcessException {
    return false; // No python3 on this machine (e.g. Windows runner).
  }
}

/// Opens an import source closed after the test (Windows cannot delete an
/// open file).
ImportSource _open(String path) {
  final s = ImportSource.open(path);
  addTearDown(s.close);
  return s;
}

void main() {
  group('CSV', () {
    test('RFC 4180: quotes, embedded delimiters and newlines, CRLF', () {
      const text = 'a;b;c\r\n"x;1";"say ""hi""";"multi\nline"\r\n;;\r\nlast;2;3';
      final rows = Csv.parse(text);
      expect(rows[0], ['a', 'b', 'c']);
      expect(rows[1], ['x;1', 'say "hi"', 'multi\nline']);
      expect(rows[2], ['', '', '']);
      expect(rows[3], ['last', '2', '3']);
    });
    test('delimiter detection', () {
      expect(Csv.detectDelimiter('a,b,c\n1,2,3'), ',');
      expect(Csv.detectDelimiter('nom;prix\nRiz;1 500,50'), ';');
      expect(Csv.detectDelimiter('a\tb\n1\t2'), '\t');
    });
    test('incremental parsing across arbitrary chunk boundaries', () {
      const text = 'h1,h2\n"a,""b""",c\n"d\ne",f\n';
      for (var size = 1; size < text.length; size++) {
        final parser = CsvParser(',');
        final rows = <List<String>>[];
        for (var i = 0; i < text.length; i += size) {
          parser.add(text.substring(i, (i + size).clamp(0, text.length)), rows.add);
        }
        parser.close(rows.add);
        expect(rows, [
          ['h1', 'h2'],
          ['a,"b"', 'c'],
          ['d\ne', 'f'],
        ], reason: 'chunk $size');
      }
    });
    test('unterminated quote is a format error', () {
      expect(() => Csv.parse('a,"b\n'), throwsCode(AnatechErrorCode.formatError));
    });
    test('formula injection is neutralised on export', () {
      expect(Csv.encodeRow(['=HYPERLINK("x")', '-5', 'ok']), '"\'=HYPERLINK(""x"")",-5,ok');
    });
  });

  group('XLSX', () {
    test('write then read back with types', () async {
      final d = tempDir();
      final path = p.join(d.path, 't.xlsx');
      final w = XlsxWriter(path)..beginSheet('Clients & Co');
      w.addRow(['Nom', 'Montant', 'Actif', 'Date'], header: true);
      w.addRow(['Awa <&>', 1250.5, true, DateTime.utc(2024, 3, 5)]);
      w.addRow([null, 7, false, DateTime.utc(2024, 3, 5, 14, 30)]);
      w.beginSheet('Clients & Co');
      w.addRow(['second sheet']);
      await w.close();
      final r = XlsxReader.open(path);
      expect(r.sheets.map((s) => s.name), ['Clients & Co', 'Clients & Co (2)']);
      final rows = r.rows().toList();
      expect(rows[0], ['Nom', 'Montant', 'Actif', 'Date']);
      expect(rows[1], ['Awa <&>', 1250.5, true, DateTime.utc(2024, 3, 5)]);
      expect(rows[2][0], isNull);
      expect(rows[2][3], DateTime.utc(2024, 3, 5, 14, 30));
      r.close();
    });

    test('interoperability with openpyxl (independent implementation)', () async {
      if (!_hasPython) {
        markTestSkipped('python3/openpyxl not available');
        return;
      }
      final d = tempDir();
      // 1. ANATECH writes, openpyxl reads.
      final ours = p.join(d.path, 'ours.xlsx');
      final w = XlsxWriter(ours)..beginSheet('Produits');
      w.addRow(['sku', 'prix', 'date'], header: true);
      w.addRow(['A1', 1500.75, DateTime.utc(2023, 12, 31)]);
      await w.close();
      final read = Process.runSync('python3', [
        '-c',
        '''
import openpyxl,sys
wb=openpyxl.load_workbook(sys.argv[1])
ws=wb["Produits"]
print([[c.value.isoformat() if hasattr(c.value,"isoformat") else c.value for c in r] for r in ws.iter_rows()])
''',
        ours,
      ]);
      expect(read.exitCode, 0, reason: read.stderr as String);
      expect(
        (read.stdout as String).trim(),
        "[['sku', 'prix', 'date'], ['A1', 1500.75, '2023-12-31T00:00:00']]",
      );
      // 2. openpyxl writes (shared strings, styles), ANATECH reads.
      final theirs = p.join(d.path, 'theirs.xlsx');
      final gen = Process.runSync('python3', [
        '-c',
        '''
import openpyxl,sys,datetime
wb=openpyxl.Workbook(); ws=wb.active; ws.title="Ventes"
ws.append(["Client","Total","Payé","Le"])
ws.append(["Kofi",2500,True,datetime.date(2024,1,15)])
ws.append(["Aïcha",99.99,False,datetime.datetime(2024,2,1,9,30)])
ws["F10"]="far away"
wb.save(sys.argv[1])
''',
        theirs,
      ]);
      expect(gen.exitCode, 0, reason: gen.stderr as String);
      final r = XlsxReader.open(theirs);
      final rows = r.rows('Ventes').toList();
      r.close();
      expect(rows[0], ['Client', 'Total', 'Payé', 'Le']);
      expect(rows[1], ['Kofi', 2500, true, DateTime.utc(2024, 1, 15)]);
      expect(rows[2], ['Aïcha', 99.99, false, DateTime.utc(2024, 2, 1, 9, 30)]);
      expect(rows.length, 10);
      expect(rows[9][5], 'far away');
    });

    test('garbage file is a format error', () {
      final d = tempDir();
      final f = p.join(d.path, 'bad.xlsx');
      File(f).writeAsStringSync('not a zip');
      expect(() => XlsxReader.open(f), throwsCode(AnatechErrorCode.formatError));
    });
  });

  group('Import engine', () {
    late AfdbContainer c;
    late Directory d;
    setUp(() {
      c = newContainer();
      d = tempDir();
    });

    String csvFile(String content) {
      final f = p.join(d.path, 'in_${content.hashCode}.csv');
      File(f).writeAsStringSync(content);
      return f;
    }

    test('preview infers types and column names', () {
      final src = _open(
        csvFile(
          'Nom;Prix unitaire;Quantité;Actif;Date achat;Téléphone\n'
          'Riz;1 500,50;3;oui;05/03/2024;0701020304\n'
          'Huile;750;10;non;2024-03-06;0708091011\n',
        ),
      );
      final pv = ImportEngine.preview(src);
      expect(pv.headers, ['Nom', 'Prix unitaire', 'Quantité', 'Actif', 'Date achat', 'Téléphone']);
      expect(pv.suggestedTypes['Prix unitaire'], FieldType.decimal);
      expect(pv.suggestedTypes['Quantité'], FieldType.integer);
      expect(pv.suggestedTypes['Actif'], FieldType.boolean);
      expect(pv.suggestedTypes['Date achat'], FieldType.date);
      expect(pv.suggestedTypes['Téléphone'], FieldType.text, reason: 'leading zeros kept');
      expect(pv.suggestedColumnNames['Prix unitaire'], 'prix_unitaire');
      expect(pv.suggestedColumnNames['Quantité'], 'quantite');
    });

    test('import into new table, then upsert by key', () {
      final f1 = csvFile('sku,label,price\nA,Riz,1500\nB,Huile,750\nA,Riz bis,1600\n');
      final plan = ImportPlan(
        table: 'products',
        mapping: {'sku': 'sku', 'label': 'label', 'price': 'price'},
        createTable: true,
        columnTypes: {'price': FieldType.decimal},
        keyColumns: ['sku'],
        duplicateMode: DuplicateMode.skip,
      );
      final r1 = ImportEngine.run(c.db, _open(f1), plan);
      expect(r1.success, isTrue);
      expect(r1.tableCreated, isTrue);
      expect(r1.inserted, 2);
      expect(r1.skippedDuplicates, 1);
      final f2 = csvFile('sku,label,price\nA,Riz premium,1700\nC,Sucre,900\n');
      final r2 = ImportEngine.run(
        c.db,
        _open(f2),
        ImportPlan(
          table: 'products',
          mapping: {'sku': 'sku', 'label': 'label', 'price': 'price'},
          keyColumns: ['sku'],
          duplicateMode: DuplicateMode.update,
        ),
      );
      expect(r2.updated, 1);
      expect(r2.inserted, 1);
      final a = c.db.query('products', const Query(where: [Filter.eq('sku', 'A')])).records.single;
      expect(a['label'], 'Riz premium');
      expect(a['price'], '1700.00');
    });

    test('abortAll: one invalid row => nothing written, detailed report', () {
      c.db.createTable(
        TableDef('t', columns: const [ColumnDef('n', FieldType.integer, required: true)]),
      );
      final f = csvFile('n\n1\n2\nabc\n4\n\n6\n');
      final r = ImportEngine.run(c.db, _open(f), ImportPlan(table: 't', mapping: {'n': 'n'}));
      expect(r.rolledBack, isTrue);
      expect(r.errors.single.row, 4);
      expect(r.errors.single.column, 'n');
      expect(c.db.count('t'), 0);
    });

    test('skipInvalid: valid rows imported, invalid reported', () {
      c.db.createTable(
        TableDef(
          't',
          columns: const [
            ColumnDef('n', FieldType.integer, required: true),
            ColumnDef('code', FieldType.text, unique: true),
          ],
        ),
      );
      final f = csvFile('n,code\n1,a\nx,b\n3,a\n4,d\n');
      final r = ImportEngine.run(
        c.db,
        _open(f),
        ImportPlan(
          table: 't',
          mapping: {'n': 'n', 'code': 'code'},
          errorMode: ErrorMode.skipInvalid,
        ),
      );
      expect(r.inserted, 2);
      expect(r.invalid, 2);
      expect(r.errors.map((e) => e.row), [3, 4]);
      expect(c.db.count('t'), 2);
    });

    test('dry run reports exactly but writes nothing', () {
      final f = csvFile('a\n1\n2\n');
      final r = ImportEngine.run(
        c.db,
        _open(f),
        ImportPlan(table: 'x', mapping: {'a': 'a'}, createTable: true, dryRun: true),
      );
      expect(r.inserted, 2);
      expect(r.dryRun, isTrue);
      expect(c.db.hasTable('x'), isFalse);
    });

    test('JSON and XLSX sources', () async {
      final j = p.join(d.path, 'data.json');
      File(j).writeAsStringSync(
        jsonEncode([
          {
            'name': 'A',
            'tags': ['x'],
          },
          {'name': 'B', 'age': 30},
        ]),
      );
      final r = ImportEngine.run(
        c.db,
        _open(j),
        ImportPlan(
          table: 'people',
          mapping: {'name': 'name', 'age': 'age', 'tags': 'tags'},
          createTable: true,
          columnTypes: {'age': FieldType.integer, 'tags': FieldType.json},
        ),
      );
      expect(r.inserted, 2, reason: r.errors.join());
      expect(c.db.query('people').records.first['tags'], ['x']);

      final x = p.join(d.path, 'data.xlsx');
      final w = XlsxWriter(x)..beginSheet('S');
      w.addRow(['when', 'amount'], header: true);
      w.addRow([DateTime.utc(2024, 1, 2), 10.5]);
      await w.close();
      final r2 = ImportEngine.run(
        c.db,
        _open(x),
        ImportPlan(
          table: 'pay',
          mapping: {'when_': 'when', 'amount': 'amount'},
          createTable: true,
          columnTypes: {'when_': FieldType.date, 'amount': FieldType.decimal},
        ),
      );
      expect(r2.inserted, 1, reason: r2.errors.join());
      final rec = c.db.query('pay').records.single;
      expect(rec['when_'], '2024-01-02');
      expect(rec['amount'], '10.50');
    });

    test('large CSV import (20k rows) streams and is atomic', () {
      final b = StringBuffer('sku,qty\n');
      for (var i = 0; i < 20000; i++) {
        b.write('S$i,$i\n');
      }
      final r = ImportEngine.run(
        c.db,
        _open(csvFile(b.toString())),
        ImportPlan(
          table: 'big',
          mapping: {'sku': 'sku', 'qty': 'qty'},
          createTable: true,
          columnTypes: {'qty': FieldType.integer},
          keyColumns: ['sku'],
        ),
      );
      expect(r.inserted, 20000);
      expect(c.db.count('big'), 20000);
    });
  });

  group('Export engine', () {
    test('table to CSV/XLSX/JSON and full database JSON round trip', () async {
      final c = newContainer();
      createShopSchema(c.db);
      final cu = c.db.insert('customers', {'name': '=cmd', 'birth': '1990-05-01'});
      c.db.insert('orders', {'customer': cu.id, 'total': '12.50'});
      final d = tempDir();
      final csv = await ExportEngine.exportTable(
        c.db,
        'customers',
        p.join(d.path, 'c.csv'),
        ExportFormat.csv,
      );
      expect(csv.rows, 1);
      expect(File(csv.path).readAsStringSync(), contains("'=cmd"));
      final x = await ExportEngine.exportTable(
        c.db,
        'orders',
        p.join(d.path, 'o.xlsx'),
        ExportFormat.xlsx,
      );
      final rr = XlsxReader.open(x.path);
      expect(rr.rows().toList()[1][5], 12.5);
      rr.close();
      final full = await ExportEngine.exportDatabase(
        c.db,
        p.join(d.path, 'all.json'),
        ExportFormat.json,
      );
      expect(full.tables, 4);
      final xl = await ExportEngine.exportDatabase(
        c.db,
        p.join(d.path, 'all.xlsx'),
        ExportFormat.xlsx,
      );
      final xr = XlsxReader.open(xl.path);
      expect(xr.sheets.first.name, '_schema');
      xr.close();
      // Re-import into a fresh container: same ids, same relations.
      final c2 = newContainer(name: 'COPY');
      final n = ExportEngine.importDatabaseJson(c2.db, full.path);
      expect(n, 2);
      expect(c2.db.get('customers', cu.id)!['name'], '=cmd');
      expect(c2.db.query('orders').records.single['customer'], cu.id);
      expect(
        () => c2.db.delete('customers', cu.id),
        throwsCode(AnatechErrorCode.constraintViolation),
      );
    });
  });
}
