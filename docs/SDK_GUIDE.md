# Guide du SDK ANATECH

Le SDK (`packages/anatech_sdk`) est l'API à utiliser dans une application Dart ou Flutter.
Il ajoute au moteur les sessions utilisateurs, les permissions, les licences, la liste des
bases récentes et un flux de notifications. Toutes ses méthodes sont asynchrones et lèvent
`AnatechException` avec un code normalisé (`AnatechErrorCode`).

Exemples complets et testés : `examples/lib/shop.dart` (boutique), `real_estate.dart`
(immobilier), `hr.dart` (ressources humaines) ; `dart run examples/bin/demo.dart`.

## 1. Installation

Le SDK n'est pas publié sur pub.dev. Méthode **testée** : ajouter votre application comme
membre de l'espace de travail du dépôt (comme `examples/` et `apps/anatech_studio`), ou
cloner le dépôt à côté et dépendre par chemin :

```yaml
dependencies:
  anatech_sdk:
    path: ../basse-de-donne-ANATECH/packages/anatech_sdk
hooks:
  user_defines:
    sqlite3:
      source: sqlite3mc   # obligatoire : active le chiffrement (SQLite3 Multiple Ciphers)
```

(Une dépendance `git:` n'a pas été testée : les paquets déclarent `resolution: workspace`.)

Le bloc `hooks.user_defines` doit figurer dans le `pubspec.yaml` de l'application ou de la
racine de l'espace de travail. Sans lui, SQLite est compilé sans chiffrement : le moteur le
détecte et **refuse** toute clé ou mot de passe (`invalidState`) au lieu d'écrire en clair.

## 2. Initialiser

```dart
import 'package:anatech_sdk/anatech_sdk.dart';

final anatech = await Anatech.initialize(AnatechConfig(
  dataDirectory: supportDir,          // Android : getApplicationSupportDirectory()
  deviceName: 'Caisse 1',
  licensePublicKey: issuerPublicKey,  // optionnel ; sinon édition Community
));
```

## 3. Créer une base et un schéma

```dart
final db = await anatech.createDatabase('Boutique');      // <dossier>/Boutique.afdb
await db.createTable(TableDef('produits', columns: const [
  ColumnDef('code', FieldType.text, required: true, unique: true),
  ColumnDef('prix', FieldType.decimal, scale: 0, minValue: 0),     // montant exact
  ColumnDef('stock', FieldType.integer, defaultValue: 0,
      merge: MergeStrategy.additive),                              // fusion additive en synchro
  ColumnDef('categorie', FieldType.text, allowedValues: ['A', 'B']),
]));
await db.createIndex('produits', const IndexDef('idx_categorie', ['categorie']));
```

Types : `text, integer, decimal, boolean, date, time, datetime, json, blob, fileRef, uuid`.
Les décimaux sont stockés en entiers mis à l'échelle (aucune erreur d'arrondi) et rendus
sous forme de chaîne exacte (`"1500.50"`). Relations : `references: ForeignKey('clients',
onDelete: OnDelete.restrict | cascade | setNull)` ; plusieurs-à-plusieurs :
`createManyToMany('cours', 'etudiants')`.

Modifications destructrices (`dropColumn`, `dropTable`) : `confirmDataLoss: true`
obligatoire, sinon `confirmationRequired`.

## 4. Lire et écrire

```dart
final p = await db.insert('produits', {'code': 'R01', 'prix': 1500, 'stock': 12});
await db.update('produits', p.id, {'stock': 10}, expectedVersion: p.version); // verrou optimiste
final page = await db.query('produits', const Query(
  where: [Filter('prix', FilterOp.lt, 5000)],
  orderBy: [Sort('code')], limit: 50, offset: 0, withTotal: true));
final n = await db.count('produits');
```

Filtres : `eq, ne, lt, lte, gt, gte, contains, startsWith, endsWith, inList, isNull,
isNotNull` (combinés par ET) ; `search` cherche dans toutes les colonnes texte.
`limit` est plafonné à 100 000 : pour parcourir une grande table, utilisez
`db.engine.scan()`.

### Transactions

```dart
await db.transaction((tx) {
  final v = tx.insert('ventes', {...});
  tx.update('produits', id, {'stock': stock - 2});
  if (stock < 2) throw AnatechException(AnatechErrorCode.validationFailed, 'Stock');
  return v;                       // tout ou rien
});
```

À l'intérieur, l'API est synchrone (`AnatechDatabase`) : ne pas y faire d'`await`.

