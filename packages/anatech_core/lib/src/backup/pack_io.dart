import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sql;

import '../engine/database.dart';
import '../errors.dart';

/// Storage of `.afdbpack` entries. Two interchangeable encodings:
///
/// * [ZipPackWriter]: standard ZIP, inspectable with any archive tool;
/// * [VaultPackWriter]: password-protected file using the native
///   SQLite3 Multiple Ciphers engine (SQLCipher v4: AES-256-CBC +
///   HMAC-SHA512 per page, PBKDF2-HMAC-SHA512 256k iterations). Chosen over
///   pure-Dart AES-GCM, measured ~30x slower (see ADR-0004).
abstract class PackWriter {
  /// Adds a file, returns its SHA-256 (computed while streaming).
  String addFile(String entry, File source, {bool compress = true});
  String addBytes(String entry, List<int> bytes);
  void close();
}

abstract class PackReader {
  List<String> get entries;
  bool contains(String entry) => entries.contains(entry);
  Uint8List readBytes(String entry);

  /// Extracts [entry] to [outPath]; returns the SHA-256 of what was written.
  String extractTo(String entry, String outPath);
  void close();
}

enum PackKind { zip, vault }

PackKind detectPackKind(String path) {
  final raf = File(path).openSync();
  try {
    final h = raf.readSync(4);
    if (h.length == 4 && h[0] == 0x50 && h[1] == 0x4B && h[2] == 3 && h[3] == 4) {
      return PackKind.zip;
    }
    return PackKind.vault;
  } finally {
    raf.closeSync();
  }
}

class ZipPackWriter implements PackWriter {
  ZipPackWriter(String path) {
    _enc.create(path);
  }
  final ZipFileEncoder _enc = ZipFileEncoder();

  @override
  String addFile(String entry, File source, {bool compress = true}) {
    _enc.addFileSync(source, entry, compress ? 6 : 0);
    return _sha(source.path);
  }

  @override
  String addBytes(String entry, List<int> bytes) {
    _enc.addArchiveFile(ArchiveFile.bytes(entry, bytes));
    return sha256.convert(bytes).toString();
  }

  @override
  void close() => _enc.closeSync();
}

String _sha(String path) {
  final out = _DS();
  final input = sha256.startChunkedConversion(out);
  final raf = File(path).openSync();
  try {
    final buf = Uint8List(1 << 20);
    while (true) {
      final n = raf.readIntoSync(buf);
      if (n <= 0) break;
      input.add(Uint8List.sublistView(buf, 0, n));
    }
  } finally {
    raf.closeSync();
  }
  input.close();
  return out.v.toString();
}

class _DS implements Sink<Digest> {
  late Digest v;
  @override
  void add(Digest d) => v = d;
  @override
  void close() {}
}

class ZipPackReader extends PackReader {
  ZipPackReader(String path) : _input = InputFileStream(path) {
    try {
      _archive = ZipDecoder().decodeStream(_input);
    } on Object catch (e) {
      _input.closeSync();
      throw AnatechException(
          AnatechErrorCode.corrupted, 'Pack is not a readable archive',
          cause: e);
    }
  }
  final InputFileStream _input;
  late final Archive _archive;

  ArchiveFile _find(String entry) =>
      _archive.findFile(entry) ??
      (throw AnatechException(
          AnatechErrorCode.corrupted, 'Pack entry missing: $entry'));

  @override
  List<String> get entries =>
      [for (final f in _archive.files) if (f.isFile) f.name];

  @override
  Uint8List readBytes(String entry) {
    try {
      return _find(entry).readBytes() ?? Uint8List(0);
    } on AnatechException {
      rethrow;
    } on Object catch (e) {
      throw AnatechException(AnatechErrorCode.corrupted,
          'Pack entry "$entry" is damaged', cause: e);
    }
  }

  @override
  String extractTo(String entry, String outPath) {
    final f = _find(entry);
    Directory(p.dirname(outPath)).createSync(recursive: true);
    final out = OutputFileStream(outPath);
    try {
      f.writeContent(out);
    } on Object catch (e) {
      throw AnatechException(AnatechErrorCode.corrupted,
          'Pack entry "$entry" is damaged', cause: e);
    } finally {
      out.closeSync();
    }
    return _sha(outPath);
  }

  @override
  void close() => _input.closeSync();
}

const _chunk = 1 << 20;

