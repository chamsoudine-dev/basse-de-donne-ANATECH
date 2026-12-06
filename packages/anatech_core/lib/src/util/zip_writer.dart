import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:crypto/crypto.dart';

import '../errors.dart';

/// Streaming ZIP writer using the platform's native zlib (dart:io), with
/// ZIP64 support for archives and entries larger than 4 GB.
///
/// Why not package:archive's encoder: its pure-Dart deflate measured at
/// ~3 MB/s on the benchmark machine (35 s for a 100 000-row XLSX); native
/// zlib is an order of magnitude faster. Reading still uses package:archive.
///
/// Each entry is streamed once: CRC-32, sizes and (optionally) SHA-256 are
/// computed in the same pass, then the local header is patched in place.
class ZipStreamWriter {
  ZipStreamWriter(String path, {this.zip64 = true})
    : _raf = File(path).openSync(mode: FileMode.write);

  /// When true, every local header carries a ZIP64 extra field so entries of
  /// any size can be written. Keep false for files opened by tools that
  /// dislike ZIP64 (XLSX); entries are then limited to 4 GB.
  final bool zip64;
  final RandomAccessFile _raf;
  final List<_Entry> _entries = [];
  bool _closed = false;

  static const _u32 = 0xFFFFFFFF;

  /// Adds a file from disk. Returns its SHA-256 (hex) computed while
  /// streaming, so the file is read only once.
  String addFile(String name, File source, {bool compress = true}) {
    final raf = source.openSync();
    try {
      final buf = Uint8List(1 << 20);
      Iterable<List<int>> chunks() sync* {
        while (true) {
          final n = raf.readIntoSync(buf);
          if (n <= 0) break;
          yield Uint8List.sublistView(buf, 0, n);
        }
      }

      return _add(name, chunks(), compress);
    } finally {
      raf.closeSync();
    }
  }

  /// Adds in-memory content. Returns its SHA-256 (hex).
  String addBytes(String name, List<int> bytes, {bool compress = true}) =>
      _add(name, [bytes], compress);

  String addString(String name, String text, {bool compress = true}) =>
      addBytes(name, utf8.encode(text), compress: compress);

  String _add(String name, Iterable<List<int>> chunks, bool compress) {
    if (_closed) throw StateError('ZipStreamWriter closed');
    final nameBytes = utf8.encode(name);
    final offset = _raf.positionSync();
    final (time, date) = _dosNow();
    final method = compress ? 8 : 0;
    // Local header with placeholders, patched after the data is written.
    final header = BytesBuilder()
      ..add(_le32(0x04034b50))
      ..add(_le16(zip64 ? 45 : 20))
      ..add(_le16(0x0800)) // UTF-8 names
      ..add(_le16(method))
      ..add(_le16(time))
      ..add(_le16(date))
      ..add(_le32(0)) // crc
      ..add(_le32(zip64 ? _u32 : 0)) // compressed size
      ..add(_le32(zip64 ? _u32 : 0)) // uncompressed size
      ..add(_le16(nameBytes.length))
      ..add(_le16(zip64 ? 20 : 0))
      ..add(nameBytes);
    if (zip64) {
      header
        ..add(_le16(0x0001))
        ..add(_le16(16))
        ..add(_le64(0))
        ..add(_le64(0));
    }
    _raf.writeFromSync(header.takeBytes());
    final dataStart = _raf.positionSync();

    var crc = 0;
    var usize = 0;
    final sha = _ShaSink();
    final shaIn = sha256.startChunkedConversion(sha);
    if (compress) {
      final out = _RafSink(_raf);
      final z = ZLibEncoder(raw: true, level: 6).startChunkedConversion(out);
      for (final c in chunks) {
        crc = getCrc32(c, crc);
        usize += c.length;
        shaIn.add(c);
        z.add(c);
      }
      z.close();
    } else {
      for (final c in chunks) {
        crc = getCrc32(c, crc);
        usize += c.length;
        shaIn.add(c);
        _raf.writeFromSync(c);
      }
    }
    shaIn.close();
    final end = _raf.positionSync();
    final csize = end - dataStart;
    if (!zip64 && (csize >= _u32 || usize >= _u32 || offset >= _u32)) {
      throw AnatechException(
        AnatechErrorCode.io,
        'Entry "$name" exceeds 4 GB; this file type cannot use ZIP64',
      );
    }
    _raf.setPositionSync(offset + 14);
    _raf.writeFromSync(_le32(crc));
    if (!zip64) {
      _raf.writeFromSync(_le32(csize));
      _raf.writeFromSync(_le32(usize));
    } else {
      _raf.setPositionSync(offset + 30 + nameBytes.length + 4);
      _raf.writeFromSync(_le64(usize));
      _raf.writeFromSync(_le64(csize));
    }
    _raf.setPositionSync(end);
    _entries.add(_Entry(nameBytes, method, time, date, crc, csize, usize, offset));
    return sha.digest.toString();
  }

