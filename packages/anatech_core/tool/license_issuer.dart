// Offline license issuer for AFRICA DIGITAL FACTORY. Run on a trusted
// machine only. The private key must NEVER be committed, shipped in an app,
// or sent by e-mail. See docs/LICENSING.md.
//
//   dart run tool/license_issuer.dart genkey <directory-outside-the-repo>
//   dart run tool/license_issuer.dart sign --key <private.key> --id <ID>
//        --edition developer|business --licensee "<name>"
//        [--days 365] [--devices 1] [--device <deviceId>]... --out <file.json>
//   dart run tool/license_issuer.dart verify --pub <public.b64> <file.json> [--device <id>]
import 'dart:convert';
import 'dart:io';

import 'package:anatech_core/anatech_core.dart';
import 'package:path/path.dart' as p;

Never _usage([String? msg]) {
  if (msg != null) stderr.writeln('Error: $msg\n');
  stderr.writeln(
    'Usage:\n'
    '  genkey <directory>\n'
    '  sign --key <private.key> --id <ID> --edition developer|business --licensee <name> '
    '[--days N] [--devices N] [--device ID]... --out <file>\n'
    '  verify --pub <public.b64> <license file> [--device ID]',
  );
  exit(64);
}

Future<void> main(List<String> args) async {
  if (args.isEmpty) _usage();
  final opts = <String, List<String>>{};
  final positional = <String>[];
  for (var i = 1; i < args.length; i++) {
    if (args[i].startsWith('--')) {
      if (i + 1 >= args.length) _usage('missing value for ${args[i]}');
      opts.putIfAbsent(args[i].substring(2), () => []).add(args[++i]);
    } else {
      positional.add(args[i]);
    }
  }
  String? one(String k) => opts[k]?.last;

  switch (args.first) {
    case 'genkey':
      if (positional.isEmpty) _usage('directory required');
      final dir = Directory(positional.first);
      if (_insideGitRepo(dir.absolute.path)) {
        _usage('refusing to write a private key inside a git repository');
      }
      dir.createSync(recursive: true);
      final priv = File(p.join(dir.path, 'anatech_license_private.key'));
      if (priv.existsSync()) _usage('${priv.path} already exists (not overwritten)');
      final kp = await LicenseIssuer.generateKeyPair();
      priv.writeAsStringSync(base64Encode(kp.privateKey));
      if (!Platform.isWindows) Process.runSync('chmod', ['600', priv.path]);
      final pub = base64Encode(kp.publicKey);
      File(p.join(dir.path, 'anatech_license_public.b64')).writeAsStringSync(pub);
      stdout.writeln('Private key: ${priv.path} (keep offline, make an encrypted copy)');
      stdout.writeln('Public key (build with --dart-define=ANATECH_LICENSE_PUBLIC_KEY=...):\n$pub');
    case 'sign':
      final keyPath = one('key') ?? _usage('--key required');
      final edition =
          Edition.values.where((e) => e.name == one('edition')).firstOrNull ??
          _usage('--edition developer|business required');
      if (edition == Edition.community) _usage('community needs no license');
      final out = one('out') ?? _usage('--out required');
      final days = int.tryParse(one('days') ?? '');
      final draft = LicenseIssuer.draft(
        licenseId: one('id') ?? _usage('--id required'),
        edition: edition,
        licensee: one('licensee') ?? _usage('--licensee required'),
        validity: days == null ? null : Duration(days: days),
        maxDevices: int.tryParse(one('devices') ?? '1') ?? 1,
        deviceIds: opts['device'] ?? const [],
      );
      final key = base64Decode(File(keyPath).readAsStringSync().trim());
      final lic = await LicenseIssuer.sign(draft, key);
      File(out).writeAsStringSync(lic.encode());
      stdout.writeln('License ${lic.licenseId} (${lic.edition.name}) written to $out');
    case 'verify':
      final pub = base64Decode(
        File(one('pub') ?? _usage('--pub required')).readAsStringSync().trim(),
      );
      if (positional.isEmpty) _usage('license file required');
      final lic = License.decode(File(positional.first).readAsStringSync());
      final e = await LicenseVerifier(pub).evaluate(lic, deviceId: one('device') ?? '');
      stdout.writeln(
        'status: ${e.status.name}, edition: ${e.edition.name}, '
        'features: ${e.features.map((f) => f.name).join(', ')}',
      );
      exit(e.status == LicenseStatus.valid ? 0 : 1);
    default:
      _usage();
  }
}

bool _insideGitRepo(String path) {
  var d = Directory(p.normalize(path));
  while (true) {
    if (Directory(p.join(d.path, '.git')).existsSync()) return true;
    final parent = d.parent;
    if (parent.path == d.path) return false;
    d = parent;
  }
}
