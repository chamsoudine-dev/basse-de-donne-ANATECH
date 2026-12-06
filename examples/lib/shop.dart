/// Example 1 — Shop management (gestion de boutique).
///
/// Products with exact prices (FCFA), stock that merges additively across
/// devices, customers, sales with lines, and an atomic "sell" operation that
/// refuses to sell more than the stock.
library;

import 'package:anatech_sdk/anatech_sdk.dart';

class ShopApp {
  ShopApp(this.db);
  final AnatechDb db;

  static Future<ShopApp> setup(Anatech anatech, {String? directory}) async {
    final db = await anatech.createDatabase('Boutique', directory: directory);
    await db.createTable(
      TableDef(
        'produits',
        label: 'Produits',
        columns: const [
          ColumnDef('code', FieldType.text, required: true, unique: true),
          ColumnDef('libelle', FieldType.text, required: true),
          ColumnDef('prix', FieldType.decimal, scale: 0, required: true, minValue: 0),
          // Additive: a sale on one device and a delivery on another both count.
          ColumnDef(
            'stock',
            FieldType.integer,
            defaultValue: 0,
            minValue: 0,
            merge: MergeStrategy.additive,
          ),
        ],
      ),
    );
    await db.createTable(
      TableDef(
        'clients',
        columns: const [
          ColumnDef('nom', FieldType.text, required: true),
          ColumnDef('telephone', FieldType.text, unique: true),
        ],
      ),
    );
    await db.createTable(
      TableDef(
        'ventes',
        columns: const [
          ColumnDef('client', FieldType.uuid, references: ForeignKey('clients')),
          ColumnDef('date', FieldType.datetime, required: true),
          ColumnDef('total', FieldType.decimal, scale: 0, required: true),
        ],
      ),
    );
    await db.createTable(
      TableDef(
        'lignes_vente',
        columns: const [
          ColumnDef(
            'vente',
            FieldType.uuid,
            required: true,
            references: ForeignKey('ventes', onDelete: OnDelete.cascade),
          ),
          ColumnDef('produit', FieldType.uuid, required: true, references: ForeignKey('produits')),
          ColumnDef('quantite', FieldType.integer, required: true, minValue: 1),
          ColumnDef('prix_unitaire', FieldType.decimal, scale: 0, required: true),
        ],
      ),
    );
    return ShopApp(db);
  }

  Future<Record> addProduct(String code, String label, int price, int stock) =>
      db.insert('produits', {'code': code, 'libelle': label, 'prix': price, 'stock': stock});

  /// Records a sale atomically: lines, stock decrements and total — or
  /// nothing at all if any product lacks stock.
  Future<Record> sell(String? clientId, Map<String, int> quantities) {
    return db.transaction((tx) {
      var total = BigInt.zero;
      final sale = tx.insert('ventes', {'client': clientId, 'date': DateTime.now(), 'total': 0});
      for (final e in quantities.entries) {
        final p =
            tx.get('produits', e.key) ??
            (throw AnatechException(AnatechErrorCode.notFound, 'Produit inconnu'));
        final stock = p['stock'] as int;
        if (stock < e.value) {
          throw AnatechException(
            AnatechErrorCode.validationFailed,
            'Stock insuffisant pour ${p['libelle']} ($stock disponible)',
          );
        }
        tx.update('produits', p.id, {'stock': stock - e.value});
        tx.insert('lignes_vente', {
          'vente': sale.id,
          'produit': p.id,
          'quantite': e.value,
          'prix_unitaire': p['prix'],
        });
        total += BigInt.parse(p['prix'] as String) * BigInt.from(e.value);
      }
      return tx.update('ventes', sale.id, {'total': total.toString()});
    });
  }

  Future<List<Record>> lowStock(int threshold) async => (await db.query(
    'produits',
    Query(where: [Filter('stock', FilterOp.lt, threshold)], orderBy: const [Sort('stock')]),
  )).records;
}
