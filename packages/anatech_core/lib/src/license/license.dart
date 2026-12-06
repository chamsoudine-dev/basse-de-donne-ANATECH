import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../engine/types.dart';
import '../errors.dart';

enum Edition { community, developer, business }

/// Features that a license may unlock.
///
/// Data ownership guarantee: reading, editing, exporting, backing up and
/// restoring data are NOT features. They are always available, whatever the
/// license state (expired, revoked, missing). See LICENSE_POLICY in docs.
enum Feature {
  /// Scheduled automatic backups.
  autoBackup,

  /// Local-network synchronisation server/client.
  lanSync,

  /// Synchronisation with more than one other device.
  multiDeviceSync,

  /// Commercial redistribution of the SDK inside third-party applications.
  sdkRedistribution,

  /// More than [Entitlements.communityContainerLimit] open containers.
  unlimitedContainers,

  /// Export of the signed audit log for compliance.
  auditExport,
}

const _editionFeatures = <Edition, Set<Feature>>{
  Edition.community: {},
  Edition.developer: {
    Feature.sdkRedistribution,
    Feature.unlimitedContainers,
    Feature.autoBackup,
  },
  Edition.business: {
    Feature.autoBackup,
    Feature.lanSync,
    Feature.multiDeviceSync,
    Feature.unlimitedContainers,
    Feature.auditExport,
  },
};

class License {
  License({
    required this.licenseId,
    required this.edition,
    required this.licensee,
    required this.issuedAt,
    this.expiresAt,
    this.maxDevices = 1,
    this.deviceIds = const [],
    this.extraFeatures = const [],
    this.signature = '',
  });

  final String licenseId;
  final Edition edition;
  final String licensee;
  final String issuedAt;

  /// Null = perpetual.
  final String? expiresAt;
  final int maxDevices;

  /// When non-empty, the license is bound to these device ids.
  final List<String> deviceIds;
  final List<Feature> extraFeatures;
  final String signature;

  static const product = 'ANATECH DATABASE';

  /// Canonical bytes covered by the signature (stable key order).
  List<int> payload() => utf8.encode(jsonEncode({
        'product': product,
        'licenseId': licenseId,
        'edition': edition.name,
        'licensee': licensee,
        'issuedAt': issuedAt,
        'expiresAt': expiresAt,
        'maxDevices': maxDevices,
        'deviceIds': deviceIds,
        'extraFeatures': [for (final f in extraFeatures) f.name],
      }));

  License withSignature(String sig) => License(
      licenseId: licenseId,
      edition: edition,
      licensee: licensee,
      issuedAt: issuedAt,
      expiresAt: expiresAt,
      maxDevices: maxDevices,
      deviceIds: deviceIds,
      extraFeatures: extraFeatures,
      signature: sig);

  Map<String, Object?> toJson() => {
        'product': product,
        'licenseId': licenseId,
        'edition': edition.name,
        'licensee': licensee,
        'issuedAt': issuedAt,
        'expiresAt': expiresAt,
        'maxDevices': maxDevices,
        'deviceIds': deviceIds,
        'extraFeatures': [for (final f in extraFeatures) f.name],
        'signature': signature,
      };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory License.decode(String text) {
    try {
      final j = (jsonDecode(text) as Map).cast<String, Object?>();
      if (j['product'] != product) throw const FormatException('product');
      return License(
        licenseId: j['licenseId'] as String,
        edition: Edition.values.byName(j['edition'] as String),
        licensee: j['licensee'] as String,
        issuedAt: j['issuedAt'] as String,
        expiresAt: j['expiresAt'] as String?,
        maxDevices: j['maxDevices'] as int? ?? 1,
        deviceIds: (j['deviceIds'] as List?)?.cast<String>() ?? const [],
        extraFeatures: [
          for (final f in (j['extraFeatures'] as List? ?? const []))
            Feature.values.byName(f as String)
        ],
        signature: j['signature'] as String? ?? '',
      );
    } on Object catch (e) {
      throw AnatechException(
          AnatechErrorCode.formatError, 'Invalid license file', cause: e);
    }
  }
}

