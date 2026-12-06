/// Example 3 — Employee management (gestion des employés).
///
/// Departments, employees, salaries, leave requests; roles so that a
/// manager reads employees but only HR reads salaries; payroll export to
/// Excel; import of an existing staff list from Excel/CSV.
library;

import 'package:anatech_sdk/anatech_sdk.dart';

class HrApp {
  HrApp(this.db);
  final AnatechDb db;

  static Future<HrApp> setup(Anatech anatech, {String? directory}) async {
    final db = await anatech.createDatabase('RH', directory: directory);
    await db.createTable(
      TableDef(
        'services',
        columns: const [ColumnDef('nom', FieldType.text, required: true, unique: true)],
      ),
    );
    await db.createTable(
      TableDef(
        'employes',
        columns: const [
          ColumnDef('matricule', FieldType.text, required: true, unique: true),
          ColumnDef('nom', FieldType.text, required: true),
          ColumnDef('prenom', FieldType.text),
          ColumnDef(
            'service',
            FieldType.uuid,
            references: ForeignKey('services', onDelete: OnDelete.setNull),
          ),
          ColumnDef('embauche', FieldType.date),
          ColumnDef('actif', FieldType.boolean, defaultValue: true),
          ColumnDef('photo', FieldType.fileRef),
        ],
      ),
    );
    await db.createTable(
      TableDef(
        'salaires',
        columns: const [
          ColumnDef(
            'employe',
            FieldType.uuid,
            required: true,
            references: ForeignKey('employes', onDelete: OnDelete.cascade),
          ),
          ColumnDef('mois', FieldType.text, required: true),
          ColumnDef('brut', FieldType.decimal, scale: 0, required: true),
          ColumnDef('net', FieldType.decimal, scale: 0, required: true),
        ],
      ),
    );
    await db.createTable(
      TableDef(
        'conges',
        columns: const [
          ColumnDef(
            'employe',
            FieldType.uuid,
            required: true,
            references: ForeignKey('employes', onDelete: OnDelete.cascade),
          ),
          ColumnDef('debut', FieldType.date, required: true),
          ColumnDef('fin', FieldType.date, required: true),
          ColumnDef(
            'statut',
            FieldType.text,
            defaultValue: 'demande',
            allowedValues: ['demande', 'accepte', 'refuse'],
          ),
        ],
      ),
    );
    db.access.saveRole(
      const Role('manager', {
        'employes': {Permission.read},
        'services': {Permission.read},
        'conges': {Permission.read, Permission.update},
      }),
    );
    db.access.saveRole(
      const Role('rh', {
        '*': {
          Permission.read,
          Permission.insert,
          Permission.update,
          Permission.delete,
          Permission.export,
        },
      }),
    );
    return HrApp(db);
  }

  /// Imports employees from an Excel/CSV list with columns
  /// "Matricule", "Nom", "Prénom", "Date d'embauche".
  Future<ImportReport> importStaff(String path) => db.importData(
    path,
    ImportPlan(
      table: 'employes',
      mapping: {
        'matricule': 'Matricule',
        'nom': 'Nom',
        'prenom': 'Prénom',
        'embauche': "Date d'embauche",
      },
      keyColumns: ['matricule'],
      duplicateMode: DuplicateMode.update,
      errorMode: ErrorMode.skipInvalid,
    ),
  );

  Future<ExportResult> exportPayroll(String month, String path) =>
      db.exportTable('salaires', path, ExportFormat.xlsx, where: [Filter.eq('mois', month)]);
}
