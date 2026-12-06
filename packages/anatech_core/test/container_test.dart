import 'dart:convert';
import 'dart:io';

import 'package:anatech_core/anatech_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('cipher library is the encryption-capable build (no silent fallback)', () {
    expect(SqliteFiles.cipherLibraryVersion(), contains('SQLite3 Multiple Ciphers'));
    expect(SqliteFiles.requireCipher, returnsNormally);
  });

  group('Container lifecycle', () {
    test('create builds the layout and a valid manifest', () {
      final c = newContainer(name: 'CLIENTS');
      expect(c.path.endsWith('CLIENTS.afdb'), isTrue);
      for (final s in AfdbContainer.subdirs) {
        expect(Directory(c.dir(s)).existsSync(), isTrue, reason: s);
      }
      final m = jsonDecode(File(p.join(c.path, 'manifest.json')).readAsStringSync()) as Map;
      expect(m['format'], 'anatech.afdb');
      expect(m['formatVersion'], 1);
      expect(m['database']['encrypted'], false);
      expect(m.toString().toLowerCase(), isNot(contains('key=')));
    });

    test('exclusive lock: second open is refused, reopen after close works', () {
      final d = tempDir();
      final c = AfdbContainer.create(p.join(d.path, 'A'), name: 'A', deviceId: deviceA);
      expect(
        () => AfdbContainer.open(c.path, deviceId: deviceA),
        throwsCode(AnatechErrorCode.locked),
      );
      c.close();
      final again = AfdbContainer.open(c.path, deviceId: deviceA);
      again.close();
    });

    test('data survives close/reopen and container move (portability)', () {
      final d = tempDir();
      var c = AfdbContainer.create(p.join(d.path, 'SHOP'), name: 'SHOP', deviceId: deviceA);
      createShopSchema(c.db);
      final r = c.db.insert('customers', {'name': 'Moussa'});
      final f = c.files.importBytes(utf8.encode('hello'), 'note.txt');
      c.files.link(f.id, 'customers', r.id);
      c.close();
      expect(
        File(p.join(c.path, 'database.db-wal')).existsSync() &&
            File(p.join(c.path, 'database.db-wal')).lengthSync() > 0,
        isFalse,
        reason: 'WAL checkpointed on close',
      );
      final moved = AfdbContainer.move(c.path, p.join(d.path, 'elsewhere', 'SHOP2'));
      c = AfdbContainer.open(moved, deviceId: deviceA);
      expect(c.db.get('customers', r.id)!['name'], 'Moussa');
      final files = c.files.filesOf('customers', r.id);
      expect(files.single.id, f.id, reason: 'file ids stable after move');
      expect(File(c.files.absolutePath(files.single)).readAsStringSync(), 'hello');
      c.close();
    });

    test('copy, rename, delete with confirmation', () {
      final d = tempDir();
      final c = AfdbContainer.create(p.join(d.path, 'X'), name: 'X', deviceId: deviceA);
      expect(
        () => AfdbContainer.copy(c.path, p.join(d.path, 'Y')),
        throwsCode(AnatechErrorCode.locked),
      );
      c.rename('X renamed');
      c.close();
      final y = AfdbContainer.copy(c.path, p.join(d.path, 'Y'));
      expect(AfdbContainer.inspect(y).manifest.name, 'X renamed');
      expect(
        () => AfdbContainer.delete(y, confirmName: 'wrong'),
        throwsCode(AnatechErrorCode.confirmationRequired),
      );
      AfdbContainer.delete(y, confirmName: 'X renamed');
      expect(Directory(y).existsSync(), isFalse);
    });

    test('interrupted creation leaves no container under the final name', () {
      final d = tempDir();
      // Simulate a leftover from a crash.
      Directory(p.join(d.path, 'Z.afdb.creating-1234')).createSync();
      final c = AfdbContainer.create(p.join(d.path, 'Z'), name: 'Z', deviceId: deviceA);
      c.close();
      expect(AfdbContainer.inspect(c.path).manifest.name, 'Z');
    });

    test('newer format version is refused clearly', () {
      final c = newContainer();
      final mf = File(p.join(c.path, 'manifest.json'));
      final m = jsonDecode(mf.readAsStringSync()) as Map<String, Object?>;
      m['formatVersion'] = 99;
      mf.writeAsStringSync(jsonEncode(m));
      expect(() => Manifest.read(c.path), throwsCode(AnatechErrorCode.unsupportedVersion));
    });

    test('corrupted manifest is reported, not crashed on', () {
      final c = newContainer();
      File(p.join(c.path, 'manifest.json')).writeAsStringSync('{not json');
      expect(() => Manifest.read(c.path), throwsCode(AnatechErrorCode.corrupted));
    });

    test('damaged database file is detected', () {
      final d = tempDir();
      final c = AfdbContainer.create(p.join(d.path, 'D'), name: 'D', deviceId: deviceA);
      createShopSchema(c.db);
      for (var i = 0; i < 200; i++) {
        c.db.insert('customers', {'name': 'n$i' * 20});
      }
      c.close();
      final f = File(c.databasePath);
      final bytes = f.readAsBytesSync();
      // Overwrite a region in the middle of the file with garbage.
      for (var i = 4096 * 3; i < 4096 * 3 + 2000; i++) {
        bytes[i] = 0xAB;
      }
      f.writeAsBytesSync(bytes);
      try {
        final c2 = AfdbContainer.open(c.path, deviceId: deviceA);
        final r = c2.db.checkIntegrity();
        c2.close();
        expect(r.ok, isFalse);
      } on AnatechException catch (e) {
        expect(e.code, anyOf(AnatechErrorCode.corrupted, AnatechErrorCode.internal));
      }
    });
  });

  group('Encryption', () {
    test('encrypted container: unreadable without key, wrong key refused', () {
      final d = tempDir();
      final c = AfdbContainer.create(
        p.join(d.path, 'SECRET'),
        name: 'SECRET',
        deviceId: deviceA,
        encryptionKey: "pa'ss word",
      );
      createShopSchema(c.db);
      c.db.insert('customers', {'name': 'Confidentiel'});
      c.close();
      final raw = File(c.databasePath).readAsBytesSync();
      expect(String.fromCharCodes(raw.take(15)), isNot('SQLite format 3'));
      expect(latin1.decode(raw, allowInvalid: true), isNot(contains('Confidentiel')));
      expect(
        () => AfdbContainer.open(c.path, deviceId: deviceA),
        throwsCode(AnatechErrorCode.wrongKey),
      );
      expect(
        () => AfdbContainer.open(c.path, deviceId: deviceA, encryptionKey: 'nope'),
        throwsCode(AnatechErrorCode.wrongKey),
      );
      final ok = AfdbContainer.open(c.path, deviceId: deviceA, encryptionKey: "pa'ss word");
      expect(ok.db.count('customers'), 1);
      ok.close();
    });

    test('enable, change and remove encryption without data loss', () {
      final d = tempDir();
      var c = AfdbContainer.create(p.join(d.path, 'K'), name: 'K', deviceId: deviceA);
      createShopSchema(c.db);
      c.db.insert('customers', {'name': 'A'});
      c.changeEncryptionKey(null, 'k1');
      expect(c.isClosed, isTrue);
      c = AfdbContainer.open(c.path, deviceId: deviceA, encryptionKey: 'k1');
      expect(c.manifest.encrypted, isTrue);
      expect(c.db.count('customers'), 1);
      c.changeEncryptionKey('k1', 'k2');
      expect(
        () => AfdbContainer.open(c.path, deviceId: deviceA, encryptionKey: 'k1'),
        throwsCode(AnatechErrorCode.wrongKey),
      );
      c = AfdbContainer.open(c.path, deviceId: deviceA, encryptionKey: 'k2');
      c.changeEncryptionKey('k2', null);
      c = AfdbContainer.open(c.path, deviceId: deviceA);
      expect(c.manifest.encrypted, isFalse);
      expect(c.db.count('customers'), 1);
      expect(c.db.checkIntegrity().ok, isTrue);
      c.close();
    });
  });

  group('File manager', () {
    late AfdbContainer c;
    late String src;
    setUp(() {
      c = newContainer();
      createShopSchema(c.db);
      final d = tempDir();
      src = p.join(d.path, 'photo.png');
      File(src).writeAsBytesSync([0x89, 0x50, 0x4E, 0x47, 1, 2, 3, 4, 5, 6, 7, 8]);
    });

    test('import streams, deduplicates and links', () async {
      final a = await c.files.importFile(src);
      final b = await c.files.importFile(src, name: 'copy.png');
      expect(a.id, isNot(b.id));
      expect(a.relPath, b.relPath, reason: 'content stored once');
      expect(a.category, 'images');
      expect(c.files.duplicates().values.single.length, 2);
      final r = c.db.insert('customers', {'name': 'A'});
      c.files.link(a.id, 'customers', r.id);
      expect(() => c.files.delete(a.id), throwsCode(AnatechErrorCode.confirmationRequired));
      c.files.delete(b.id);
      expect(
        File(c.files.absolutePath(a)).existsSync(),
        isTrue,
        reason: 'blob kept while another file uses it',
      );
      c.db.delete('customers', r.id);
      c.files.delete(a.id);
      expect(File(c.files.absolutePath(a)).existsSync(), isFalse);
    });

    test('verify detects missing and corrupted content; gc removes orphans', () async {
      final a = await c.files.importFile(src);
      expect((await c.files.verify()).ok, isTrue);
      File(
        c.files.absolutePath(a),
      ).writeAsBytesSync([0x89, 0x50, 0x4E, 0x47, 0, 0, 0, 0, 0, 0, 0, 0]);
      expect((await c.files.verify()).corrupted, hasLength(1));
      File(c.files.absolutePath(a)).deleteSync();
      expect((await c.files.verify()).missing, hasLength(1));
      expect(c.files.missingFiles().single.id, a.id);
      File(p.join(c.dir('media'), 'images', 'zz', 'orphan.bin'))
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync([1, 2, 3]);
      expect(await c.files.collectGarbage(), 3);
    });

    test('import policy blocks executables and disguised content', () async {
      final d = tempDir();
      final exe = p.join(d.path, 'invoice.pdf');
      File(exe).writeAsBytesSync([0x4D, 0x5A, 0x90, 0, 3, 0, 0, 0]);
      expect(() => c.files.importFile(exe), throwsCode(AnatechErrorCode.validationFailed));
      final bat = p.join(d.path, 'run.bat');
      File(bat).writeAsStringSync('echo hi');
      expect(() => c.files.importFile(bat), throwsCode(AnatechErrorCode.validationFailed));
      final fakeJpg = p.join(d.path, 'x.jpg');
      File(fakeJpg).writeAsBytesSync([0x25, 0x50, 0x44, 0x46, 1, 2]);
      expect(() => c.files.importFile(fakeJpg), throwsCode(AnatechErrorCode.validationFailed));
    });

    test('fileRef columns are protected by RESTRICT', () async {
      c.db.createTable(TableDef('docs', columns: const [ColumnDef('scan', FieldType.fileRef)]));
      final f = await c.files.importFile(src);
      final r = c.db.insert('docs', {'scan': f.id});
      expect(c.files.usageCount(f.id), 1);
      expect(
        () => c.files.delete(f.id, force: true),
        throwsCode(AnatechErrorCode.constraintViolation),
      );
      c.db.delete('docs', r.id);
      c.files.delete(f.id);
    });

    test('export and rename', () async {
      final f = await c.files.importFile(src);
      c.files.rename(f.id, 'logo.png');
      final out = tempDir();
      final path1 = await c.files.exportFile(f.id, out.path);
      final path2 = await c.files.exportFile(f.id, out.path);
      expect(p.basename(path1), 'logo.png');
      expect(p.basename(path2), 'logo (1).png');
      expect(c.files.list(search: 'logo').single.id, f.id);
    });
  });
}