enum LicenseStatus { none, valid, expired, invalidSignature, wrongDevice }

/// What the current installation may do.
class Entitlements {
  Entitlements(this.status, this.license, this.edition, this.features);

  final LicenseStatus status;
  final License? license;

  /// Effective edition (community when not valid).
  final Edition edition;
  final Set<Feature> features;

  static const communityContainerLimit = 3;

  static final community =
      Entitlements(LicenseStatus.none, null, Edition.community, const {});

  bool allows(Feature f) => features.contains(f);

  /// Throws [AnatechErrorCode.licenseRequired] when [f] is not allowed.
  void require(Feature f) {
    if (!allows(f)) {
      throw AnatechException(AnatechErrorCode.licenseRequired,
          'This feature (${f.name}) requires an ANATECH license. Your data '
          'remains fully accessible and exportable.',
          details: {'feature': f.name, 'status': status.name});
    }
  }
}

/// Offline verification of Ed25519-signed licenses.
class LicenseVerifier {
  LicenseVerifier(this.publicKey);

  /// Raw 32-byte Ed25519 public key of the issuer. Provided at build time
  /// (never the private key). See docs/LICENSING.md.
  final List<int> publicKey;

  Future<bool> verifySignature(License l) async {
    if (l.signature.isEmpty) return false;
    try {
      return await Ed25519().verify(l.payload(),
          signature: Signature(base64Decode(l.signature),
              publicKey: SimplePublicKey(publicKey, type: KeyPairType.ed25519)));
    } on FormatException {
      return false;
    }
  }

  Future<Entitlements> evaluate(License? l,
      {required String deviceId, DateTime? now}) async {
    if (l == null) return Entitlements.community;
    if (!await verifySignature(l)) {
      return Entitlements(LicenseStatus.invalidSignature, l, Edition.community, const {});
    }
    if (l.deviceIds.isNotEmpty && !l.deviceIds.contains(deviceId)) {
      return Entitlements(LicenseStatus.wrongDevice, l, Edition.community, const {});
    }
    final t = (now ?? DateTime.now()).toUtc();
    if (l.expiresAt != null && t.isAfter(DateTime.parse(l.expiresAt!))) {
      // Expired: premium features stop; data access never does.
      return Entitlements(LicenseStatus.expired, l, Edition.community, const {});
    }
    return Entitlements(LicenseStatus.valid, l, l.edition,
        {..._editionFeatures[l.edition]!, ...l.extraFeatures});
  }
}

/// Issuer side (used by the offline `tools/license_issuer.dart`, never shipped
/// inside the application with a private key).
class LicenseIssuer {
  static Future<({List<int> publicKey, List<int> privateKey})> generateKeyPair() async {
    final kp = await Ed25519().newKeyPair();
    final pub = await kp.extractPublicKey();
    return (publicKey: pub.bytes, privateKey: await kp.extractPrivateKeyBytes());
  }

  static Future<License> sign(License l, List<int> privateKeySeed) async {
    final kp = await Ed25519().newKeyPairFromSeed(privateKeySeed);
    final sig = await Ed25519().sign(l.payload(), keyPair: kp);
    return l.withSignature(base64Encode(sig.bytes));
  }

  static License draft({
    required String licenseId,
    required Edition edition,
    required String licensee,
    Duration? validity,
    int maxDevices = 1,
    List<String> deviceIds = const [],
  }) {
    final now = DateTime.now().toUtc();
    return License(
      licenseId: licenseId,
      edition: edition,
      licensee: licensee,
      issuedAt: formatDateTime(now),
      expiresAt: validity == null ? null : formatDateTime(now.add(validity)),
      maxDevices: maxDevices,
      deviceIds: deviceIds,
    );
  }
}
