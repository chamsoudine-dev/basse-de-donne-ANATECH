import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../errors.dart';

/// Writes [bytes] to [path] atomically: temp file + flush (fsync) + rename.
/// A crash leaves either the old or the new content, never a mix.
void writeFileAtomic(String path, List<int> bytes) {
  final tmp = File('$path.tmp-${DateTime.now().microsecondsSinceEpoch}');
  try {
    final raf = tmp.openSync(mode: FileMode.writeOnly);
    try {
      raf.writeFromSync(bytes);
      raf.flushSync();
    } finally {
      raf.closeSync();
    }
    tmp.renameSync(path);
  } on FileSystemException catch (e) {
    if (tmp.existsSync()) tmp.deleteSync();
    throw ioError('Cannot write $path', e);
  }
}

AnatechException ioError(String message, FileSystemException e) {
  final code = e.osError?.errorCode;
  // ENOSPC (28 on Linux/Android) / ERROR_DISK_FULL (112 on Windows).
  final full = code == 28 || code == 112 || code == 39;
  return AnatechException(
    AnatechErrorCode.io,
    full ? 'Insufficient disk space: $message' : '$message: ${e.message}',
    cause: e,
    details: {'path': e.path, if (full) 'diskFull': true},
  );
}

/// Streaming SHA-256 of a file (constant memory).
Future<String> sha256File(String path) async {
  final digest = await sha256.bind(File(path).openRead()).first;
  return digest.toString();
}

/// Synchronous chunked SHA-256 (constant memory), for isolate workers.
String sha256FileSync(String path) {
  final out = _DigestSink();
  final input = sha256.startChunkedConversion(out);
  final raf = File(path).openSync();
  try {
    final buf = List<int>.filled(1 << 20, 0);
    while (true) {
      final n = raf.readIntoSync(buf);
      if (n <= 0) break;
      input.add(n == buf.length ? buf : buf.sublist(0, n));
    }
  } finally {
    raf.closeSync();
  }
  input.close();
  return out.value.toString();
}

class _DigestSink implements Sink<Digest> {
  late Digest value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

/// Recursive size of a directory in bytes.
int directorySize(Directory dir) {
  if (!dir.existsSync()) return 0;
  var total = 0;
  for (final e in dir.listSync(recursive: true, followLinks: false)) {
    if (e is File) total += e.lengthSync();
  }
  return total;
}

/// Recursively copies [from] to [to] (which must not exist).
void copyDirectory(Directory from, Directory to, {Set<String> skipTop = const {}}) {
  to.createSync(recursive: true);
  for (final e in from.listSync(recursive: false, followLinks: false)) {
    final name = p.basename(e.path);
    if (skipTop.contains(name)) continue;
    final target = p.join(to.path, name);
    if (e is Directory) {
      copyDirectory(e, Directory(target));
    } else if (e is File) {
      e.copySync(target);
    }
  }
}

/// Free bytes on the volume holding [path], when the platform tells us.
/// Returns null if unknown (the caller must then rely on write errors).
int? freeDiskSpace(String path) {
  try {
    if (Platform.isLinux || Platform.isAndroid || Platform.isMacOS) {
      final r = Process.runSync('df', ['-Pk', path]);
      if (r.exitCode != 0) return null;
      final lines = (r.stdout as String).trim().split('\n');
      final cols = lines.last.split(RegExp(r'\s+'));
      return int.parse(cols[3]) * 1024;
    }
  } on Object {
    return null;
  }
  return null;
}
