import 'dart:io';

import 'package:path/path.dart' as p;

import '../engine/database.dart';
import '../engine/types.dart';
import '../errors.dart';
import '../media/file_manager.dart';
import '../util/fs.dart';
import '../util/ids.dart';
import 'manifest.dart';

/// Properties of a container, cheap to compute (no full scan of media).
class ContainerInfo {
  ContainerInfo({
    required this.path,
    required this.manifest,
    required this.databaseBytes,
    required this.mediaBytes,
    required this.totalBytes,
  });
  final String path;
  final Manifest manifest;
  final int databaseBytes;
  final int mediaBytes;
  final int totalBytes;
}

/// An open `.afdb` container: a directory holding the SQLite database,
/// the manifest and managed media.
///
/// ```
/// CLIENTS.afdb/
///   manifest.json        format, ids, encryption flag (no secret)
///   database.db          SQLite, source of truth for structured data
///   media/<category>/<ab>/<sha256>.<ext>   content-addressed files
///   backups/  exports/  sync/  logs/  tmp/
///   .lock                exclusive lock while open
/// ```
class AfdbContainer {
  AfdbContainer._(this.path, this.manifest, this.db, this._lock) {
    files = FileManager(this);
  }

  static const extension = '.afdb';
  static const dbFile = 'database.db';
  static const subdirs = ['media', 'backups', 'exports', 'sync', 'logs', 'tmp'];

  /// Paths currently open in this process (file locks are per process on
  /// POSIX, so we also guard in memory).
  static final Set<String> _openPaths = {};

  final String path;
  final Manifest manifest;
  final AnatechDatabase db;
  final RandomAccessFile? _lock;
  late final FileManager files;
  bool _closed = false;

  bool get isClosed => _closed;
  String get id => manifest.containerId;
  String get name => manifest.name;
  String get databasePath => p.join(path, dbFile);
  String dir(String sub) => p.join(path, sub);

  static String normalize(String path) {
    var n = p.normalize(p.absolute(path));
    if (!n.toLowerCase().endsWith(extension)) n = '$n$extension';
    return n;
  }

  /// Creates a new container at [path] (".afdb" is appended if missing).
  static AfdbContainer create(
    String path, {
    required String name,
    required String deviceId,
    String? encryptionKey,
    String description = '',
  }) {
    final dirPath = normalize(path);
    final d = Directory(dirPath);
    if (d.existsSync()) {
      throw AnatechException(AnatechErrorCode.alreadyExists, 'Container already exists: $dirPath');
    }
    // Build in a sibling temp directory, then rename: no half-created
    // container is ever visible under the final name.
    final tmp = Directory('$dirPath.creating-${newRandomId().substring(0, 8)}');
    try {
      tmp.createSync(recursive: true);
      for (final s in subdirs) {
        Directory(p.join(tmp.path, s)).createSync();
      }
      final now = nowIso();
      final m = Manifest(
        containerId: newRandomId(),
        name: name,
        description: description,
        createdAt: now,
        updatedAt: now,
        encrypted: encryptionKey != null && encryptionKey.isNotEmpty,
      );
      final db = AnatechDatabase.open(
        p.join(tmp.path, dbFile),
        deviceId: deviceId,
        options: OpenOptions(encryptionKey: encryptionKey),
        create: true,
      );
      db.transaction(() {
        db.setMeta('container.id', m.containerId);
        db.audit('container.create', name, {'encrypted': m.encrypted});
      });
      db.close();
      m.write(tmp.path);
      tmp.renameSync(dirPath);
    } on FileSystemException catch (e) {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      throw ioError('Cannot create container', e);
    } catch (_) {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      rethrow;
    }
    return open(dirPath, deviceId: deviceId, encryptionKey: encryptionKey);
  }

