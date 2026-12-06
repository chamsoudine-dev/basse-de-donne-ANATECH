import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:anatech_core/src/util/zip_writer.dart';
import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'helpers.dart';

bool get _hasPython {
  try {
    return Process.runSync('python3', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

void main() {
  for (final z64 in [true, false]) {
    test('round trip with package:archive and python zipfile (zip64: $z64)', () {
      final d = tempDir();
      final big = File(p.join(d.path, 'big.bin'));
      final r = Random(1);
      final data = Uint8List(3 * 1024 * 1024 + 17);
      for (var i = 0; i < data.length; i++) {
        data[i] = i % 7 == 0 ? r.nextInt(256) : 65;
      }
      big.writeAsBytesSync(data);
      final out = p.join(d.path, 'x.zip');
      final w = ZipStreamWriter(out, zip64: z64);
      final sha = w.addFile('dir/big.bin', big);
      w.addString('é/texte.txt', 'Bonjour Ouagadougou');
      w.addBytes('stored.bin', [1, 2, 3], compress: false);
      w.addBytes('empty', const []);
      w.close();
      expect(sha, sha256.convert(data).toString());

      final input = InputFileStream(out);
      addTearDown(input.closeSync); // Windows cannot delete an open file
      final arc = ZipDecoder().decodeStream(input);
      expect(arc.files.map((f) => f.name), ['dir/big.bin', 'é/texte.txt', 'stored.bin', 'empty']);
      expect(arc.findFile('dir/big.bin')!.readBytes(), data);
      expect(String.fromCharCodes(arc.findFile('é/texte.txt')!.readBytes()!), isNot(isEmpty));
      expect(arc.findFile('stored.bin')!.readBytes(), [1, 2, 3]);

      if (!_hasPython) return markTestSkipped('python3 not available');
      final py = Process.runSync('python3', [
        '-c',
        'import zipfile,sys,hashlib\n'
            'z=zipfile.ZipFile(sys.argv[1])\n'
            'assert z.testzip() is None\n'
            'print(hashlib.sha256(z.read("dir/big.bin")).hexdigest())\n'
            'print(z.read("é/texte.txt").decode())',
        out,
      ]);
      expect(py.exitCode, 0, reason: '${py.stderr}');
      final lines = const LineSplitter().convert((py.stdout as String).trim());
      expect(lines[0], sha);
      expect(lines[1], 'Bonjour Ouagadougou');
    });
  }

  test('more than 65535 entries uses ZIP64 end records', () {
    final d = tempDir();
    final out = p.join(d.path, 'many.zip');
    final w = ZipStreamWriter(out);
    for (var i = 0; i < 70000; i++) {
      w.addBytes('f$i', [i & 0xff], compress: false);
    }
    w.close();
    final input = InputFileStream(out);
    addTearDown(input.closeSync);
    final arc = ZipDecoder().decodeStream(input);
    expect(arc.files.length, 70000);
    expect(arc.findFile('f69999')!.readBytes(), [69999 & 0xff]);
    if (!_hasPython) return;
    final py = Process.runSync('python3', [
      '-c',
      'import zipfile,sys; z=zipfile.ZipFile(sys.argv[1]); print(len(z.namelist()))',
      out,
    ]);
    expect((py.stdout as String).trim(), '70000');
  });
}
