# Référence de l'API (SDK 0.9)

Référence résumée de l'API publique de `package:anatech_sdk` (qui réexporte les types de
`anatech_core`). Les commentaires `///` du code font foi ; pour une documentation HTML
complète : `cd packages/anatech_sdk && dart doc` (génère `doc/api/`, non versionné).

Colonne « Permission » : permission vérifiée quand le contrôle d'accès est actif.
Colonne « Licence » : fonction requise (sinon `licenseRequired`).

## `Anatech` (instance par application)

| Membre | Description |
|---|---|
| `static Future<Anatech> initialize(AnatechConfig)` | crée/charge l'identité d'appareil, la licence |
| `AnatechConfig(dataDirectory, deviceName, licensePublicKey, defaultDatabaseDirectory)` | configuration |
| `deviceId`, `entitlements`, `databasesDirectory`, `openDatabases` | état |
| `createDatabase(name, {directory, encryptionKey, description})` | crée `<dossier>/<nom>.afdb` (Community : 3 bases ouvertes à la fois) |
| `openDatabase(path, {encryptionKey, readOnly})` | ouvre (renvoie le handle existant si déjà ouverte) |
| `inspect(path)` | manifeste et tailles sans ouvrir (sait si la base est chiffrée) |
| `recentDatabases()`, `forgetRecent(path)` | liste des bases récentes |
| `copyDatabase(from, to)`, `moveDatabase(from, to)` | copie/déplacement du conteneur fermé |
| `deleteDatabase(path, confirmName:)` | suppression, le nom exact doit être confirmé |
| `verifyBackup(pack, {password})`, `readBackupInfo(pack, {password})` | vérification (isolate) |
| `restoreBackup(pack, target, {password, encryptionKey, replaceExisting})` | restauration (isolate) |
| `installLicense(text)` → `Entitlements` | installe une licence valide ; une licence invalide est refusée, l'ancienne reste |
| `removeLicense()` | retour à Community |
| `closeAll()` | ferme toutes les bases |

## `AnatechDb` (une base ouverte)

| Méthode | Permission | Licence |
|---|---|---|
| `login(user, password)`, `logout()`, `session` | — | — |
| `tables()`, `table(name)` | read | — |
| `createTable(TableDef)`, `addColumn`, `alterColumn`, `renameColumn`, `renameTable`, `createIndex`, `dropIndex`, `createManyToMany(a, b)`, `updateTableOptions(table, {label, conflictPolicy})` | schema | — |
| `dropColumn(t, c, {confirmDataLoss})`, `dropTable(t, {confirmDataLoss})` | schema | — |
| `insert(table, values, {id})` → `Record` | insert | — |
| `update(table, id, changes, {expectedVersion})` → `Record` | update | — |
| `delete(table, id, {expectedVersion})` | delete | — |
| `get(table, id)` → `Record?` | read | — |
| `query(table, Query)` → `QueryResult` | read | — |
| `count(table, [filters])` | read | — |
| `transaction((AnatechDatabase tx) => …)` | update | — |
| `selectSql(sql, [params])` (une instruction en lecture seule) | admin | — |
| `changes` : `Stream<Set<String>>` | — | — |
| `attachFile(table, recordId, path, {name, field})`, `importFile(path)`, `filesOf(table, id)` | update / read | — |
| `previewImport(path, {sheet})` → `ImportPreview` | read | — |
| `importData(path, ImportPlan)` → `ImportReport` | insert (+update) | — |
| `exportTable(table, path, format, {where})`, `exportDatabase(path, format)` | export | — |
| `backup(destination, {BackupOptions})` | backup | — (toujours permis) |
| `backupHistory()`, `backupPolicy` | — | — |
| `setBackupPolicy(BackupPolicy)` (activée) | admin | `autoBackup` |
| `runScheduledBackup()` | — | `autoBackup` (sinon `null`) |
| `sync` (`SyncEngine` : `enable()`, `enabled`, `conflicts()`, `resolve()`, `peers()`, `compact()`) | — | — |
| `exportSyncBundle(path, {peerId, password})` | export | `multiDeviceSync` au-delà d'un pair |
| `importSyncBundle(path, {password})` → `SyncReport` | update | — |
| `startLanSync({port})` → `LanSyncServer` (`pairingCode`, `port`, `stop()`) | admin | `lanSync` |
| `syncWithLan(host, port, code)` | update | `lanSync` |
| `checkIntegrity()`, `verifyFiles()`, `stats()` | read | — |
| `changeEncryptionKey(current, new)` → nouveau `AnatechDb` | admin | — |
| `auditLog({limit, offset})` | admin | — |
| `access` (`AccessPolicy` : `addUser`, `setPassword`, `setDisabled`, `saveRole`, `users()`, `roles()`) | admin | — |
| `info()`, `rename(newName)`, `close()` | — / admin | — |

## Types principaux

| Type | Champs / valeurs |
|---|---|
| `TableDef(name, {columns, indexes, label, conflictPolicy, syncEnabled})` | `ConflictPolicy.fieldMerge` (défaut), `lastWriterWins`, `manual` |
| `ColumnDef(name, type, {required, unique, defaultValue, scale, maxLength, references, label, merge, minValue, maxValue, allowedValues})` | |
| `FieldType` | `text, integer, decimal, boolean, date, time, datetime, json, blob, fileRef, uuid` |
| `ForeignKey(table, {onDelete})` | `OnDelete.restrict` (défaut), `cascade`, `setNull` |
| `MergeStrategy` | `additive`, `lastWriterWins`, `manual` |
| `IndexDef(name, columns, {unique})` | |
| `Query({where, search, orderBy, limit = 100, offset, withTotal})` | `limit` ≤ 100 000 |
| `Filter(field, FilterOp, value)` | `eq ne lt lte gt gte contains startsWith endsWith inList isNull isNotNull` |
| `Record` | `id` (UUIDv7), `version`, `createdAt`, `updatedAt`, `values`, `operator []` |
| `ImportPlan({table, mapping, createTable, columnTypes, decimalScale, keyColumns, duplicateMode, errorMode, dryRun, sheet, hasHeaderRow})` | `DuplicateMode.insertAll/skip/update/fail`, `ErrorMode.abortAll/skipInvalid` |
| `ExportFormat` | `csv`, `xlsx`, `json` |
| `BackupOptions({includeMedia, password, note, verify})` | |
| `BackupPolicy({enabled, intervalHours = 24, keep = 7, directory, includeMedia})` | |
| `Resolution` | `keepLocal`, `takeRemote`, `custom` |
| `Permission` | `read insert update delete schema export backup admin` |
| `Role(name, {table ou '*': {permissions}})` | `Role.admin`, `Role.editor`, `Role.viewer` |
| `Edition` / `Feature` | `community developer business` / `autoBackup lanSync multiDeviceSync sdkRedistribution unlimitedContainers auditExport` |

## Erreurs : `AnatechException(code, message, {details, cause})`

`invalidArgument, validationFailed, notFound, alreadyExists, constraintViolation,
versionConflict, confirmationRequired, invalidState, locked, wrongKey, corrupted,
unsupportedVersion, permissionDenied, licenseRequired, io, formatError, sync, internal`.

## Ligne de commande `anatech`

`info`, `check`, `backup`, `verify-backup`, `restore`, `export`, `import`, `sql` : voir
[INSTALLATION.md](INSTALLATION.md#outil-en-ligne-de-commande).
