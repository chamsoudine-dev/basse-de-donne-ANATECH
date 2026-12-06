import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:anatech_core/anatech_core.dart';
import 'package:path/path.dart' as p;

import 'access.dart';

/// Configuration of an ANATECH installation.
class AnatechConfig {
  const AnatechConfig({
    required this.dataDirectory,
    this.deviceName = '',
    this.licensePublicKey,
    this.defaultDatabaseDirectory,
  });

  /// Folder for installation state (device identity, recent list, license).
  /// On Android use the app support directory; on Windows %APPDATA%.
  final String dataDirectory;
  final String deviceName;

  /// Ed25519 public key of the license issuer (raw 32 bytes). When null,
  /// licenses cannot be verified and the Community edition applies.
  final List<int>? licensePublicKey;

  /// Where new databases go by default (defaults to `<data>/databases`).
  final String? defaultDatabaseDirectory;
}

class RecentDatabase {
  RecentDatabase(this.path, this.name, this.lastOpened, this.encrypted);
  final String path;
  final String name;
  final String lastOpened;
  final bool encrypted;
  bool get exists => Directory(path).existsSync();
  Map<String, Object?> toJson() => {
    'path': path,
    'name': name,
    'lastOpened': lastOpened,
    'encrypted': encrypted,
  };
  factory RecentDatabase.fromJson(Map<String, Object?> j) => RecentDatabase(
    j['path'] as String,
    j['name'] as String,
    j['lastOpened'] as String,
    j['encrypted'] as bool? ?? false,
  );
}

/// Entry point of the ANATECH SDK.
///
/// ```dart
/// final anatech = await Anatech.initialize(AnatechConfig(dataDirectory: dir));
/// final db = await anatech.createDatabase('BOUTIQUE');
/// await db.createTable(TableDef('clients', columns: [
///   ColumnDef('nom', FieldType.text, required: true),
/// ]));
/// final c = await db.insert('clients', {'nom': 'Awa'});
/// ```
class Anatech {
  Anatech._(this.config, this.deviceId, this._entitlements);

  final AnatechConfig config;
  final String deviceId;
  Entitlements _entitlements;
  final Map<String, AnatechDb> _open = {};

  Entitlements get entitlements => _entitlements;
  String get databasesDirectory =>
      config.defaultDatabaseDirectory ?? p.join(config.dataDirectory, 'databases');

  static Future<Anatech> initialize(AnatechConfig config) async {
    Directory(config.dataDirectory).createSync(recursive: true);
    final idFile = File(p.join(config.dataDirectory, 'device.json'));
    String deviceId;
    if (idFile.existsSync()) {
      deviceId = (jsonDecode(idFile.readAsStringSync()) as Map)['deviceId'] as String;
    } else {
      deviceId = newRandomId();
      idFile.writeAsStringSync(jsonEncode({'deviceId': deviceId, 'createdAt': nowIso()}));
    }
    final a = Anatech._(config, deviceId, Entitlements.community);
    await a._loadLicense();
    return a;
  }

  File get _licenseFile => File(p.join(config.dataDirectory, 'license.json'));
  File get _recentFile => File(p.join(config.dataDirectory, 'recent.json'));

  Future<void> _loadLicense() async {
    final key = config.licensePublicKey;
    if (key == null || !_licenseFile.existsSync()) {
      _entitlements = Entitlements.community;
      return;
    }
    try {
      final l = License.decode(_licenseFile.readAsStringSync());
      _entitlements = await LicenseVerifier(key).evaluate(l, deviceId: deviceId);
    } on AnatechException {
      _entitlements = Entitlements.community;
    }
  }

