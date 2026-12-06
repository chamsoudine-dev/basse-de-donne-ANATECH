import 'dart:convert';
import 'dart:io';

/// Synchronous, buffered UTF-8 text file writer with bounded memory.
///
/// An `IOSink` written in a loop that never awaits keeps the whole output in
/// memory until the loop ends; exports of millions of rows must not do that.
class SyncTextWriter implements StringSink {
  SyncTextWriter(String path, {this.bufferSize = 1 << 20})
    : _raf = File(path).openSync(mode: FileMode.write);

  final RandomAccessFile _raf;
  final int bufferSize;
  final StringBuffer _buf = StringBuffer();
  bool _closed = false;

  void _maybeFlush() {
    if (_buf.length >= bufferSize) flush();
  }

  void flush() {
    if (_buf.isEmpty) return;
    _raf.writeFromSync(utf8.encode(_buf.toString()));
    _buf.clear();
  }

  @override
  void write(Object? object) {
    _buf.write(object);
    _maybeFlush();
  }

  @override
  void writeAll(Iterable<dynamic> objects, [String separator = '']) {
    _buf.writeAll(objects, separator);
    _maybeFlush();
  }

  @override
  void writeCharCode(int charCode) => _buf.writeCharCode(charCode);

  @override
  void writeln([Object? object = '']) {
    _buf.writeln(object);
    _maybeFlush();
  }

  /// Flushes to disk (fsync) and closes.
  void close() {
    if (_closed) return;
    _closed = true;
    try {
      flush();
      _raf.flushSync();
    } finally {
      _raf.closeSync();
    }
  }
}
