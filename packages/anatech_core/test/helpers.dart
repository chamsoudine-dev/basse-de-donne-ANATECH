import 'dart:io';

import 'package:anatech_core/anatech_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Creates a fresh temp directory removed after the test.
Directory tempDir() {
  final d = Directory.systemTemp.createTempSync('anatech_test_');
  addTearDown(() {
    if (d.existsSync()) d.deleteSync(recursive: true);
  });
  return d;
}

const deviceA = 'device-a';
const deviceB = 'device-b';

AfdbContainer newContainer({String name = 'TEST', String? key, String device = deviceA}) {
  final d = tempDir();
  final c = AfdbContainer.create(
    p.join(d.path, name),
    name: name,
    deviceId: device,
    encryptionKey: key,
  );
  addTearDown(c.close);
  return c;
}

/// A small shop schema used across tests.
void createShopSchema(AnatechDatabase db) {
  db.createTable(
    TableDef(
      'customers',
      columns: [
        const ColumnDef('name', FieldType.text, required: true, maxLength: 120),
        const ColumnDef('phone', FieldType.text, unique: true),
        const ColumnDef('vip', FieldType.boolean, defaultValue: false),
        const ColumnDef('birth', FieldType.date),
      ],
      indexes: [
        const IndexDef('by_name', ['name']),
      ],
    ),
  );
  db.createTable(
    TableDef(
      'products',
      columns: [
        const ColumnDef('sku', FieldType.text, required: true, unique: true),
        const ColumnDef('label', FieldType.text, required: true),
        const ColumnDef('price', FieldType.decimal, scale: 2, required: true, minValue: 0),
        const ColumnDef('stock', FieldType.integer, defaultValue: 0, merge: MergeStrategy.additive),
      ],
    ),
  );
  db.createTable(
    TableDef(
      'orders',
      columns: [
        const ColumnDef(
          'customer',
          FieldType.uuid,
          required: true,
          references: ForeignKey('customers'),
        ),
        const ColumnDef('total', FieldType.decimal, scale: 2),
        const ColumnDef('placed_at', FieldType.datetime),
      ],
    ),
  );
  db.createTable(
    TableDef(
      'order_lines',
      columns: [
        const ColumnDef(
          'order_id',
          FieldType.uuid,
          required: true,
          references: ForeignKey('orders', onDelete: OnDelete.cascade),
        ),
        const ColumnDef(
          'product',
          FieldType.uuid,
          required: true,
          references: ForeignKey('products'),
        ),
        const ColumnDef('qty', FieldType.integer, required: true, minValue: 1),
      ],
    ),
  );
}

Matcher throwsCode(AnatechErrorCode code) =>
    throwsA(isA<AnatechException>().having((e) => e.code, 'code', code));
