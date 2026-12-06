import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../container/container.dart';
import '../engine/query.dart';
import '../engine/types.dart';
import '../errors.dart';
import '../util/fs.dart';
import '../util/ids.dart';
import 'mime.dart';

class ManagedFile {
  ManagedFile({
    required this.id,
    required this.name,
    required this.mime,
    required this.category,
    required this.size,
    required this.sha256,
    required this.relPath,
    required this.createdAt,
    required this.updatedAt,
    required this.metadata,
  });

  final String id;
  final String name;
  final String mime;
  final String category;
  final int size;
  final String sha256;

  /// Path relative to the container root (portable, '/' separators).
  final String relPath;
  final String createdAt;
  final String updatedAt;
  final Map<String, Object?> metadata;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'mime': mime,
    'category': category,
    'size': size,
    'sha256': sha256,
    'relPath': relPath,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'metadata': metadata,
  };

  factory ManagedFile.fromRow(Map<String, Object?> r) => ManagedFile(
    id: r['id'] as String,
    name: r['name'] as String,
    mime: r['mime'] as String,
    category: r['category'] as String,
    size: r['size'] as int,
    sha256: r['sha256'] as String,
    relPath: r['rel_path'] as String,
    createdAt: r['created_at'] as String,
    updatedAt: r['updated_at'] as String,
    metadata: (jsonDecode(r['metadata'] as String) as Map).cast(),
  );
}

class FileLink {
  FileLink(this.fileId, this.table, this.recordId, this.field);
  final String fileId;
  final String table;
  final String recordId;
  final String field;
}

class FileCheckReport {
  final List<String> missing = [];
  final List<String> corrupted = [];
  final List<String> orphanBlobs = [];
  int checked = 0;
  bool get ok => missing.isEmpty && corrupted.isEmpty;
  Map<String, Object?> toJson() => {
    'ok': ok,
    'checked': checked,
    'missing': missing,
    'corrupted': corrupted,
    'orphanBlobs': orphanBlobs,
  };
}

/// Import policy for files entering a container.
class FilePolicy {
  const FilePolicy({
    this.maxBytes = 2 * 1024 * 1024 * 1024,
    this.blockedExtensions = defaultBlocked,
    this.rejectMismatchedContent = true,
  });

  final int maxBytes;
  final Set<String> blockedExtensions;

  /// Reject files whose content signature contradicts their extension
  /// (e.g. a Windows executable renamed to .pdf).
  final bool rejectMismatchedContent;

  static const defaultBlocked = {
    'exe',
    'dll',
    'com',
    'scr',
    'bat',
    'cmd',
    'msi',
    'ps1',
    'vbs',
    'vbe',
    'jse',
    'wsf',
    'hta',
    'cpl',
    'lnk',
    'apk',
    'jar',
    'sh',
    'so',
  };
}

/// ANATECH FILE MANAGER: media and attachments of a container.
///
/// Files are stored once per content (SHA-256 addressed) under
/// `media/<category>/<aa>/<sha256>.<ext>`; each import creates a logical
/// file entry with a stable UUID, which records reference.
class FileManager {
  FileManager(this.container, {this.policy = const FilePolicy()});

  final AfdbContainer container;
  FilePolicy policy;

  String _abs(String rel) => p.joinAll([container.path, ...rel.split('/')]);

  /// Absolute path of a managed file's content.
  String absolutePath(ManagedFile f) => _abs(f.relPath);

