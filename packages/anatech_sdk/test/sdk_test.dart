import 'dart:io';

import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

Directory _tmp() {
  final d = Directory.systemTemp.createTempSync('anatech_sdk_');
  addTearDown(() => d.deleteSync(recursive: true));
  return d;
}

Matcher _code(AnatechErrorCode c) =>
    throwsA(isA<AnatechException>().having((e) => e.code, 'code', c));

void main() {
  late Directory dir;
  late Anatech anatech;

  setUp(() async {
    dir = _tmp();
    anatech = await Anatech.initialize(AnatechConfig(dataDirectory: p.join(dir.path, 'app')));
    addTearDown(anatech.closeAll);
  });

  test('device identity is stable across restarts', () async {
    final again = await Anatech.initialize(AnatechConfig(dataDirectory: p.join(dir.path, 'app')));
    expect(again.deviceId, anatech.deviceId);
  });

  test('create, use, close, reopen from recent list', () async {
    final db = await anatech.createDatabase('Boutique Kaya');
    await db.createTable(
      TableDef('clients', columns: const [ColumnDef('nom', FieldType.text, required: true)]),
    );
    final c = await db.insert('clients', {'nom': 'Awa'});
    final changes = <Set<String>>[];
    final sub = db.changes.listen(changes.add);
    await db.update('clients', c.id, {'nom': 'Awa T.'});
    await Future<void>.delayed(Duration.zero);
    expect(changes.single, {'clients'});
    await sub.cancel();
    await db.close();
    final recent = anatech.recentDatabases().single;
    expect(recent.name, 'Boutique Kaya');
    final again = await anatech.openDatabase(recent.path);
    expect((await again.get('clients', c.id))!['nom'], 'Awa T.');
  });

  test('access control: login required, permissions enforced, audit actor', () async {
    final db = await anatech.createDatabase('RH');
    await db.createTable(TableDef('employes', columns: const [ColumnDef('nom', FieldType.text)]));
    await db.access.addUser('admin', 'admin-pass-1', 'admin');
    await db.access.addUser('lecteur', 'lecteur-pass', 'viewer');
    expect(() => db.insert('employes', {'nom': 'x'}), _code(AnatechErrorCode.permissionDenied));
    await expectLater(db.login('lecteur', 'wrong-pass'), throwsA(isA<AnatechException>()));
    await db.login('lecteur', 'lecteur-pass');
    expect(await db.count('employes'), 0);
    expect(() => db.insert('employes', {'nom': 'x'}), _code(AnatechErrorCode.permissionDenied));
    await db.login('admin', 'admin-pass-1');
    await db.insert('employes', {'nom': 'x'});
    final log = await db.auditLog(limit: 5);
    expect(log.any((e) => e.action == 'auth.login.failed' && e.target == 'lecteur'), isTrue);
    final users = db.access.users();
    expect(users.every((u) => u.passwordHash.startsWith('pbkdf2-sha256\$')), isTrue);
    expect(users.any((u) => u.passwordHash.contains('admin-pass-1')), isFalse);
  });

  test('custom role with per-table grants', () async {
    final db = await anatech.createDatabase('Shop');
    await db.createTable(TableDef('ventes', columns: const [ColumnDef('m', FieldType.integer)]));
    await db.createTable(TableDef('salaires', columns: const [ColumnDef('m', FieldType.integer)]));
    db.access.saveRole(
      const Role('caissier', {
        'ventes': {Permission.read, Permission.insert},
      }),
    );
    await db.access.addUser('kassim', 'caisse-2024', 'caissier');
    await db.login('kassim', 'caisse-2024');
    await db.insert('ventes', {'m': 5});
    expect(() => db.query('salaires'), _code(AnatechErrorCode.permissionDenied));
  });

  test('community edition: 3 open databases max; premium features gated; data never', () async {
    final a = await anatech.createDatabase('A');
    await anatech.createDatabase('B');
    await anatech.createDatabase('C');
    await expectLater(
      anatech.createDatabase('D'),
      throwsA(
        isA<AnatechException>().having((e) => e.code, 'code', AnatechErrorCode.licenseRequired),
      ),
    );
    await expectLater(
      a.setBackupPolicy(const BackupPolicy(enabled: true)),
      throwsA(isA<AnatechException>()),
    );
    // Manual backup + export always work without license.
    await a.createTable(TableDef('t', columns: const [ColumnDef('x', FieldType.text)]));
    await a.insert('t', {'x': 'y'});
    final b = await a.backup(p.join(dir.path, 'bk'));
    expect(b.verified, isTrue);
    final e = await a.exportTable('t', p.join(dir.path, 't.csv'), ExportFormat.csv);
    expect(e.rows, 1);
  });

  test('licensed business edition unlocks LAN sync and automatic backups', () async {
    final kp = await LicenseIssuer.generateKeyPair();
    final app = await Anatech.initialize(
      AnatechConfig(dataDirectory: p.join(dir.path, 'licensed'), licensePublicKey: kp.publicKey),
    );
    addTearDown(app.closeAll);
    final lic = await LicenseIssuer.sign(
      LicenseIssuer.draft(licenseId: 'B-1', edition: Edition.business, licensee: 'SARL'),
      kp.privateKey,
    );
    final e = await app.installLicense(lic.encode());
    expect(e.edition, Edition.business);
    final db = await app.createDatabase('X');
    await db.setBackupPolicy(BackupPolicy(enabled: true, directory: p.join(dir.path, 'auto')));
    expect(await db.runScheduledBackup(), isNotNull);
    // Forged license refused, previous one kept.
    await expectLater(
      app.installLicense(lic.encode().replaceFirst('SARL', 'Pirate')),
      throwsA(isA<AnatechException>()),
    );
    expect(app.entitlements.edition, Edition.business);
  });

  test('backup verify + restore run in background isolates', () async {
    final db = await anatech.createDatabase('Immo');
    await db.createTable(TableDef('biens', columns: const [ColumnDef('adresse', FieldType.text)]));
    await db.insert('biens', {'adresse': 'Ouaga 2000'});
    final b = await db.backup(
      p.join(dir.path, 'bk'),
      options: const BackupOptions(password: 'pw-123'),
    );
    expect((await anatech.verifyBackup(b.path, password: 'pw-123')).ok, isTrue);
    final info = await anatech.readBackupInfo(b.path, password: 'pw-123');
    expect(info.rows, 1);
    final restored = await anatech.restoreBackup(
      b.path,
      p.join(dir.path, 'restored', 'Immo'),
      password: 'pw-123',
    );
    final r = await anatech.openDatabase(restored);
    expect(await r.count('biens'), 1);
  });

  test('encryption change through the SDK returns a reopened handle', () async {
    final db = await anatech.createDatabase('Secret');
    await db.createTable(TableDef('t', columns: const [ColumnDef('x', FieldType.text)]));
    await db.insert('t', {'x': 'y'});
    final reopened = await db.changeEncryptionKey(null, 'k-1');
    expect(db.isClosed, isTrue);
    expect(await reopened.count('t'), 1);
    await reopened.close();
    await expectLater(anatech.openDatabase(reopened.path), throwsA(isA<AnatechException>()));
    final ok = await anatech.openDatabase(reopened.path, encryptionKey: 'k-1');
    expect(ok.container.manifest.encrypted, isTrue);
  });
}
