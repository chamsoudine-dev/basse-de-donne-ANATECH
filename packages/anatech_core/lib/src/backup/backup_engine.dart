import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;

import '../container/container.dart';
import '../container/manifest.dart';
import '../engine/database.dart';
import '../engine/meta_schema.dart';
import '../engine/types.dart';
import '../errors.dart';
import '../util/fs.dart';
import '../util/ids.dart';
import 'pack_io.dart';

const packFormat = 'anatech.afdbpack';
const packVersion = 1;
const packExtension = '.afdbpack';

class BackupOptions {
  const BackupOptions({this.includeMedia = true, this.password, this.note, this.verify = true});

  final bool includeMedia;

  /// Protects the whole pack (database + media). Independent of the
  /// container's own encryption key.
  final String? password;
  final String? note;

  /// Re-read and check every entry after writing (recommended).
  final bool verify;
}

class PackEntry {
  PackEntry(this.path, this.size, this.sha256);
  final String path;
  final int size;
  final String sha256;
  Map<String, Object?> toJson() => {'path': path, 'size': size, 'sha256': sha256};
  factory PackEntry.fromJson(Map<String, Object?> j) =>
      PackEntry(j['path'] as String, j['size'] as int, j['sha256'] as String);
}

/// `pack.json`: describes a pack and every entry with its SHA-256.
class PackInfo {
  PackInfo({
    required this.createdAt,
    required this.containerId,
    required this.containerName,
    required this.containerEncrypted,
    required this.includeMedia,
    required this.entries,
    required this.engineVersion,
    required this.engineSchemaVersion,
    this.note,
    this.tables = 0,
    this.rows = 0,
    this.version = packVersion,
  });

  final String createdAt;
  final String containerId;
  final String containerName;
  final bool containerEncrypted;
  final bool includeMedia;
  final List<PackEntry> entries;
  final String engineVersion;
  final int engineSchemaVersion;
  final String? note;
  final int tables;
  final int rows;
  final int version;

  int get totalBytes => entries.fold(0, (a, e) => a + e.size);

  Map<String, Object?> toJson() => {
    'format': packFormat,
    'packVersion': version,
    'createdAt': createdAt,
    'engine': {'version': engineVersion, 'schemaVersion': engineSchemaVersion},
    'container': {'id': containerId, 'name': containerName, 'encrypted': containerEncrypted},
    'includeMedia': includeMedia,
    'stats': {'tables': tables, 'rows': rows},
    if (note != null) 'note': note,
    'entries': [for (final e in entries) e.toJson()],
  };

  factory PackInfo.fromJson(Map<String, Object?> j) {
    if (j['format'] != packFormat) {
      throw AnatechException(AnatechErrorCode.formatError, 'Not an ANATECH pack (pack.json)');
    }
    final v = j['packVersion'] as int;
    if (v > packVersion) {
      throw AnatechException(
        AnatechErrorCode.unsupportedVersion,
        'Pack format v$v is newer than supported v$packVersion',
      );
    }
    final c = (j['container'] as Map).cast<String, Object?>();
    final e = (j['engine'] as Map).cast<String, Object?>();
    final s = (j['stats'] as Map?)?.cast<String, Object?>() ?? const {};
    return PackInfo(
      createdAt: j['createdAt'] as String,
      containerId: c['id'] as String,
      containerName: c['name'] as String,
      containerEncrypted: c['encrypted'] as bool,
      includeMedia: j['includeMedia'] as bool,
      engineVersion: e['version'] as String,
      engineSchemaVersion: e['schemaVersion'] as int,
      note: j['note'] as String?,
      tables: s['tables'] as int? ?? 0,
      rows: s['rows'] as int? ?? 0,
      version: v,
      entries: [for (final x in (j['entries'] as List)) PackEntry.fromJson((x as Map).cast())],
    );
  }
}

/// Everything needed to build a pack without an open database.
class PackJob {
  PackJob({
    required this.target,
    required this.tmpDir,
    required this.snapshot,
    required this.containerPath,
    required this.containerId,
    required this.containerName,
    required this.containerEncrypted,
    required this.includeMedia,
    required this.password,
    required this.note,
    required this.verify,
    required this.tables,
    required this.rows,
  });
  final String target, tmpDir, snapshot, containerPath, containerId, containerName;
  final bool containerEncrypted, includeMedia, verify;
  final String? password, note;
  final int tables, rows;
}