class VaultPackWriter implements PackWriter {
  VaultPackWriter(String path, String password) {
    if (password.isEmpty) invalidArg('Password must not be empty');
    _db = sql.sqlite3.open(path);
    _db.execute(SqliteFiles.cipherPragmas);
    _db.execute('PRAGMA key = ${SqliteFiles.keyLiteral(password)}');
    _db.execute('PRAGMA journal_mode = OFF');
    _db.execute('PRAGMA synchronous = OFF');
    _db.execute('''
CREATE TABLE entries (path TEXT PRIMARY KEY, size INTEGER NOT NULL, sha256 TEXT NOT NULL);
CREATE TABLE chunks (path TEXT NOT NULL, idx INTEGER NOT NULL, data BLOB NOT NULL,
  PRIMARY KEY (path, idx)) WITHOUT ROWID;''');
    _db.execute('BEGIN');
    _ins = _db.prepare('INSERT INTO chunks(path, idx, data) VALUES (?, ?, ?)');
  }

  late final sql.Database _db;
  late final sql.PreparedStatement _ins;

  @override
  String addFile(String entry, File source, {bool compress = true}) {
    final out = _DS();
    final hasher = sha256.startChunkedConversion(out);
    final raf = source.openSync();
    var idx = 0, size = 0;
    try {
      final buf = Uint8List(_chunk);
      while (true) {
        final n = raf.readIntoSync(buf);
        if (n <= 0) break;
        final part = Uint8List.fromList(Uint8List.sublistView(buf, 0, n));
        hasher.add(part);
        _ins.execute([entry, idx++, part]);
        size += n;
      }
    } finally {
      raf.closeSync();
    }
    hasher.close();
    final h = out.v.toString();
    _db.execute('INSERT INTO entries VALUES (?, ?, ?)', [entry, size, h]);
    return h;
  }

  @override
  String addBytes(String entry, List<int> bytes) {
    for (var i = 0, idx = 0; i < bytes.length || idx == 0; i += _chunk, idx++) {
      final end = i + _chunk > bytes.length ? bytes.length : i + _chunk;
      _ins.execute([entry, idx, Uint8List.fromList(bytes.sublist(i, end))]);
      if (end >= bytes.length) break;
    }
    final h = sha256.convert(bytes).toString();
    _db.execute('INSERT INTO entries VALUES (?, ?, ?)', [entry, bytes.length, h]);
    return h;
  }

  @override
  void close() {
    _ins.close();
    _db.execute('COMMIT');
    _db.close();
  }
}

class VaultPackReader extends PackReader {
  VaultPackReader(String path, String? password) {
    if (password == null || password.isEmpty) {
      throw AnatechException(AnatechErrorCode.wrongKey,
          'This pack is password-protected: a password is required');
    }
    _db = SqliteFiles.open(path, key: password, readOnly: true);
    try {
      _entries = [
        for (final r in _db.select('SELECT path FROM entries ORDER BY path'))
          r['path'] as String
      ];
    } on sql.SqliteException catch (e) {
      _db.close();
      throw AnatechException(
          AnatechErrorCode.corrupted, 'Not a valid ANATECH pack', cause: e);
    }
  }
  late final sql.Database _db;
  late final List<String> _entries;

  @override
  List<String> get entries => _entries;

  Iterable<Uint8List> _chunks(String entry) sync* {
    if (!_entries.contains(entry)) {
      throw AnatechException(
          AnatechErrorCode.corrupted, 'Pack entry missing: $entry');
    }
    final n = _db
        .select('SELECT count(*) AS n FROM chunks WHERE path = ?', [entry])
        .first['n'] as int;
    for (var i = 0; i < n; i++) {
      final r = _db.select(
          'SELECT data FROM chunks WHERE path = ? AND idx = ?', [entry, i]);
      if (r.isEmpty) {
        throw AnatechException(
            AnatechErrorCode.corrupted, 'Pack entry "$entry" is truncated');
      }
      yield r.first['data'] as Uint8List;
    }
  }

  @override
  Uint8List readBytes(String entry) {
    final b = BytesBuilder(copy: false);
    for (final c in _chunks(entry)) {
      b.add(c);
    }
    return b.takeBytes();
  }

  @override
  String extractTo(String entry, String outPath) {
    Directory(p.dirname(outPath)).createSync(recursive: true);
    final out = _DS();
    final hasher = sha256.startChunkedConversion(out);
    final raf = File(outPath).openSync(mode: FileMode.writeOnly);
    try {
      for (final c in _chunks(entry)) {
        hasher.add(c);
        raf.writeFromSync(c);
      }
      raf.flushSync();
    } finally {
      raf.closeSync();
    }
    hasher.close();
    return out.v.toString();
  }

  @override
  void close() => _db.close();
}

PackReader openPackReader(String path, {String? password}) {
  if (!File(path).existsSync()) {
    throw AnatechException(AnatechErrorCode.notFound, 'Pack not found: $path');
  }
  return switch (detectPackKind(path)) {
    PackKind.zip => ZipPackReader(path),
    PackKind.vault => VaultPackReader(path, password),
  };
}