  /// Opens an existing container and takes an exclusive lock on it.
  static AfdbContainer open(
    String path, {
    required String deviceId,
    String? encryptionKey,
    bool readOnly = false,
    int cacheCapacity = 2000,
  }) {
    final dirPath = normalize(path);
    if (!Directory(dirPath).existsSync()) {
      throw AnatechException(AnatechErrorCode.notFound, 'Container not found: $dirPath');
    }
    final manifest = Manifest.read(dirPath);
    if (manifest.encrypted && (encryptionKey == null || encryptionKey.isEmpty)) {
      throw AnatechException(
        AnatechErrorCode.wrongKey,
        'Container "${manifest.name}" is encrypted: a key is required',
      );
    }
    final key = _canonical(dirPath);
    if (_openPaths.contains(key)) {
      throw AnatechException(
        AnatechErrorCode.locked,
        'Container is already open in this application',
      );
    }
    RandomAccessFile? lock;
    if (!readOnly) {
      lock = _acquireLock(dirPath);
    }
    for (final s in subdirs) {
      final d = Directory(p.join(dirPath, s));
      if (!readOnly && !d.existsSync()) d.createSync();
    }
    try {
      final db = AnatechDatabase.open(
        p.join(dirPath, dbFile),
        deviceId: deviceId,
        options: OpenOptions(
          encryptionKey: encryptionKey,
          readOnly: readOnly,
          cacheCapacity: cacheCapacity,
        ),
      );
      final storedId = db.getMeta('container.id');
      if (storedId != null && storedId != manifest.containerId) {
        db.close();
        throw AnatechException(
          AnatechErrorCode.corrupted,
          'manifest.json does not belong to this database '
          '(container id mismatch)',
        );
      }
      _openPaths.add(key);
      final c = AfdbContainer._(dirPath, manifest, db, lock);
      if (!readOnly) c.cleanupTemp();
      return c;
    } catch (_) {
      _releaseLock(lock);
      rethrow;
    }
  }

  static String _canonical(String dirPath) {
    try {
      return Directory(dirPath).resolveSymbolicLinksSync();
    } on FileSystemException {
      return dirPath;
    }
  }

  static RandomAccessFile _acquireLock(String dirPath) {
    final f = File(p.join(dirPath, '.lock'));
    final raf = f.openSync(mode: FileMode.append);
    try {
      raf.lockSync(FileLock.exclusive);
    } on FileSystemException {
      raf.closeSync();
      throw AnatechException(
        AnatechErrorCode.locked,
        'Container is open in another application or process',
      );
    }
    return raf;
  }

  static void _releaseLock(RandomAccessFile? raf) {
    if (raf == null) return;
    try {
      raf.unlockSync();
    } on FileSystemException {
      // ignore
    }
    raf.closeSync();
  }

  /// Closes the database (checkpointing the WAL so database.db is
  /// self-contained) and releases the lock.
  void close() {
    if (_closed) return;
    db.close();
    _releaseLock(_lock);
    _openPaths.remove(_canonical(path));
    _closed = true;
  }

  void rename(String newName) {
    if (newName.trim().isEmpty) invalidArg('Name must not be empty');
    manifest.name = newName.trim();
    manifest.write(path);
    db.transaction(() => db.audit('container.rename', newName, const {}));
  }

  void setDescription(String description) {
    manifest.description = description;
    manifest.write(path);
  }

  ContainerInfo info() => inspect(path);

  /// Reads properties of a (possibly closed) container.
  static ContainerInfo inspect(String path) {
    final dirPath = normalize(path);
    final m = Manifest.read(dirPath);
    var dbBytes = 0;
    for (final f in [dbFile, '$dbFile-wal']) {
      final file = File(p.join(dirPath, f));
      if (file.existsSync()) dbBytes += file.lengthSync();
    }
    final media = directorySize(Directory(p.join(dirPath, 'media')));
    return ContainerInfo(
      path: dirPath,
      manifest: m,
      databaseBytes: dbBytes,
      mediaBytes: media,
      totalBytes: directorySize(Directory(dirPath)),
    );
  }

  /// Removes leftovers of interrupted operations in tmp/.
  void cleanupTemp({Duration olderThan = Duration.zero}) {
    final t = Directory(dir('tmp'));
    if (!t.existsSync()) return;
    final limit = DateTime.now().subtract(olderThan);
    for (final e in t.listSync()) {
      try {
        if (e.statSync().modified.isBefore(limit) || olderThan == Duration.zero) {
          e.deleteSync(recursive: true);
        }
      } on FileSystemException {
        // In use or already gone: retried next time.
      }
    }
  }