  /// Installs a license file. Invalid licenses are refused (the current
  /// license stays in place).
  Future<Entitlements> installLicense(String text) async {
    final key = config.licensePublicKey;
    if (key == null) {
      throw AnatechException(
        AnatechErrorCode.invalidState,
        'This build has no license verification key',
      );
    }
    final l = License.decode(text);
    final e = await LicenseVerifier(key).evaluate(l, deviceId: deviceId);
    if (e.status == LicenseStatus.invalidSignature || e.status == LicenseStatus.wrongDevice) {
      throw AnatechException(
        AnatechErrorCode.licenseRequired,
        'License rejected (${e.status.name})',
      );
    }
    _licenseFile.writeAsStringSync(text);
    _entitlements = e;
    return e;
  }

  /// Removes the license (premium features stop; data is untouched).
  void removeLicense() {
    if (_licenseFile.existsSync()) _licenseFile.deleteSync();
    _entitlements = Entitlements.community;
  }

  List<RecentDatabase> recentDatabases() {
    if (!_recentFile.existsSync()) return [];
    try {
      return [
        for (final r in (jsonDecode(_recentFile.readAsStringSync()) as List))
          RecentDatabase.fromJson((r as Map).cast()),
      ];
    } on FormatException {
      return [];
    }
  }

  void _remember(AfdbContainer c) {
    final list = recentDatabases().where((r) => r.path != c.path).toList()
      ..insert(0, RecentDatabase(c.path, c.name, nowIso(), c.manifest.encrypted));
    _recentFile.writeAsStringSync(jsonEncode([for (final r in list.take(30)) r.toJson()]));
  }

  void forgetRecent(String path) {
    final list = recentDatabases().where((r) => r.path != path).toList();
    _recentFile.writeAsStringSync(jsonEncode([for (final r in list) r.toJson()]));
  }

  void _checkContainerLimit() {
    if (_open.length >= Entitlements.communityContainerLimit &&
        !_entitlements.allows(Feature.unlimitedContainers)) {
      throw AnatechException(
        AnatechErrorCode.licenseRequired,
        'The Community edition opens up to ${Entitlements.communityContainerLimit} '
        'databases at the same time. Close one, or upgrade.',
      );
    }
  }

  /// Creates a database (`<directory>/<name>.afdb`).
  Future<AnatechDb> createDatabase(
    String name, {
    String? directory,
    String? encryptionKey,
    String description = '',
  }) async {
    _checkContainerLimit();
    final safe = name.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    if (safe.isEmpty) invalidArg('Name must not be empty');
    final dir = directory ?? databasesDirectory;
    Directory(dir).createSync(recursive: true);
    final c = AfdbContainer.create(
      p.join(dir, safe),
      name: name.trim(),
      deviceId: deviceId,
      encryptionKey: encryptionKey,
      description: description,
    );
    return _wrap(c);
  }

  Future<AnatechDb> openDatabase(
    String path, {
    String? encryptionKey,
    bool readOnly = false,
  }) async {
    final norm = AfdbContainer.normalize(path);
    final existing = _open[norm];
    if (existing != null && !existing.isClosed) return existing;
    _checkContainerLimit();
    final c = AfdbContainer.open(
      norm,
      deviceId: deviceId,
      encryptionKey: encryptionKey,
      readOnly: readOnly,
    );
    return _wrap(c);
  }

  AnatechDb _wrap(AfdbContainer c) {
    final db = AnatechDb._(this, c);
    _open[c.path] = db;
    if (!c.db.readOnly) _remember(c);
    return db;
  }

  List<AnatechDb> get openDatabases => _open.values.where((d) => !d.isClosed).toList();

  Future<ContainerInfo> inspect(String path) async => AfdbContainer.inspect(path);

  /// Verifies a backup pack (runs in a background isolate).
  Future<PackVerification> verifyBackup(String packPath, {String? password}) =>
      Isolate.run(() => BackupEngine.verifyPack(packPath, password: password));

  Future<PackInfo> readBackupInfo(String packPath, {String? password}) =>
      Isolate.run(() => BackupEngine.readPackInfo(packPath, password: password));