  /// Imports [source] by streaming it into the container.
  Future<ManagedFile> importFile(
    String source, {
    String? name,
    Map<String, Object?> metadata = const {},
  }) async {
    final src = File(source);
    if (!src.existsSync()) {
      throw AnatechException(AnatechErrorCode.notFound, 'File not found: $source');
    }
    final displayName = (name ?? p.basename(source)).trim();
    _checkName(displayName);
    final size = src.lengthSync();
    if (size > policy.maxBytes) {
      throw AnatechException(
        AnatechErrorCode.validationFailed,
        'File exceeds the maximum size (${policy.maxBytes} bytes)',
        details: {'size': size},
      );
    }
    final head = await _readHead(src);
    final mime = mimeFromName(displayName);
    _checkContent(displayName, head);
    final free = freeDiskSpace(container.path);
    if (free != null && free < size + 16 * 1024 * 1024) {
      throw AnatechException(
        AnatechErrorCode.io,
        'Insufficient disk space to import this file',
        details: {'needed': size, 'free': free, 'diskFull': true},
      );
    }
    final tmpPath = p.join(container.dir('tmp'), 'import-${newRandomId()}.part');
    String hash;
    try {
      // Single pass: copy and hash simultaneously (constant memory).
      final sink = File(tmpPath).openWrite();
      final hashSink = _AccumulatingSink();
      final hasher = sha256.startChunkedConversion(hashSink);
      await for (final chunk in src.openRead()) {
        hasher.add(chunk);
        sink.add(chunk);
      }
      hasher.close();
      await sink.flush();
      await sink.close();
      hash = hashSink.value.toString();
      final raf = File(tmpPath).openSync(mode: FileMode.append);
      raf.flushSync();
      raf.closeSync();
    } on FileSystemException catch (e) {
      final t = File(tmpPath);
      if (t.existsSync()) t.deleteSync();
      throw ioError('Import failed', e);
    }
    return _register(tmpPath, hash, size, displayName, mime, metadata);
  }

  /// Imports in-memory bytes (small files, generated content).
  ManagedFile importBytes(
    List<int> bytes,
    String name, {
    Map<String, Object?> metadata = const {},
  }) {
    _checkName(name);
    _checkContent(name, bytes.take(16).toList());
    final tmpPath = p.join(container.dir('tmp'), 'import-${newRandomId()}.part');
    writeFileAtomic(tmpPath, bytes);
    final hash = sha256.convert(bytes).toString();
    return _register(tmpPath, hash, bytes.length, name, mimeFromName(name), metadata);
  }

  ManagedFile _register(
    String tmpPath,
    String hash,
    int size,
    String name,
    String mime,
    Map<String, Object?> metadata,
  ) {
    final cat = categoryOf(mime);
    final ext = p.extension(name).toLowerCase().replaceAll('.', '');
    final rel = 'media/$cat/${hash.substring(0, 2)}/$hash${ext.isEmpty ? '' : '.$ext'}';
    final target = File(_abs(rel));
    if (target.existsSync() && target.lengthSync() == size) {
      File(tmpPath).deleteSync(); // Deduplicated: content already stored.
    } else {
      target.parent.createSync(recursive: true);
      File(tmpPath).renameSync(target.path);
    }
    final id = newId();
    final now = nowIso();
    final db = container.db;
    db.transaction(() {
      db.raw.execute(
        'INSERT INTO _anatech_files(id, name, mime, category, size, sha256, rel_path, created_at, updated_at, metadata) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [id, name, mime, cat, size, hash, rel, now, now, jsonEncode(metadata)],
      );
      db.audit('file.import', id, {'name': name, 'size': size});
    });
    return get(id)!;
  }

  void _checkName(String name) {
    if (name.isEmpty ||
        name.length > 255 ||
        name.contains('/') ||
        name.contains('\\') ||
        name.contains('\u0000')) {
      invalidArg('Invalid file name "$name"');
    }
    final ext = p.extension(name).toLowerCase().replaceAll('.', '');
    if (policy.blockedExtensions.contains(ext)) {
      throw AnatechException(
        AnatechErrorCode.validationFailed,
        'Files of type .$ext are blocked by the import policy',
        details: {'extension': ext},
      );
    }
  }

  void _checkContent(String name, List<int> head) {
    final detected = sniffSignature(head);
    if (detected == 'executable') {
      throw AnatechException(
        AnatechErrorCode.validationFailed,
        'File content is an executable program: refused',
        details: {'name': name},
      );
    }
    if (!policy.rejectMismatchedContent || detected == null) return;
    final declared = mimeFromName(name);
    if (!signatureCompatible(declared, detected)) {
      throw AnatechException(
        AnatechErrorCode.validationFailed,
        'File content ($detected) does not match its extension ($declared)',
        details: {'declared': declared, 'detected': detected},
      );
    }
  }

  Future<List<int>> _readHead(File f) async {
    final raf = await f.open();
    try {
      return await raf.read(16);
    } finally {
      await raf.close();
    }
  }

  ManagedFile? get(String id) {
    final r = container.db.raw.select('SELECT * FROM _anatech_files WHERE id = ?', [id]);
    return r.isEmpty ? null : ManagedFile.fromRow(r.first);
  }