### Notifications

`db.changes` émet l'ensemble des tables modifiées après chaque validation : idéal pour
rafraîchir une interface.

## 5. Fichiers joints

```dart
final f = await db.attachFile('biens', bienId, '/chemin/titre.pdf', field: 'titre_foncier');
final liste = await db.filesOf('biens', bienId);
```

Les fichiers sont copiés dans le conteneur, dédupliqués par SHA-256, contrôlés (taille,
extensions exécutables refusées, signature binaire). **Ils ne sont pas chiffrés** dans le
conteneur (voir SECURITY.md).

## 6. Import et export Excel / CSV / JSON

```dart
final pv = await db.previewImport('stock.xlsx', sheet: 'Feuil1'); // en-têtes, types suggérés
final r = await db.importData('stock.xlsx', ImportPlan(
  table: 'produits', sheet: 'Feuil1',
  mapping: {'code': 'Code article', 'prix': 'Prix', 'stock': 'Qté'},
  keyColumns: ['code'], duplicateMode: DuplicateMode.update,
  errorMode: ErrorMode.skipInvalid, dryRun: true));          // simulation
print(r.toJson());                                            // rapport ligne par ligne
await db.exportTable('produits', 'produits.xlsx', ExportFormat.xlsx);
```

Excel est un format d'**échange**, jamais le stockage.

## 7. Utilisateurs et permissions

```dart
await db.access.addUser('admin', 'mot de passe long', 'admin'); // active le contrôle d'accès
await db.access.addUser('caisse', '…', 'editor');
db.access.saveRole(const Role('rh', {'employes': {Permission.read, Permission.update}}));
await db.login('caisse', '…');
```

Rôles prédéfinis : `admin`, `editor` (lecture, écriture, suppression, export), `viewer`.
Mots de passe hachés (PBKDF2-SHA256, 150 000 itérations, sel). Dès qu'un utilisateur existe,
toute opération sans session est refusée (`permissionDenied`). Les actions sont journalisées
dans l'audit avec le nom de l'utilisateur.

## 8. Sauvegarde

```dart
final r = await db.backup('/media/usb/', options: const BackupOptions(password: '…'));
await anatech.verifyBackup(r.path, password: '…');
await anatech.restoreBackup(r.path, '/autre/emplacement/Boutique.afdb', password: '…');
```

Voir [BACKUP_AND_RESTORE.md](BACKUP_AND_RESTORE.md).

## 9. Synchronisation

```dart
db.sync.enable();                                   // à faire avant les saisies à synchroniser
await db.exportSyncBundle('vers_B.afsync', password: '…');
final rep = await db.importSyncBundle('de_B.afsync', password: '…');
for (final c in db.sync.conflicts()) {
  db.sync.resolve(c.id, Resolution.keepLocal);
}
```

Réseau local (édition Business) : `startLanSync()` d'un côté, `syncWithLan(hote, port, code)`
de l'autre. Voir [SYNC_ARCHITECTURE.md](SYNC_ARCHITECTURE.md).

## 10. Chiffrement

```dart
var db = await anatech.createDatabase('RH', encryptionKey: cle);   // clé fournie par l'utilisateur
db = await db.changeEncryptionKey(cle, nouvelleCle);              // renvoie un nouveau handle
```

Ne mettez **jamais** de clé dans le code source. Dans une application Flutter, stockez-la
seulement si l'utilisateur le demande, dans `flutter_secure_storage` (comme Studio).

## 11. Erreurs

| Code | Signification courante |
|---|---|
| `validationFailed` | valeur hors type/contrainte (message indique la colonne) |
| `constraintViolation` | unicité, clé étrangère |
| `versionConflict` | l'enregistrement a changé depuis sa lecture |
| `wrongKey` | clé de chiffrement ou mot de passe incorrect |
| `locked` | base ouverte par un autre processus |
| `permissionDenied`, `licenseRequired` | droits ou édition insuffisants |
| `corrupted`, `unsupportedVersion` | fichier endommagé ou trop récent |

## 12. Bonnes pratiques

* Regroupez les écritures en transactions (≈ 15 000 lignes/s contre ≈ 3 500 avec une
  transaction par ligne, mesuré).
* Paginez (`limit` ≤ quelques centaines dans une interface).
* Fermez les bases (`db.close()` ou `anatech.closeAll()`).
* Planifiez des sauvegardes et une copie hors appareil.