  /// Restores a pack to [targetPath] (runs in a background isolate).
  Future<String> restoreBackup(
    String packPath,
    String targetPath, {
    String? password,
    String? encryptionKey,
    bool replaceExisting = false,
  }) {
    final target = AfdbContainer.normalize(targetPath);
    if (_open[target] != null && !_open[target]!.isClosed) {
      throw AnatechException(AnatechErrorCode.locked, 'Close this database first');
    }
    final dev = deviceId;
    return Isolate.run(
      () => BackupEngine.restore(
        packPath,
        target,
        password: password,
        encryptionKey: encryptionKey,
        replaceExisting: replaceExisting,
        deviceId: dev,
      ),
    );
  }

  Future<void> deleteDatabase(String path, {required String confirmName}) async {
    final norm = AfdbContainer.normalize(path);
    await _open[norm]?.close();
    AfdbContainer.delete(norm, confirmName: confirmName);
    forgetRecent(norm);
  }

  Future<String> copyDatabase(String from, String to) async => AfdbContainer.copy(from, to);
  Future<String> moveDatabase(String from, String to) async {
    final dst = AfdbContainer.move(from, to);
    forgetRecent(AfdbContainer.normalize(from));
    return dst;
  }

  Future<void> closeAll() async {
    for (final d in openDatabases) {
      await d.close();
    }
  }

  void _closed(AnatechDb db) => _open.remove(db.path);
}

/// An open ANATECH database (container). All operations are asynchronous;
/// long ones (backup packaging, verification, restore) run in background
/// isolates.
class AnatechDb {
  AnatechDb._(this._anatech, this.container)
    : access = AccessPolicy(container.db),
      sync = SyncEngine(container, deviceName: _anatech.config.deviceName) {
    container.db.onCommit = (t) => _changes.add(t);
  }

  final Anatech _anatech;
  final AfdbContainer container;
  final AccessPolicy access;
  final SyncEngine sync;
  final _changes = StreamController<Set<String>>.broadcast();
  Session? _session;

  String get path => container.path;
  String get name => container.name;
  bool get isClosed => container.isClosed;
  AnatechDatabase get engine => container.db;
  FileManager get files => container.files;
  Session? get session => _session;

  /// Tables modified by each committed transaction (for live UIs).
  Stream<Set<String>> get changes => _changes.stream;

  void _check(String? table, Permission p) {
    if (container.isClosed) {
      throw AnatechException(AnatechErrorCode.invalidState, 'Database is closed');
    }
    final s = _session;
    if (s != null) {
      s.check(table, p);
    } else if (access.enabled) {
      throw AnatechException(AnatechErrorCode.permissionDenied, 'This database requires a login');
    }
  }

  /// Opens a user session when access control is enabled (users exist).
  Future<Session> login(String username, String password) async {
    final s = await access.login(username, password);
    _session = s;
    container.db.actor = s.username;
    return s;
  }

  void logout() {
    _session = null;
    container.db.actor = 'local';
  }

  // ------------------------------------------------------------------ schema

  Future<List<TableDef>> tables() async {
    _check(null, Permission.read);
    return engine.tables;
  }

  Future<TableDef> table(String name) async {
    _check(name, Permission.read);
    return engine.table(name);
  }

  Future<TableDef> createTable(TableDef def) async {
    _check(def.name, Permission.schema);
    return engine.createTable(def);
  }

  Future<TableDef> createManyToMany(String a, String b, {String? name}) async {
    _check(null, Permission.schema);
    return engine.createManyToMany(a, b, name: name);
  }

  Future<TableDef> addColumn(String table, ColumnDef column) async {
    _check(table, Permission.schema);
    return engine.addColumn(table, column);
  }

  Future<TableDef> renameColumn(String table, String from, String to) async {
    _check(table, Permission.schema);
    return engine.renameColumn(table, from, to);
  }

  Future<TableDef> alterColumn(String table, ColumnDef column) async {
    _check(table, Permission.schema);
    return engine.alterColumn(table, column);
  }