  ManagedFile require(String id) =>
      get(id) ?? (throw AnatechException(AnatechErrorCode.notFound, 'File "$id" not found'));

  /// Lists / searches files by name or MIME type, paginated.
  List<ManagedFile> list({String? search, String? category, int limit = 200, int offset = 0}) {
    final where = <String>[];
    final args = <Object?>[];
    if (search != null && search.trim().isNotEmpty) {
      where.add("(name LIKE ? ESCAPE '\\' OR mime LIKE ? ESCAPE '\\')");
      final s =
          '%${search.trim().replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_')}%';
      args.addAll([s, s]);
    }
    if (category != null) {
      where.add('category = ?');
      args.add(category);
    }
    final rows = container.db.raw.select(
      'SELECT * FROM _anatech_files${where.isEmpty ? '' : ' WHERE ${where.join(' AND ')}'} '
      'ORDER BY created_at DESC LIMIT ? OFFSET ?',
      [...args, limit, offset],
    );
    return [for (final r in rows) ManagedFile.fromRow(r)];
  }

  /// Renames the logical file (content and id unchanged).
  ManagedFile rename(String id, String newName) {
    _checkName(newName);
    require(id);
    container.db.transaction(() {
      container.db.raw.execute('UPDATE _anatech_files SET name = ?, updated_at = ? WHERE id = ?', [
        newName,
        nowIso(),
        id,
      ]);
      container.db.audit('file.rename', id, {'name': newName});
    });
    return require(id);
  }

  ManagedFile setMetadata(String id, Map<String, Object?> metadata) {
    require(id);
    container.db.raw.execute(
      'UPDATE _anatech_files SET metadata = ?, updated_at = ? WHERE id = ?',
      [jsonEncode(metadata), nowIso(), id],
    );
    return require(id);
  }

  /// Associates a file with a record (many-to-many).
  void link(String fileId, String table, String recordId, {String field = ''}) {
    require(fileId);
    if (container.db.get(table, recordId) == null) {
      throw AnatechException(AnatechErrorCode.notFound, 'Record "$recordId" not found in "$table"');
    }
    container.db.raw.execute(
      'INSERT OR IGNORE INTO _anatech_file_links(file_id, table_name, record_id, field, created_at) '
      'VALUES (?, ?, ?, ?, ?)',
      [fileId, table, recordId, field, nowIso()],
    );
  }

  void unlink(String fileId, String table, String recordId, {String field = ''}) {
    container.db.raw.execute(
      'DELETE FROM _anatech_file_links WHERE file_id = ? AND table_name = ? AND record_id = ? AND field = ?',
      [fileId, table, recordId, field],
    );
  }

  List<ManagedFile> filesOf(String table, String recordId) {
    final rows = container.db.raw.select(
      'SELECT f.* FROM _anatech_files f JOIN _anatech_file_links l ON l.file_id = f.id '
      'WHERE l.table_name = ? AND l.record_id = ? ORDER BY l.created_at',
      [table, recordId],
    );
    return [for (final r in rows) ManagedFile.fromRow(r)];
  }

  List<FileLink> linksOf(String fileId) => [
    for (final r in container.db.raw.select('SELECT * FROM _anatech_file_links WHERE file_id = ?', [
      fileId,
    ]))
      FileLink(
        r['file_id'] as String,
        r['table_name'] as String,
        r['record_id'] as String,
        r['field'] as String,
      ),
  ];

  /// Number of references to the file: explicit links + fileRef columns.
  int usageCount(String fileId) {
    var n =
        container.db.raw.select('SELECT count(*) AS n FROM _anatech_file_links WHERE file_id = ?', [
              fileId,
            ]).first['n']
            as int;
    for (final t in container.db.tables) {
      for (final c in t.columns.where((c) => c.type == FieldType.fileRef)) {
        n += container.db.count(t.name, [Filter.eq(c.name, fileId)]);
      }
    }
    return n;
  }

  /// Deletes a logical file. Refused while referenced unless [force]
  /// (which removes links; fileRef columns still block via RESTRICT).
  void delete(String id, {bool force = false}) {
    final f = require(id);
    final used = usageCount(id);
    if (used > 0 && !force) {
      throw AnatechException(
        AnatechErrorCode.confirmationRequired,
        'File "${f.name}" is used by $used record(s)',
        details: {'usage': used},
      );
    }
    container.db.transaction(() {
      container.db.raw.execute('DELETE FROM _anatech_file_links WHERE file_id = ?', [id]);
      container.db.raw.execute('DELETE FROM _anatech_files WHERE id = ?', [id]);
      container.db.audit('file.delete', id, {'name': f.name});
    });
    final shared =
        container.db.raw.select('SELECT count(*) AS n FROM _anatech_files WHERE sha256 = ?', [
              f.sha256,
            ]).first['n']
            as int;
    if (shared == 0) {
      final blob = File(_abs(f.relPath));
      if (blob.existsSync()) blob.deleteSync();
    }
  }

  /// Copies a managed file out of the container.
  Future<String> exportFile(String id, String destinationDir, {bool overwrite = false}) async {
    final f = require(id);
    final src = File(_abs(f.relPath));
    if (!src.existsSync()) {
      throw AnatechException(
        AnatechErrorCode.notFound,
        'Content of "${f.name}" is missing from the container',
      );
    }
    Directory(destinationDir).createSync(recursive: true);
    var out = p.join(destinationDir, f.name);
    if (!overwrite) {
      var i = 1;
      while (File(out).existsSync()) {
        out = p.join(
          destinationDir,
          '${p.basenameWithoutExtension(f.name)} ($i)${p.extension(f.name)}',
        );
        i++;
      }
    }
    await src.copy(out);
    return out;
  }

  /// Verifies presence, size and (optionally) SHA-256 of every file.
  Future<FileCheckReport> verify({bool rehash = true}) async {
    final report = FileCheckReport();
    final rows = container.db.raw.select(
      'SELECT DISTINCT sha256, size, rel_path FROM _anatech_files',
    );
    final known = <String>{};
    for (final r in rows) {
      report.checked++;
      final rel = r['rel_path'] as String;
      known.add(p.normalize(_abs(rel)));
      final f = File(_abs(rel));
      if (!f.existsSync()) {
        report.missing.add(rel);
        continue;
      }
      if (f.lengthSync() != r['size']) {
        report.corrupted.add(rel);
        continue;
      }
      if (rehash && await sha256File(f.path) != r['sha256']) {
        report.corrupted.add(rel);
      }
    }
    final media = Directory(container.dir('media'));
    if (media.existsSync()) {
      for (final e in media.listSync(recursive: true)) {
        if (e is File && !known.contains(p.normalize(e.path))) {
          report.orphanBlobs.add(p.relative(e.path, from: container.path));
        }
      }
    }
    return report;
  }

  /// Removes stored blobs no longer referenced by any file entry
  /// (e.g. after an interrupted import). Returns bytes freed.
  Future<int> collectGarbage() async {
    final r = await verify(rehash: false);
    var freed = 0;
    for (final rel in r.orphanBlobs) {
      final f = File(p.join(container.path, rel));
      freed += f.lengthSync();
      f.deleteSync();
    }
    container.cleanupTemp(olderThan: const Duration(hours: 1));
    return freed;
  }

  /// Logical files whose content is missing (e.g. container moved without
  /// its media folder).
  List<ManagedFile> missingFiles() => [
    for (final f in list(limit: 1 << 30))
      if (!File(_abs(f.relPath)).existsSync()) f,
  ];

  /// Detects duplicates: logical files sharing the same content.
  Map<String, List<ManagedFile>> duplicates() {
    final rows = container.db.raw.select(
      'SELECT * FROM _anatech_files WHERE sha256 IN '
      '(SELECT sha256 FROM _anatech_files GROUP BY sha256 HAVING count(*) > 1) '
      'ORDER BY sha256, created_at',
    );
    final out = <String, List<ManagedFile>>{};
    for (final r in rows) {
      out.putIfAbsent(r['sha256'] as String, () => []).add(ManagedFile.fromRow(r));
    }
    return out;
  }

  /// Total bytes actually stored (deduplicated).
  int storedBytes() =>
      container.db.raw
              .select(
                'SELECT coalesce(sum(size), 0) AS s FROM '
                '(SELECT DISTINCT sha256, size FROM _anatech_files)',
              )
              .first['s']
          as int;
}

class _AccumulatingSink implements Sink<Digest> {
  late Digest value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