  void close() {
    if (_closed) return;
    _closed = true;
    try {
      final cdStart = _raf.positionSync();
      for (final e in _entries) {
        final big = <int>[];
        final u = e.usize >= _u32 ? _u32 : e.usize;
        final c = e.csize >= _u32 ? _u32 : e.csize;
        final o = e.offset >= _u32 ? _u32 : e.offset;
        if (u == _u32) big.addAll(_le64(e.usize));
        if (c == _u32) big.addAll(_le64(e.csize));
        if (o == _u32) big.addAll(_le64(e.offset));
        final extra = big.isEmpty ? <int>[] : [..._le16(0x0001), ..._le16(big.length), ...big];
        final b = BytesBuilder()
          ..add(_le32(0x02014b50))
          ..add(_le16(zip64 ? 45 : 20)) // made by (MS-DOS/FAT attributes)
          ..add(_le16(zip64 ? 45 : 20))
          ..add(_le16(0x0800))
          ..add(_le16(e.method))
          ..add(_le16(e.time))
          ..add(_le16(e.date))
          ..add(_le32(e.crc))
          ..add(_le32(c))
          ..add(_le32(u))
          ..add(_le16(e.name.length))
          ..add(_le16(extra.length))
          ..add(_le16(0)) // comment
          ..add(_le16(0)) // disk
          ..add(_le16(0)) // internal attributes
          ..add(_le32(0)) // external attributes
          ..add(_le32(o))
          ..add(e.name)
          ..add(extra);
        _raf.writeFromSync(b.takeBytes());
      }
      final cdEnd = _raf.positionSync();
      final cdSize = cdEnd - cdStart;
      final needs64 = _entries.length >= 0xFFFF || cdSize >= _u32 || cdStart >= _u32;
      if (needs64) {
        if (!zip64) {
          throw AnatechException(AnatechErrorCode.io, 'Archive exceeds ZIP limits');
        }
        _raf.writeFromSync([
          ..._le32(0x06064b50),
          ..._le64(44),
          ..._le16(45),
          ..._le16(45),
          ..._le32(0),
          ..._le32(0),
          ..._le64(_entries.length),
          ..._le64(_entries.length),
          ..._le64(cdSize),
          ..._le64(cdStart),
          ..._le32(0x07064b50),
          ..._le32(0),
          ..._le64(cdEnd),
          ..._le32(1),
        ]);
      }
      _raf.writeFromSync([
        ..._le32(0x06054b50),
        ..._le16(0),
        ..._le16(0),
        ..._le16(needs64 ? 0xFFFF : _entries.length),
        ..._le16(needs64 ? 0xFFFF : _entries.length),
        ..._le32(needs64 ? _u32 : cdSize),
        ..._le32(needs64 ? _u32 : cdStart),
        ..._le16(0),
      ]);
      _raf.flushSync();
    } finally {
      _raf.closeSync();
    }
  }

  /// Closes the file without writing a directory (the caller deletes it).
  void abort() {
    if (_closed) return;
    _closed = true;
    _raf.closeSync();
  }

  static (int, int) _dosNow() {
    final t = DateTime.now();
    final time = (t.hour << 11) | (t.minute << 5) | (t.second ~/ 2);
    final date = ((t.year - 1980).clamp(0, 127) << 9) | (t.month << 5) | t.day;
    return (time, date);
  }

  static List<int> _le16(int v) => [v & 0xff, (v >> 8) & 0xff];
  static List<int> _le32(int v) => [v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff];
  static List<int> _le64(int v) => [..._le32(v & _u32), ..._le32((v >> 32) & _u32)];
}

class _Entry {
  _Entry(
    this.name,
    this.method,
    this.time,
    this.date,
    this.crc,
    this.csize,
    this.usize,
    this.offset,
  );
  final List<int> name;
  final int method, time, date, crc, csize, usize, offset;
}

class _RafSink implements Sink<List<int>> {
  _RafSink(this._raf);
  final RandomAccessFile _raf;
  @override
  void add(List<int> data) => _raf.writeFromSync(data);
  @override
  void close() {}
}

class _ShaSink implements Sink<Digest> {
  late Digest digest;
  @override
  void add(Digest d) => digest = d;
  @override
  void close() {}
}