class BackupResult {
  BackupResult(
    this.id,
    this.path,
    this.info,
    this.bytes,
    this.sha256,
    this.verified,
    this.encrypted,
  );
  final String id;
  final String path;
  final PackInfo info;
  final int bytes;
  final String sha256;
  final bool verified;
  final bool encrypted;
}

class PackVerification {
  PackVerification(this.info, this.problems, this.encrypted);
  final PackInfo? info;
  final List<String> problems;
  final bool encrypted;
  bool get ok => problems.isEmpty && info != null;
}

class BackupRecord {
  BackupRecord(
    this.id,
    this.createdAt,
    this.path,
    this.size,
    this.sha256,
    this.includeMedia,
    this.encrypted,
    this.verified,
    this.note,
  );
  final String id;
  final String createdAt;
  final String path;
  final int size;
  final String sha256;
  final bool includeMedia;
  final bool encrypted;
  final bool verified;
  final String? note;
  bool get exists => File(path).existsSync();
}

class BackupPolicy {
  const BackupPolicy({
    this.enabled = false,
    this.intervalHours = 24,
    this.keep = 7,
    this.directory,
    this.includeMedia = true,
  });
  final bool enabled;
  final int intervalHours;
  final int keep;

  /// Destination folder; defaults to the container's backups/ folder.
  /// An external drive or another disk is strongly recommended.
  final String? directory;
  final bool includeMedia;

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'intervalHours': intervalHours,
    'keep': keep,
    'directory': directory,
    'includeMedia': includeMedia,
  };
  factory BackupPolicy.fromJson(Map<String, Object?> j) => BackupPolicy(
    enabled: j['enabled'] as bool? ?? false,
    intervalHours: j['intervalHours'] as int? ?? 24,
    keep: j['keep'] as int? ?? 7,
    directory: j['directory'] as String?,
    includeMedia: j['includeMedia'] as bool? ?? true,
  );
}

/// Backup, verification and restore of containers as `.afdbpack` files.
class BackupEngine {
  /// Creates a consistent backup of [c] at [destination] (a file path ending
  /// with .afdbpack, or a directory where a timestamped name is generated).
  ///
  /// The database is snapshotted with `VACUUM INTO` (transactionally
  /// consistent, WAL-aware, keeps the container's own encryption): an active
  /// SQLite file is never copied blindly.
  static BackupResult createBackup(
    AfdbContainer c,
    String destination, {
    BackupOptions options = const BackupOptions(),
  }) {
    final job = _prepare(c, destination, options);
    try {
      return _record(c, job, buildPack(job), options);
    } finally {
      _cleanup(job);
    }
  }

  /// Same as [createBackup], but compression/encryption/verification run in a
  /// background isolate so a user interface stays responsive. Only the
  /// consistent snapshot (`VACUUM INTO`) runs on the calling isolate.
  static Future<BackupResult> createBackupAsync(
    AfdbContainer c,
    String destination, {
    BackupOptions options = const BackupOptions(),
  }) async {
    final job = _prepare(c, destination, options);
    try {
      final out = await Isolate.run(() => buildPack(job));
      return _record(c, job, out, options);
    } finally {
      _cleanup(job);
    }
  }

  static PackJob _prepare(AfdbContainer c, String destination, BackupOptions options) {
    final target = _resolveTarget(c, destination);
    final tmpDir = Directory(p.join(c.dir('tmp'), 'backup-${newRandomId()}'))
      ..createSync(recursive: true);
    try {
      _ensureSpace(c, options.includeMedia, p.dirname(target));
      final snap = p.join(tmpDir.path, 'database.db');
      c.db.raw.execute('VACUUM INTO ?', [snap]);
      final stats = c.db.stats();
      return PackJob(
        target: target,
        tmpDir: tmpDir.path,
        snapshot: snap,
        containerPath: c.path,
        containerId: c.id,
        containerName: c.name,
        containerEncrypted: c.manifest.encrypted,
        includeMedia: options.includeMedia,
        password: options.password,
        note: options.note,
        verify: options.verify,
        tables: stats.tables.length,
        rows: stats.totalRows,
      );
    } on FileSystemException catch (e) {
      tmpDir.deleteSync(recursive: true);
      throw ioError('Backup failed', e);
    } catch (_) {
      tmpDir.deleteSync(recursive: true);
      rethrow;
    }
  }

  static void _cleanup(PackJob job) {
    final partial = File('${job.target}.partial');
    if (partial.existsSync()) partial.deleteSync();
    final t = Directory(job.tmpDir);
    if (t.existsSync()) t.deleteSync(recursive: true);
  }

