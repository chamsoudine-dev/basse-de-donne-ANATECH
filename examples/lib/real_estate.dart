/// Example 2 — Real estate management (gestion immobilière, ex. IMMO AFRICA).
///
/// Properties with photos and title deeds (managed files), owners, tenants,
/// leases and rent payments; payments use manual conflict resolution during
/// sync because money must never be overwritten silently.
library;

import 'package:anatech_sdk/anatech_sdk.dart';

class RealEstateApp {
  RealEstateApp(this.db);
  final AnatechDb db;

  static Future<RealEstateApp> setup(Anatech anatech, {String? directory}) async {
    final db = await anatech.createDatabase('Immobilier', directory: directory);
    await db.createTable(
      TableDef(
        'proprietaires',
        columns: const [
          ColumnDef('nom', FieldType.text, required: true),
          ColumnDef('telephone', FieldType.text),
        ],
      ),
    );
    await db.createTable(
      TableDef(
        'biens',
        columns: const [
          ColumnDef('reference', FieldType.text, required: true, unique: true),
          ColumnDef(
            'type',
            FieldType.text,
            required: true,
            allowedValues: ['appartement', 'villa', 'terrain', 'bureau', 'magasin'],
          ),
          ColumnDef('ville', FieldType.text, required: true),
          ColumnDef('quartier', FieldType.text),
          ColumnDef('loyer_mensuel', FieldType.decimal, scale: 0),
          ColumnDef(
            'proprietaire',
            FieldType.uuid,
            required: true,
            references: ForeignKey('proprietaires'),
          ),
          ColumnDef('titre_foncier', FieldType.fileRef),
          ColumnDef('caracteristiques', FieldType.json),
        ],
        indexes: const [
          IndexDef('par_ville', ['ville', 'quartier']),
        ],
      ),
    );
    await db.createTable(
      TableDef(
        'locataires',
        columns: const [
          ColumnDef('nom', FieldType.text, required: true),
          ColumnDef('piece_identite', FieldType.text),
        ],
      ),
    );
    await db.createTable(
      TableDef(
        'baux',
        columns: const [
          ColumnDef('bien', FieldType.uuid, required: true, references: ForeignKey('biens')),
          ColumnDef(
            'locataire',
            FieldType.uuid,
            required: true,
            references: ForeignKey('locataires'),
          ),
          ColumnDef('debut', FieldType.date, required: true),
          ColumnDef('fin', FieldType.date),
          ColumnDef('loyer', FieldType.decimal, scale: 0, required: true),
        ],
      ),
    );
    await db.createTable(
      TableDef(
        'paiements',
        conflictPolicy: ConflictPolicy.manual,
        columns: const [
          ColumnDef(
            'bail',
            FieldType.uuid,
            required: true,
            references: ForeignKey('baux', onDelete: OnDelete.restrict),
          ),
          ColumnDef('mois', FieldType.text, required: true),
          ColumnDef('montant', FieldType.decimal, scale: 0, required: true, minValue: 0),
          ColumnDef('date_paiement', FieldType.date, required: true),
        ],
        indexes: const [
          IndexDef('un_par_mois', ['bail', 'mois'], unique: true),
        ],
      ),
    );
    return RealEstateApp(db);
  }

  /// Rent status of a lease for a month.
  Future<String> rentStatus(String leaseId, String month) async {
    final paid = await db.query(
      'paiements',
      Query(where: [Filter.eq('bail', leaseId), Filter.eq('mois', month)]),
    );
    return paid.records.isEmpty ? 'impayé' : 'payé';
  }

  Future<List<Record>> propertiesIn(String city) async =>
      (await db.query('biens', Query(where: [Filter.eq('ville', city)]))).records;
}