  /// Changes, adds ([newKey] non-empty on a plain container) or removes
  /// ([newKey] null/empty) encryption.
  ///
  /// Procedure: snapshot with VACUUM INTO, re-key the snapshot, verify it
  /// opens and passes integrity_check, then swap files. The original file is
  /// kept as database.db.pre-rekey until the swap is verified.
  ///
  /// The container is closed afterwards: reopen it with the new key.
  void changeEncryptionKey(String? currentKey, String? newKey) {
    final target = (newKey == null || newKey.isEmpty) ? null : newKey;
    if (target != null) SqliteFiles.requireCipher();
    final tmpDir = Directory(dir('tmp'))..createSync(recursive: true);
    final snap = p.join(tmpDir.path, 'rekey-${newRandomId()}.db');
    db.checkpoint();
    db.raw.execute('VACUUM INTO ?', [snap]);
    final s = SqliteFiles.open(snap, key: currentKey);
    try {
      s.execute("PRAGMA rekey = ${SqliteFiles.keyLiteral(target ?? '')}");
    } finally {
      s.close();
    }
    final check = SqliteFiles.open(snap, key: target);
    try {
      final ic = check.select('PRAGMA integrity_check').first.values.first;
      if (ic != 'ok') {
        throw AnatechException(AnatechErrorCode.corrupted, 'Re-keyed copy failed integrity check');
      }
    } finally {
      check.close();
    }
    db.transaction(() => db.audit('security.rekey', name, {'encrypted': target != null}));
    db.close();
    final live = File(databasePath);
    final old = '$databasePath.pre-rekey';
    live.renameSync(old);
    for (final suffix in ['-wal', '-shm']) {
      final f = File('$databasePath$suffix');
      if (f.existsSync()) f.deleteSync();
    }
    File(snap).renameSync(databasePath);
    manifest.encrypted = target != null;
    manifest.write(path);
    File(old).deleteSync();
    _releaseLock(_lock);
    _openPaths.remove(_canonical(path));
    _closed = true;
  }

  /// Copies a closed container to [destination] (new container id is NOT
  /// assigned: the copy is the same database, e.g. for another device).
  static String copy(String source, String destination) {
    final src = normalize(source);
    final dst = normalize(destination);
    if (Directory(dst).existsSync()) {
      throw AnatechException(AnatechErrorCode.alreadyExists, 'Destination exists: $dst');
    }
    _requireClosed(src);
    final tmp = Directory('$dst.copying');
    try {
      copyDirectory(Directory(src), tmp, skipTop: {'.lock', 'tmp'});
      Directory(p.join(tmp.path, 'tmp')).createSync();
      tmp.renameSync(dst);
    } on FileSystemException catch (e) {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      throw ioError('Copy failed', e);
    }
    return dst;
  }

  /// Moves a closed container. Uses rename when possible, else copy+verify
  /// then delete the source.
  static String move(String source, String destination) {
    final src = normalize(source);
    final dst = normalize(destination);
    if (Directory(dst).existsSync()) {
      throw AnatechException(AnatechErrorCode.alreadyExists, 'Destination exists: $dst');
    }
    _requireClosed(src);
    try {
      Directory(src).renameSync(dst);
      return dst;
    } on FileSystemException {
      copy(src, dst);
      final a = directorySize(Directory(dst));
      if (a <= 0) {
        throw AnatechException(AnatechErrorCode.io, 'Move verification failed');
      }
      Directory(src).deleteSync(recursive: true);
      return dst;
    }
  }

  /// Deletes a closed container. Requires explicit confirmation by name.
  static void delete(String path, {required String confirmName}) {
    final dirPath = normalize(path);
    final m = Manifest.read(dirPath);
    if (confirmName != m.name) {
      throw AnatechException(
        AnatechErrorCode.confirmationRequired,
        'Type the exact container name to confirm deletion',
      );
    }
    _requireClosed(dirPath);
    Directory(dirPath).deleteSync(recursive: true);
  }

  static void _requireClosed(String dirPath) {
    if (_openPaths.contains(_canonical(dirPath))) {
      throw AnatechException(AnatechErrorCode.locked, 'Close the container first');
    }
    final lockFile = File(p.join(dirPath, '.lock'));
    if (lockFile.existsSync()) {
      final raf = lockFile.openSync(mode: FileMode.append);
      try {
        raf.lockSync(FileLock.exclusive);
        raf.unlockSync();
      } on FileSystemException {
        throw AnatechException(AnatechErrorCode.locked, 'Container is open in another application');
      } finally {
        raf.closeSync();
      }
    }
  }
}