  /// Builds, flushes, verifies and moves the pack into place. Pure function
  /// of [job] (no open database): safe to run in another isolate.
  static ({String path, int size, String sha256, bool verified, String infoJson}) buildPack(
    PackJob job,
  ) {
    final partial = '${job.target}.partial';
    try {
      final writer = (job.password?.isNotEmpty ?? false)
          ? VaultPackWriter(partial, job.password!)
          : ZipPackWriter(partial);
      final entries = <PackEntry>[];
      void add(String entry, File f, {bool compress = true}) {
        final h = writer.addFile(entry, f, compress: compress);
        entries.add(PackEntry(entry, f.lengthSync(), h));
      }

      late PackInfo info;
      try {
        add('database.db', File(job.snapshot));
        add('manifest.json', File(p.join(job.containerPath, Manifest.fileName)));
        if (job.includeMedia) {
          final media = Directory(p.join(job.containerPath, 'media'));
          if (media.existsSync()) {
            final files =
                media.listSync(recursive: true, followLinks: false).whereType<File>().toList()
                  ..sort((a, b) => a.path.compareTo(b.path));
            for (final f in files) {
              final rel = p.relative(f.path, from: job.containerPath).replaceAll(r'\', '/');
              add(rel, f, compress: false);
            }
          }
        }
        info = PackInfo(
          createdAt: nowIso(),
          containerId: job.containerId,
          containerName: job.containerName,
          containerEncrypted: job.containerEncrypted,
          includeMedia: job.includeMedia,
          entries: entries,
          engineVersion: anatechEngineVersion,
          engineSchemaVersion: MetaSchema.currentVersion,
          note: job.note,
          tables: job.tables,
          rows: job.rows,
        );
        writer.addBytes(
          'pack.json',
          utf8.encode(const JsonEncoder.withIndent(' ').convert(info.toJson())),
        );
      } finally {
        writer.close();
      }
      // Flush to stable storage before the final rename.
      final raf = File(partial).openSync(mode: FileMode.append);
      raf.flushSync();
      raf.closeSync();
      var verified = false;
      if (job.verify) {
        final v = verifyPack(partial, password: job.password);
        if (!v.ok) {
          throw AnatechException(
            AnatechErrorCode.corrupted,
            'Backup verification failed: ${v.problems.join('; ')}',
          );
        }
        verified = true;
      }
      File(partial).renameSync(job.target);
      return (
        path: job.target,
        size: File(job.target).lengthSync(),
        sha256: sha256FileSync(job.target),
        verified: verified,
        infoJson: jsonEncode(info.toJson()),
      );
    } on FileSystemException catch (e) {
      throw ioError('Backup failed', e);
    }
  }

  static BackupResult _record(
    AfdbContainer c,
    PackJob job,
    ({String path, int size, String sha256, bool verified, String infoJson}) out,
    BackupOptions options,
  ) {
    final info = PackInfo.fromJson((jsonDecode(out.infoJson) as Map).cast());
    final id = newId();
    c.db.transaction(() {
      c.db.raw.execute(
        'INSERT INTO _anatech_backups(id, created_at, path, size, sha256, include_media, encrypted, verified, note) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          id,
          info.createdAt,
          out.path,
          out.size,
          out.sha256,
          options.includeMedia ? 1 : 0,
          (options.password?.isNotEmpty ?? false) ? 1 : 0,
          out.verified ? 1 : 0,
          options.note,
        ],
      );
      c.db.audit('backup.create', out.path, {
        'size': out.size,
        'media': options.includeMedia,
        'verified': out.verified,
      });
    });
    return BackupResult(
      id,
      out.path,
      info,
      out.size,
      out.sha256,
      out.verified,
      options.password?.isNotEmpty ?? false,
    );
  }

  static String _resolveTarget(AfdbContainer c, String destination) {
    if (Directory(destination).existsSync() || !destination.toLowerCase().endsWith(packExtension)) {
      Directory(destination).createSync(recursive: true);
      final stamp = nowIso().replaceAll(RegExp(r'[:\-]'), '').replaceAll('.', '');
      final safe = c.name.replaceAll(RegExp(r'[^A-Za-z0-9_\- ]'), '_');
      return p.join(destination, '${safe}_$stamp$packExtension');
    }
    Directory(p.dirname(destination)).createSync(recursive: true);
    if (File(destination).existsSync()) {
      throw AnatechException(AnatechErrorCode.alreadyExists, 'File exists: $destination');
    }
    return destination;
  }