  Future<TableDef> dropColumn(String table, String column, {bool confirmDataLoss = false}) async {
    _check(table, Permission.schema);
    return engine.dropColumn(table, column, confirmDataLoss: confirmDataLoss);
  }

  Future<TableDef> renameTable(String from, String to) async {
    _check(from, Permission.schema);
    return engine.renameTable(from, to);
  }

  Future<void> dropTable(String table, {bool confirmDataLoss = false}) async {
    _check(table, Permission.schema);
    engine.dropTable(table, confirmDataLoss: confirmDataLoss);
  }

  Future<TableDef> updateTableOptions(
    String table, {
    String? label,
    ConflictPolicy? conflictPolicy,
  }) async {
    _check(table, Permission.schema);
    return engine.updateTableOptions(table, label: label, conflictPolicy: conflictPolicy);
  }

  Future<TableDef> createIndex(String table, IndexDef index) async {
    _check(table, Permission.schema);
    return engine.createIndex(table, index);
  }

  Future<TableDef> dropIndex(String table, String index) async {
    _check(table, Permission.schema);
    return engine.dropIndex(table, index);
  }

  // ----------------------------------------------------------------- records

  Future<Record> insert(String table, Map<String, Object?> values, {String? id}) async {
    _check(table, Permission.insert);
    return engine.insert(table, values, id: id);
  }

  Future<Record> update(
    String table,
    String id,
    Map<String, Object?> changes, {
    int? expectedVersion,
  }) async {
    _check(table, Permission.update);
    return engine.update(table, id, changes, expectedVersion: expectedVersion);
  }

  Future<void> delete(String table, String id, {int? expectedVersion}) async {
    _check(table, Permission.delete);
    engine.delete(table, id, expectedVersion: expectedVersion);
  }

  Future<Record?> get(String table, String id) async {
    _check(table, Permission.read);
    return engine.get(table, id);
  }

  Future<QueryResult> query(String table, [Query query = const Query()]) async {
    _check(table, Permission.read);
    return engine.query(table, query);
  }

  Future<int> count(String table, [List<Filter> where = const []]) async {
    _check(table, Permission.read);
    return engine.count(table, where);
  }

  /// Runs [action] atomically. Inside, use the synchronous [AnatechDatabase]
  /// API (insert/update/delete/query): all or nothing.
  Future<T> transaction<T>(T Function(AnatechDatabase tx) action) async {
    _check(null, Permission.update);
    return engine.transaction(() => action(engine));
  }

  Future<List<Map<String, Object?>>> selectSql(
    String sql, [
    List<Object?> params = const [],
  ]) async {
    _check(null, Permission.admin);
    return engine.selectSql(sql, params);
  }

  // ------------------------------------------------------------------- files

  Future<ManagedFile> attachFile(
    String table,
    String recordId,
    String filePath, {
    String? name,
    String field = '',
  }) async {
    _check(table, Permission.update);
    final f = await files.importFile(filePath, name: name);
    files.link(f.id, table, recordId, field: field);
    return f;
  }

  Future<ManagedFile> importFile(String filePath, {String? name}) async {
    _check(null, Permission.insert);
    return files.importFile(filePath, name: name);
  }

  Future<List<ManagedFile>> filesOf(String table, String recordId) async {
    _check(table, Permission.read);
    return files.filesOf(table, recordId);
  }

  // ---------------------------------------------------------- import/export

  Future<ImportPreview> previewImport(String filePath, {String? sheet}) async {
    _check(null, Permission.read);
    final src = ImportSource.open(filePath);
    try {
      return ImportEngine.preview(src, sheet: sheet);
    } finally {
      src.close();
    }
  }

  Future<ImportReport> importData(String filePath, ImportPlan plan) async {
    _check(plan.table, plan.createTable ? Permission.schema : Permission.insert);
    final src = ImportSource.open(filePath);
    try {
      return ImportEngine.run(engine, src, plan);
    } finally {
      src.close();
    }
  }

