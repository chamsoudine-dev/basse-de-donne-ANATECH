import 'dart:io';
import 'dart:typed_data';

import 'package:anatech_core/anatech_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late Directory work;
  late AfdbContainer c;
  late Record customer;
  late ManagedFile file;

  setUp(() async {
    work = tempDir();
    c = AfdbContainer.create(p.join(work.path, 'SHOP'), name: 'SHOP', deviceId: deviceA);
    addTearDown(c.close);
    createShopSchema(c.db);
    customer = c.db.insert('customers', {'name': 'Fatou'});
    for (var i = 0; i < 100; i++) {
      c.db.insert('products', {'sku': 'P$i', 'label': 'Produit $i', 'price': '$i.25'});
    }
    final src = p.join(work.path, 'scan.pdf');
    File(src).writeAsBytesSync([0x25, 0x50, 0x44, 0x46, ...List.generate(300000, (i) => i % 251)]);
    file = await c.files.importFile(src);
    c.files.link(file.id, 'customers', customer.id);
  });

  test('zip backup -> verify -> restore to another location', () {
    final res = BackupEngine.createBackup(c, p.join(work.path, 'bk'));
    expect(res.verified, isTrue);
    expect(res.path.endsWith('.afdbpack'), isTrue);
    expect(BackupEngine.history(c).single.path, res.path);
    expect(res.info.rows, 101);

    final v = BackupEngine.verifyPack(res.path);
    expect(v.ok, isTrue, reason: v.problems.join());
    final restored = BackupEngine.restore(res.path, p.join(work.path, 'restored', 'SHOP'));
    final r = AfdbContainer.open(restored, deviceId: deviceB);
    expect(r.db.count('products'), 100);
    expect(r.db.get('customers', customer.id)!['name'], 'Fatou');
    final f = r.files.filesOf('customers', customer.id).single;
    expect(File(r.files.absolutePath(f)).lengthSync(), file.size);
    r.close();
  });

  test('backup taken while writes are in progress is consistent (WAL)', () {
    c.db.transaction(() {
      for (var i = 0; i < 50; i++) {
        c.db.insert('customers', {'name': 'w$i'});
      }
    });
    final res = BackupEngine.createBackup(c, p.join(work.path, 'bk'));
    c.db.insert('customers', {'name': 'after backup'});
    final restored = BackupEngine.restore(res.path, p.join(work.path, 'r2'));
    final r = AfdbContainer.open(restored, deviceId: deviceB);
    expect(r.db.count('customers'), 51);
    r.close();
  });

  test('password-protected pack: unreadable without password', () {
    final res = BackupEngine.createBackup(
      c,
      p.join(work.path, 'bk'),
      options: const BackupOptions(password: 'S3cure!'),
    );
    expect(res.encrypted, isTrue);
    final bytes = File(res.path).readAsBytesSync();
    expect(String.fromCharCodes(bytes.take(2)), isNot('PK'));
    expect(String.fromCharCodes(bytes.take(15)), isNot('SQLite format 3'));
    expect(() => BackupEngine.verifyPack(res.path), throwsCode(AnatechErrorCode.wrongKey));
    expect(
      () => BackupEngine.verifyPack(res.path, password: 'bad'),
      throwsCode(AnatechErrorCode.wrongKey),
    );
    expect(BackupEngine.verifyPack(res.path, password: 'S3cure!').ok, isTrue);
    final restored = BackupEngine.restore(res.path, p.join(work.path, 'r3'), password: 'S3cure!');
    final r = AfdbContainer.open(restored, deviceId: deviceB);
    expect(r.db.count('products'), 100);
    r.close();
  });

  test('encrypted container backup needs the container key to restore', () {
    final d = tempDir();
    final e = AfdbContainer.create(
      p.join(d.path, 'ENC'),
      name: 'ENC',
      deviceId: deviceA,
      encryptionKey: 'ckey',
    );
    createShopSchema(e.db);
    e.db.insert('customers', {'name': 'Secret'});
    final res = BackupEngine.createBackup(e, p.join(d.path, 'bk'));
    e.close();
    expect(
      () => BackupEngine.restore(res.path, p.join(d.path, 'R')),
      throwsCode(AnatechErrorCode.wrongKey),
    );
    expect(
      () => BackupEngine.restore(res.path, p.join(d.path, 'R'), encryptionKey: 'nope'),
      throwsCode(AnatechErrorCode.wrongKey),
    );
    expect(
      Directory(p.join(d.path, 'R.afdb')).existsSync(),
      isFalse,
      reason: 'failed restore leaves nothing behind',
    );
    final ok = BackupEngine.restore(res.path, p.join(d.path, 'R'), encryptionKey: 'ckey');
    final r = AfdbContainer.open(ok, deviceId: deviceB, encryptionKey: 'ckey');
    expect(r.db.count('customers'), 1);
    r.close();
  });

  test('corrupted pack is detected and restore refuses it', () {
    final res = BackupEngine.createBackup(c, p.join(work.path, 'bk'));
    final bytes = File(res.path).readAsBytesSync();
    final damaged = Uint8List.fromList(bytes);
    // Flip bytes in the middle (inside stored media data).
    for (var i = bytes.length ~/ 2; i < bytes.length ~/ 2 + 64; i++) {
      damaged[i] ^= 0xFF;
    }
    final bad = p.join(work.path, 'bad.afdbpack');
    File(bad).writeAsBytesSync(damaged);
    expect(BackupEngine.verifyPack(bad).ok, isFalse);
    expect(
      () => BackupEngine.restore(bad, p.join(work.path, 'X')),
      throwsA(isA<AnatechException>()),
    );
    expect(Directory(p.join(work.path, 'X.afdb')).existsSync(), isFalse);
    // Truncated file.
    final trunc = p.join(work.path, 'trunc.afdbpack');
    File(trunc).writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 3));
    expect(BackupEngine.verifyPack(trunc).ok, isFalse);
  });

  test('restore over an existing container keeps the old one aside', () {
    final res = BackupEngine.createBackup(c, p.join(work.path, 'bk'));
    final d = tempDir();
    final existing = AfdbContainer.create(p.join(d.path, 'T'), name: 'T', deviceId: deviceA);
    existing.close();
    expect(
      () => BackupEngine.restore(res.path, existing.path),
      throwsCode(AnatechErrorCode.alreadyExists),
    );
    BackupEngine.restore(res.path, existing.path, replaceExisting: true);
    final kept = d.listSync().map((e) => p.basename(e.path)).toList();
    expect(kept.any((n) => n.startsWith('T.afdb.before-restore-')), isTrue);
    expect(AfdbContainer.inspect(existing.path).manifest.name, 'SHOP');
  });

  test('backup without media; restored container reports missing files', () async {
    final res = BackupEngine.createBackup(
      c,
      p.join(work.path, 'bk'),
      options: const BackupOptions(includeMedia: false),
    );
    final restored = BackupEngine.restore(res.path, p.join(work.path, 'nm'));
    final r = AfdbContainer.open(restored, deviceId: deviceB);
    expect((await r.files.verify()).missing, hasLength(1));
    r.close();
  });

  test('automatic policy: due detection and retention', () {
    BackupEngine.setPolicy(
      c,
      BackupPolicy(enabled: true, intervalHours: 24, keep: 2, directory: p.join(work.path, 'auto')),
    );
    final t0 = DateTime.now().toUtc();
    expect(BackupEngine.runIfDue(c, now: t0), isNotNull);
    expect(BackupEngine.runIfDue(c, now: t0.add(const Duration(hours: 1))), isNull);
    for (var i = 1; i <= 3; i++) {
      expect(BackupEngine.runIfDue(c, now: t0.add(Duration(days: 365 * i))), isNotNull);
    }
    final h = BackupEngine.history(c);
    expect(h.length, 2);
    expect(h.every((b) => b.exists), isTrue);
  });

  test('async backup (isolate) produces a verified, restorable pack', () async {
    final res = await BackupEngine.createBackupAsync(
      c,
      p.join(work.path, 'bka'),
      options: const BackupOptions(password: 'pw'),
    );
    expect(res.verified, isTrue);
    expect(BackupEngine.verifyPack(res.path, password: 'pw').ok, isTrue);
    expect(BackupEngine.history(c).single.encrypted, isTrue);
  });
}