  static void _ensureSpace(AfdbContainer c, bool media, String destDir) {
    final info = c.info();
    final need = info.databaseBytes * 2 + (media ? info.mediaBytes : 0);
    for (final dir in {c.path, destDir}) {
      final free = freeDiskSpace(dir);
      if (free != null && free < need + 32 * 1024 * 1024) {
        throw AnatechException(
          AnatechErrorCode.io,
          'Insufficient disk space for the backup',
          details: {'needed': need, 'free': free, 'diskFull': true},
        );
      }
    }
  }

  static PackInfo readPackInfo(String packPath, {String? password}) {
    final r = openPackReader(packPath, password: password);
    try {
      return PackInfo.fromJson((jsonDecode(utf8.decode(r.readBytes('pack.json'))) as Map).cast());
    } on FormatException catch (e) {
      throw AnatechException(AnatechErrorCode.corrupted, 'pack.json is damaged', cause: e);
    } finally {
      r.close();
    }
  }

  /// Checks that every entry exists and matches its recorded SHA-256.
  static PackVerification verifyPack(String packPath, {String? password}) {
    final problems = <String>[];
    PackInfo? info;
    final encrypted = File(packPath).existsSync() && detectPackKind(packPath) == PackKind.vault;
    PackReader? r;
    final tmp = Directory.systemTemp.createTempSync('anatech_verify_');
    try {
      r = openPackReader(packPath, password: password);
      info = PackInfo.fromJson((jsonDecode(utf8.decode(r.readBytes('pack.json'))) as Map).cast());
      final present = r.entries.toSet();
      for (final e in info.entries) {
        if (!present.contains(e.path)) {
          problems.add('missing entry ${e.path}');
          continue;
        }
        final out = p.join(tmp.path, 'x');
        try {
          final h = r.extractTo(e.path, out);
          if (h != e.sha256) problems.add('checksum mismatch: ${e.path}');
          if (File(out).lengthSync() != e.size) problems.add('size mismatch: ${e.path}');
        } on AnatechException catch (x) {
          problems.add(x.message);
        } finally {
          if (File(out).existsSync()) File(out).deleteSync();
        }
      }
      if (!info.entries.any((e) => e.path == 'database.db')) {
        problems.add('no database in pack');
      }
    } on AnatechException catch (e) {
      if (e.code == AnatechErrorCode.wrongKey) rethrow;
      problems.add(e.message);
    } on FormatException {
      problems.add('pack.json is damaged');
    } finally {
      r?.close();
      tmp.deleteSync(recursive: true);
    }
    return PackVerification(info, problems, encrypted);
  }

  /// Restores a pack as a container at [targetPath].
  ///
  /// Steps: verify every checksum while extracting into a staging folder,
  /// check format versions, open the database (with [encryptionKey] if the
  /// container is encrypted) and run integrity_check, then move into place.
  /// An existing container at the target is never deleted: with
  /// [replaceExisting] it is renamed to `<name>.before-restore-<time>`.
  static String restore(
    String packPath,
    String targetPath, {
    String? password,
    String? encryptionKey,
    bool replaceExisting = false,
    String deviceId = 'restore',
  }) {
    final target = AfdbContainer.normalize(targetPath);
    final exists = Directory(target).existsSync();
    if (exists && !replaceExisting) {
      throw AnatechException(
        AnatechErrorCode.alreadyExists,
        'A container already exists at $target',
      );
    }
    final staging = Directory('$target.restoring-${newRandomId().substring(0, 8)}');
    final r = openPackReader(packPath, password: password);
    try {
      final info = PackInfo.fromJson(
        (jsonDecode(utf8.decode(r.readBytes('pack.json'))) as Map).cast(),
      );
      if (info.engineSchemaVersion > MetaSchema.currentVersion) {
        throw AnatechException(
          AnatechErrorCode.unsupportedVersion,
          'Backup made by a newer ANATECH (schema v${info.engineSchemaVersion})',
        );
      }
      if (info.containerEncrypted && (encryptionKey == null || encryptionKey.isEmpty)) {
        throw AnatechException(
          AnatechErrorCode.wrongKey,
          'The backed-up container is encrypted: its key is required',
        );
      }
      final free = freeDiskSpace(p.dirname(target));
      if (free != null && free < info.totalBytes + 32 * 1024 * 1024) {
        throw AnatechException(
          AnatechErrorCode.io,
          'Insufficient disk space to restore',
          details: {'needed': info.totalBytes, 'free': free, 'diskFull': true},
        );
      }
      staging.createSync(recursive: true);
      for (final e in info.entries) {
        final out = p.joinAll([staging.path, ...e.path.split('/')]);
        if (!p.isWithin(staging.path, out)) {
          throw AnatechException(AnatechErrorCode.corrupted, 'Unsafe path in pack: ${e.path}');
        }
        final h = r.extractTo(e.path, out);
        if (h != e.sha256) {
          throw AnatechException(
            AnatechErrorCode.corrupted,
            'Checksum mismatch for ${e.path}: backup is damaged',
          );
        }
      }
      for (final s in AfdbContainer.subdirs) {
        Directory(p.join(staging.path, s)).createSync(recursive: true);
      }
      final m = Manifest.read(staging.path);
      if (m.containerId != info.containerId) {
        throw AnatechException(
          AnatechErrorCode.corrupted,
          'Pack manifest does not match pack.json',
        );
      }
      final db = AnatechDatabase.open(
        p.join(staging.path, AfdbContainer.dbFile),
        deviceId: deviceId,
        options: OpenOptions(encryptionKey: encryptionKey),
      );
      try {
        final ic = db.checkIntegrity();
        if (!ic.ok) {
          throw AnatechException(
            AnatechErrorCode.corrupted,
            'Restored database failed integrity check: $ic',
          );
        }
        db.transaction(
          () => db.audit('backup.restore', packPath, {
            'createdAt': info.createdAt,
            'media': info.includeMedia,
          }),
        );
      } finally {
        db.close();
      }
      r.close();
      if (exists) {
        final stamp = nowIso().replaceAll(RegExp(r'[:\-.]'), '');
        Directory(target).renameSync('$target.before-restore-$stamp');
      }
      staging.renameSync(target);
      return target;
    } catch (e) {
      try {
        r.close();
      } on Object {
        // already closed
      }
      if (staging.existsSync()) staging.deleteSync(recursive: true);
      if (e is FileSystemException) throw ioError('Restore failed', e);
      rethrow;
    }
  }