  Future<ExportResult> exportTable(
    String table,
    String path,
    ExportFormat format, {
    List<Filter> where = const [],
  }) async {
    _check(table, Permission.export);
    return ExportEngine.exportTable(engine, table, path, format, where: where);
  }

  Future<ExportResult> exportDatabase(String path, ExportFormat format) async {
    _check(null, Permission.export);
    if (format == ExportFormat.csv) return ExportEngine.exportDatabaseCsv(engine, path);
    return ExportEngine.exportDatabase(engine, path, format);
  }

  // ------------------------------------------------------------------ backup

  /// Backup is always allowed when logged in with the backup permission,
  /// whatever the license state (data ownership guarantee).
  Future<BackupResult> backup(
    String destination, {
    BackupOptions options = const BackupOptions(),
  }) async {
    _check(null, Permission.backup);
    return BackupEngine.createBackupAsync(container, destination, options: options);
  }

  Future<List<BackupRecord>> backupHistory() async => BackupEngine.history(container);
  BackupPolicy get backupPolicy => BackupEngine.policy(container);

  Future<void> setBackupPolicy(BackupPolicy policy) async {
    _check(null, Permission.admin);
    if (policy.enabled) _anatech.entitlements.require(Feature.autoBackup);
    BackupEngine.setPolicy(container, policy);
  }

  /// Runs the automatic backup if due (call at startup / periodically).
  Future<BackupResult?> runScheduledBackup() async {
    if (!_anatech.entitlements.allows(Feature.autoBackup)) return null;
    return BackupEngine.runIfDue(container);
  }

  // -------------------------------------------------------------------- sync

  Future<String> exportSyncBundle(String path, {String? peerId, String? password}) async {
    _check(null, Permission.export);
    final peers = sync.peers().map((x) => x.deviceId).toSet();
    if (peerId != null && !peers.contains(peerId) && peers.isNotEmpty) {
      _anatech.entitlements.require(Feature.multiDeviceSync);
    }
    return sync.exportBundle(path, peerId: peerId, password: password);
  }

  Future<SyncReport> importSyncBundle(String path, {String? password}) async {
    _check(null, Permission.update);
    return sync.importBundle(path, password: password);
  }

  Future<LanSyncServer> startLanSync({int port = 47700}) async {
    _check(null, Permission.admin);
    _anatech.entitlements.require(Feature.lanSync);
    return LanSyncServer.start(sync, port: port);
  }

  Future<SyncReport> syncWithLan(String host, int port, String pairingCode) async {
    _check(null, Permission.update);
    _anatech.entitlements.require(Feature.lanSync);
    return LanSyncClient.sync(sync, host, port, pairingCode);
  }

  // ---------------------------------------------------------------- security

  Future<IntegrityReport> checkIntegrity() async {
    _check(null, Permission.read);
    return engine.checkIntegrity();
  }

  Future<FileCheckReport> verifyFiles() async {
    _check(null, Permission.read);
    return files.verify();
  }

  /// Changes / adds / removes encryption, then reopens the database.
  /// Returns the reopened database handle (this one is closed).
  Future<AnatechDb> changeEncryptionKey(String? currentKey, String? newKey) async {
    _check(null, Permission.admin);
    final path = container.path;
    container.changeEncryptionKey(currentKey, newKey);
    await close();
    return _anatech.openDatabase(path, encryptionKey: newKey);
  }

  Future<List<AuditEntry>> auditLog({int limit = 200, int offset = 0}) async {
    _check(null, Permission.admin);
    return engine.auditLog(limit: limit, offset: offset);
  }

  Future<DatabaseStats> stats() async {
    _check(null, Permission.read);
    return engine.stats();
  }

  ContainerInfo info() => container.info();

  Future<void> rename(String newName) async {
    _check(null, Permission.admin);
    container.rename(newName);
  }

  Future<void> close() async {
    if (container.isClosed) {
      _anatech._closed(this);
      return;
    }
    container.close();
    await _changes.close();
    _anatech._closed(this);
  }
}
