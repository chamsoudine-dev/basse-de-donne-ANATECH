import 'dart:typed_data';

import 'package:anatech_core/anatech_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  group('ValueCodec', () {
    const c = ValueCodec();
    test('decimal is exact and refuses silent rounding', () {
      expect(c.encode(FieldType.decimal, '12.5', scale: 2), 1250);
      expect(c.encode(FieldType.decimal, 0.1, scale: 2), 10);
      expect(c.encode(FieldType.decimal, '-0.07', scale: 2), -7);
      expect(c.encode(FieldType.decimal, '1.500', scale: 2), 150);
      expect(
        () => c.encode(FieldType.decimal, '1.555', scale: 2),
        throwsCode(AnatechErrorCode.validationFailed),
      );
      expect(c.encode(FieldType.decimal, '1 250,75', scale: 2, lenient: true), 125075);
      expect(ValueCodec.formatScaled(-7, 2), '-0.07');
      expect(ValueCodec.formatScaled(125075, 2), '1250.75');
    });
    test('dates and times are validated', () {
      expect(c.encode(FieldType.date, '2024-02-29'), '2024-02-29');
      expect(
        () => c.encode(FieldType.date, '2023-02-29'),
        throwsCode(AnatechErrorCode.validationFailed),
      );
      expect(c.encode(FieldType.date, '05/03/2024', lenient: true), '2024-03-05');
      expect(c.encode(FieldType.date, 45000, lenient: true), '2023-03-15');
      expect(c.encode(FieldType.time, '9:05'.padLeft(5, '0')), '09:05:00');
      expect(
        c.encode(FieldType.datetime, DateTime.utc(2024, 1, 2, 3, 4, 5)),
        '2024-01-02T03:04:05.000Z',
      );
    });
    test('booleans, json, uuid', () {
      expect(c.encode(FieldType.boolean, true), 1);
      expect(c.encode(FieldType.boolean, 'oui', lenient: true), 1);
      expect(
        () => c.encode(FieldType.boolean, 'oui'),
        throwsCode(AnatechErrorCode.validationFailed),
      );
      expect(
        c.encode(FieldType.json, {
          'a': [1, 2],
        }),
        '{"a":[1,2]}',
      );
      expect(() => c.encode(FieldType.json, '{bad'), throwsCode(AnatechErrorCode.validationFailed));
      expect(() => c.encode(FieldType.uuid, 'nope'), throwsCode(AnatechErrorCode.validationFailed));
    });
  });

  group('Identifiers', () {
    test('reject injection attempts and reserved names', () {
      expect(Identifiers.isValid('clients'), isTrue);
      expect(Identifiers.isValid('x"; DROP TABLE t; --'), isFalse);
      expect(Identifiers.isValid('_anatech_meta'), isFalse);
      expect(Identifiers.isValid('sqlite_master'), isFalse);
      expect(Identifiers.isValid('1abc'), isFalse);
      expect(
        () => TableDef('bad name', columns: const []).validateDefinition(),
        throwsCode(AnatechErrorCode.invalidArgument),
      );
    });

    test('record ids are valid UUIDv7, unique and strictly increasing (same millisecond)', () {
      final ids = [for (var i = 0; i < 20000; i++) newId()];
      final re = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
      expect(ids.every(re.hasMatch), isTrue);
      for (var i = 1; i < ids.length; i++) {
        expect(ids[i].compareTo(ids[i - 1]), greaterThan(0), reason: '${ids[i - 1]} ${ids[i]}');
      }
      final ms = int.parse(ids.first.replaceAll('-', '').substring(0, 12), radix: 16);
      expect((ms - DateTime.now().millisecondsSinceEpoch).abs(), lessThan(60000));
    });

    test('rows inserted in the same millisecond keep insertion order', () {
      final db = newContainer().db;
      db.createTable(TableDef('t', columns: const [ColumnDef('n', FieldType.integer)]));
      db.transaction(() {
        for (var i = 0; i < 500; i++) {
          db.insert('t', {'n': i});
        }
      });
      final got = [for (final r in db.query('t', const Query(limit: 500)).records) r['n']];
      expect(got, [for (var i = 0; i < 500; i++) i]);
    });
  });

  group('AnatechDatabase CRUD', () {
    late AfdbContainer c;
    late AnatechDatabase db;
    setUp(() {
      c = newContainer();
      db = c.db;
      createShopSchema(db);
    });

    test('insert / get / update / delete with versions', () {
      final r = db.insert('customers', {'name': 'Awa', 'phone': '+22670000000'});
      expect(r.version, 1);
      expect(r['vip'], false, reason: 'default value applied');
      final u = db.update('customers', r.id, {'vip': true}, expectedVersion: 1);
      expect(u.version, 2);
      expect(u['vip'], true);
      expect(
        () => db.update('customers', r.id, {'vip': false}, expectedVersion: 1),
        throwsCode(AnatechErrorCode.versionConflict),
      );
      db.delete('customers', r.id);
      expect(db.get('customers', r.id), isNull);
    });

    test('validation: required, unknown column, maxLength, min, system cols', () {
      expect(() => db.insert('customers', {}), throwsCode(AnatechErrorCode.validationFailed));
      expect(
        () => db.insert('customers', {'name': 'x', 'nope': 1}),
        throwsCode(AnatechErrorCode.validationFailed),
      );
      expect(
        () => db.insert('customers', {'name': 'x' * 121}),
        throwsCode(AnatechErrorCode.validationFailed),
      );
      expect(
        () => db.insert('products', {'sku': 'A', 'label': 'a', 'price': '-1'}),
        throwsCode(AnatechErrorCode.validationFailed),
      );
      expect(
        () => db.insert('customers', {'name': 'x', '_version': 9}),
        throwsCode(AnatechErrorCode.invalidArgument),
      );
    });

    test('unique constraint maps to constraintViolation', () {
      db.insert('customers', {'name': 'A', 'phone': '1'});
      expect(
        () => db.insert('customers', {'name': 'B', 'phone': '1'}),
        throwsCode(AnatechErrorCode.constraintViolation),
      );
    });

    test('foreign keys: restrict and cascade', () {
      final cu = db.insert('customers', {'name': 'A'});
      final p = db.insert('products', {'sku': 'S1', 'label': 'Riz', 'price': '1500'});
      final o = db.insert('orders', {'customer': cu.id, 'total': '1500.00'});
      db.insert('order_lines', {'order_id': o.id, 'product': p.id, 'qty': 1});
      expect(
        () => db.insert('orders', {'customer': newId()}),
        throwsCode(AnatechErrorCode.constraintViolation),
      );
      expect(() => db.delete('customers', cu.id), throwsCode(AnatechErrorCode.constraintViolation));
      db.delete('orders', o.id);
      expect(db.count('order_lines'), 0, reason: 'cascade');
    });

    test('transactions are atomic; nested savepoints roll back partially', () {
      expect(
        () => db.transaction(() {
          db.insert('customers', {'name': 'A'});
          throw StateError('boom');
        }),
        throwsStateError,
      );
      expect(db.count('customers'), 0);
      db.transaction(() {
        db.insert('customers', {'name': 'outer'});
        try {
          db.transaction(() {
            db.insert('customers', {'name': 'inner'});
            throw StateError('inner');
          });
        } on StateError {
          // swallow
        }
      });
      expect(db.count('customers'), 1);
    });

    test('query: filters, search, sort, pagination, total', () {
      for (var i = 0; i < 30; i++) {
        db.insert('products', {
          'sku': 'S$i',
          'label': i.isEven ? 'Riz $i' : 'Huile $i',
          'price': '${i * 100}.50',
          'stock': i,
        });
      }
      final r = db.query(
        'products',
        const Query(
          where: [Filter('price', FilterOp.gte, '1000')],
          search: 'riz',
          orderBy: [Sort('stock', descending: true)],
          limit: 5,
          withTotal: true,
        ),
      );
      expect(r.total, 10);
      expect(r.records.first['stock'], 28);
      expect(r.records.first['price'], '2800.50');
      expect(
        db.count('products', [
          const Filter('sku', FilterOp.inList, ['S1', 'S2']),
        ]),
        2,
      );
      expect(db.scan('products', pageSize: 7).length, 30);
      expect(
        db.query('products', const Query(where: [Filter('label', FilterOp.contains, '%')])).records,
        isEmpty,
        reason: 'LIKE wildcards are escaped',
      );
    });

    test('selectSql is read-only and parameterized', () {
      db.insert('customers', {'name': 'A'});
      expect(
        db.selectSql('SELECT count(*) AS n FROM customers WHERE name = ?', ['A']).first['n'],
        1,
      );
      expect(
        () => db.selectSql('DELETE FROM customers'),
        throwsCode(AnatechErrorCode.permissionDenied),
      );
      expect(
        () => db.selectSql('SELECT 1; DELETE FROM customers'),
        throwsCode(AnatechErrorCode.invalidArgument),
      );
    });

    test('blob and json round trip', () {
      db.createTable(
        TableDef(
          'docs',
          columns: const [ColumnDef('data', FieldType.blob), ColumnDef('meta', FieldType.json)],
        ),
      );
      final r = db.insert('docs', {
        'data': Uint8List.fromList([1, 2, 3]),
        'meta': {'k': 'v'},
      });
      final g = db.get('docs', r.id)!;
      expect(g['data'], [1, 2, 3]);
      expect(g['meta'], {'k': 'v'});
    });

    test('cache is invalidated by writes and rollback', () {
      final r = db.insert('customers', {'name': 'A'});
      db.get('customers', r.id);
      db.update('customers', r.id, {'name': 'B'});
      expect(db.get('customers', r.id)!['name'], 'B');
      try {
        db.transaction(() {
          db.update('customers', r.id, {'name': 'C'});
          expect(db.get('customers', r.id)!['name'], 'C');
          throw StateError('x');
        });
      } on StateError {
        // expected
      }
      expect(db.get('customers', r.id)!['name'], 'B');
    });
  });

  group('Schema evolution never loses data silently', () {
    late AnatechDatabase db;
    setUp(() {
      db = newContainer().db;
      createShopSchema(db);
    });

    test('add, rename, alter, drop column', () {
      final r = db.insert('products', {'sku': 'A', 'label': 'x', 'price': '10'});
      db.addColumn('products', const ColumnDef('note', FieldType.text));
      db.addColumn(
        'products',
        const ColumnDef('active', FieldType.boolean, required: true, defaultValue: true),
      );
      expect(db.get('products', r.id)!['active'], true);
      expect(
        () => db.addColumn('products', const ColumnDef('code', FieldType.text, required: true)),
        throwsCode(AnatechErrorCode.validationFailed),
      );
      db.addColumn('products', const ColumnDef('barcode', FieldType.text, unique: true));
      db.renameColumn('products', 'note', 'comment');
      db.update('products', r.id, {'comment': '42'});
      db.alterColumn('products', const ColumnDef('comment', FieldType.integer));
      expect(db.get('products', r.id)!['comment'], 42);
      db.update('products', r.id, {'label': 'texte'});
      expect(
        () => db.alterColumn('products', const ColumnDef('label', FieldType.integer)),
        throwsCode(AnatechErrorCode.validationFailed),
      );
      expect(db.get('products', r.id)!['label'], 'texte', reason: 'unchanged');
      expect(
        () => db.dropColumn('products', 'comment'),
        throwsCode(AnatechErrorCode.confirmationRequired),
      );
      db.dropColumn('products', 'comment', confirmDataLoss: true);
      expect(db.table('products').column('comment'), isNull);
      expect(db.get('products', r.id)!['sku'], 'A');
      expect(db.checkIntegrity().ok, isTrue);
    });

    test('rebuild keeps foreign keys of referencing tables', () {
      final cu = db.insert('customers', {'name': 'A'});
      db.insert('orders', {'customer': cu.id});
      db.addColumn('customers', const ColumnDef('email', FieldType.text, unique: true));
      db.renameTable('customers', 'clients');
      expect(() => db.delete('clients', cu.id), throwsCode(AnatechErrorCode.constraintViolation));
      expect(db.table('orders').column('customer')!.references!.table, 'clients');
      expect(db.checkIntegrity().ok, isTrue, reason: db.checkIntegrity().toString());
    });

    test('drop table requires confirmation and no references', () {
      db.insert('customers', {'name': 'A'});
      expect(
        () => db.dropTable('customers', confirmDataLoss: true),
        throwsCode(AnatechErrorCode.constraintViolation),
      );
      final p = db.insert('products', {'sku': 'x', 'label': 'x', 'price': 1});
      db.dropTable('order_lines');
      expect(() => db.dropTable('products'), throwsCode(AnatechErrorCode.confirmationRequired));
      db.dropTable('products', confirmDataLoss: true);
      expect(db.hasTable('products'), isFalse);
      expect(p.id, isNotEmpty);
    });

    test('regression: schema changes inside a rolled-back transaction vanish', () {
      try {
        db.transaction(() {
          db.createTable(TableDef('temp', columns: const [ColumnDef('a', FieldType.text)]));
          db.addColumn('customers', const ColumnDef('extra', FieldType.text));
          throw StateError('cancel');
        });
      } on StateError {
        // expected
      }
      expect(db.hasTable('temp'), isFalse);
      expect(db.table('customers').column('extra'), isNull);
      db.createTable(TableDef('temp', columns: const [ColumnDef('a', FieldType.text)]));
    });

    test('many-to-many junction', () {
      db.createTable(TableDef('tags', columns: const [ColumnDef('label', FieldType.text)]));
      final j = db.createManyToMany('products', 'tags');
      final p = db.insert('products', {'sku': 'x', 'label': 'x', 'price': 1});
      final t = db.insert('tags', {'label': 'bio'});
      db.insert(j.name, {'products_id': p.id, 'tags_id': t.id});
      expect(
        () => db.insert(j.name, {'products_id': p.id, 'tags_id': t.id}),
        throwsCode(AnatechErrorCode.constraintViolation),
      );
      db.delete('tags', t.id);
      expect(db.count(j.name), 0);
    });

    test('indexes', () {
      db.createIndex('products', const IndexDef('by_label_price', ['label', 'price']));
      expect(db.table('products').indexes.map((i) => i.name), contains('by_label_price'));
      db.dropIndex('products', 'by_label_price');
      expect(db.table('products').indexes, isEmpty);
    });
  });

  group('Audit log', () {
    test('hash chain detects tampering', () {
      final c = newContainer();
      createShopSchema(c.db);
      expect(c.db.verifyAuditChain(), isNull);
      expect(c.db.auditLog().length, greaterThan(3));
      c.db.raw.execute("UPDATE _anatech_audit SET target = 'forged' WHERE seq = 2");
      expect(c.db.verifyAuditChain(), 2);
      expect(c.db.checkIntegrity().ok, isFalse);
    });
  });

  test('required text rejects blank strings; optional text keeps them', () {
    final c = newContainer();
    c.db.createTable(
      TableDef(
        't',
        columns: const [
          ColumnDef('code', FieldType.text, required: true),
          ColumnDef('note', FieldType.text),
        ],
      ),
    );
    expect(() => c.db.insert('t', {'code': '   '}), throwsCode(AnatechErrorCode.validationFailed));
    final r = c.db.insert('t', {'code': 'A', 'note': ''});
    expect(r['note'], '');
  });
}