  // --------------------------------------------------------------------------
  // History, policy and scheduled backups
  // --------------------------------------------------------------------------

  static List<BackupRecord> history(AfdbContainer c) => [
    for (final r in c.db.raw.select('SELECT * FROM _anatech_backups ORDER BY created_at DESC'))
      BackupRecord(
        r['id'] as String,
        r['created_at'] as String,
        r['path'] as String,
        r['size'] as int,
        r['sha256'] as String,
        r['include_media'] == 1,
        r['encrypted'] == 1,
        r['verified'] == 1,
        r['note'] as String?,
      ),
  ];

  static BackupPolicy policy(AfdbContainer c) {
    final s = c.db.getMeta('backup.policy');
    return s == null ? const BackupPolicy() : BackupPolicy.fromJson((jsonDecode(s) as Map).cast());
  }

  static void setPolicy(AfdbContainer c, BackupPolicy policy) {
    if (policy.intervalHours < 1 || policy.keep < 1) {
      invalidArg('Interval and retention must be at least 1');
    }
    c.db.transaction(() {
      c.db.setMeta('backup.policy', jsonEncode(policy.toJson()));
      c.db.audit('backup.policy', c.name, policy.toJson());
    });
  }

  /// Runs an automatic backup when the policy says one is due. Call at
  /// startup and periodically. Automatic packs are not password-protected
  /// unless [password] is given (e.g. from secure storage).
  static BackupResult? runIfDue(AfdbContainer c, {DateTime? now, String? password}) {
    final pol = policy(c);
    if (!pol.enabled) return null;
    final last = history(c).where((b) => b.note == 'auto').firstOrNull;
    final t = (now ?? DateTime.now()).toUtc();
    if (last != null) {
      final lastAt = DateTime.parse(last.createdAt);
      if (t.difference(lastAt) < Duration(hours: pol.intervalHours)) return null;
    }
    final res = createBackup(
      c,
      pol.directory ?? c.dir('backups'),
      options: BackupOptions(includeMedia: pol.includeMedia, note: 'auto', password: password),
    );
    prune(c, keep: pol.keep, onlyAuto: true);
    return res;
  }

  /// Deletes the oldest backups beyond [keep] (automatic ones by default).
  static int prune(AfdbContainer c, {required int keep, bool onlyAuto = true}) {
    final list = history(c).where((b) => !onlyAuto || b.note == 'auto').toList();
    var removed = 0;
    for (final b in list.skip(keep)) {
      final f = File(b.path);
      if (f.existsSync()) f.deleteSync();
      c.db.raw.execute('DELETE FROM _anatech_backups WHERE id = ?', [b.id]);
      removed++;
    }
    return removed;
  }
}
