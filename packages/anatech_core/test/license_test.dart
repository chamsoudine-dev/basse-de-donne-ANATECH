import 'package:anatech_core/anatech_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late List<int> pub;
  late List<int> priv;
  setUpAll(() async {
    final kp = await LicenseIssuer.generateKeyPair();
    pub = kp.publicKey;
    priv = kp.privateKey;
  });

  test('valid business license unlocks business features', () async {
    final l = await LicenseIssuer.sign(
      LicenseIssuer.draft(
        licenseId: 'L-1',
        edition: Edition.business,
        licensee: 'Boutique Faso',
        validity: const Duration(days: 365),
      ),
      priv,
    );
    final decoded = License.decode(l.encode());
    final e = await LicenseVerifier(pub).evaluate(decoded, deviceId: 'd1');
    expect(e.status, LicenseStatus.valid);
    expect(e.allows(Feature.lanSync), isTrue);
    expect(e.allows(Feature.sdkRedistribution), isFalse);
  });

  test('tampered license is rejected (falls back to community)', () async {
    final l = await LicenseIssuer.sign(
      LicenseIssuer.draft(licenseId: 'L-2', edition: Edition.community, licensee: 'X'),
      priv,
    );
    final forged = License.decode(l.encode().replaceFirst('"community"', '"business"'));
    final e = await LicenseVerifier(pub).evaluate(forged, deviceId: 'd1');
    expect(e.status, LicenseStatus.invalidSignature);
    expect(e.edition, Edition.community);
    expect(() => e.require(Feature.lanSync), throwsCode(AnatechErrorCode.licenseRequired));
  });

  test('license signed by another key is rejected', () async {
    final other = await LicenseIssuer.generateKeyPair();
    final l = await LicenseIssuer.sign(
      LicenseIssuer.draft(licenseId: 'L-3', edition: Edition.business, licensee: 'X'),
      other.privateKey,
    );
    expect(
      (await LicenseVerifier(pub).evaluate(l, deviceId: 'd')).status,
      LicenseStatus.invalidSignature,
    );
  });

  test('expired license: premium off, data access unaffected', () async {
    final l = await LicenseIssuer.sign(
      LicenseIssuer.draft(
        licenseId: 'L-4',
        edition: Edition.business,
        licensee: 'X',
        validity: const Duration(days: 30),
      ),
      priv,
    );
    final e = await LicenseVerifier(
      pub,
    ).evaluate(l, deviceId: 'd', now: DateTime.now().add(const Duration(days: 31)));
    expect(e.status, LicenseStatus.expired);
    expect(e.allows(Feature.autoBackup), isFalse);
    // Data operations do not consult entitlements at all.
    final c = newContainer();
    createShopSchema(c.db);
    c.db.insert('customers', {'name': 'still works'});
    expect(c.db.count('customers'), 1);
  });

  test('device-bound license', () async {
    final l = await LicenseIssuer.sign(
      LicenseIssuer.draft(
        licenseId: 'L-5',
        edition: Edition.developer,
        licensee: 'Dev',
        deviceIds: ['dev-ok'],
      ),
      priv,
    );
    expect(
      (await LicenseVerifier(pub).evaluate(l, deviceId: 'dev-ok')).status,
      LicenseStatus.valid,
    );
    expect(
      (await LicenseVerifier(pub).evaluate(l, deviceId: 'dev-other')).status,
      LicenseStatus.wrongDevice,
    );
  });

  test('garbage license text is a format error', () {
    expect(() => License.decode('{"hello":1}'), throwsCode(AnatechErrorCode.formatError));
  });
}
