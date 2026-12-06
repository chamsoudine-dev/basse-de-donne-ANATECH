import 'dart:io';

import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:material_ui/material_ui.dart';

import '../../state.dart';
import '../common.dart';

/// License status and installation. Whatever the license state, data stays
/// readable, exportable and recoverable.
class LicensePageView extends StatefulWidget {
  const LicensePageView({super.key, required this.state});
  final StudioState state;

  @override
  State<LicensePageView> createState() => _LicensePageViewState();
}

class _LicensePageViewState extends State<LicensePageView> {
  Anatech get a => widget.state.anatech;

  Future<void> _install() async {
    final l = context.l;
    final path = await pickInputFile(extensions: const ['json', 'lic', 'txt']);
    if (path == null || !mounted) return;
    try {
      final e = await a.installLicense(await File(path).readAsString());
      if (mounted) toast(context, l.licenseInstalled(l.editionName(e.edition.name)));
    } catch (e) {
      if (mounted) await showError(context, e);
    }
    setState(() {});
  }

  String _feature(Feature f) {
    final l = context.l;
    return switch (f) {
      Feature.autoBackup => l.featAutoBackup,
      Feature.lanSync => l.featLanSync,
      Feature.multiDeviceSync => l.featMultiDevice,
      Feature.sdkRedistribution => l.featSdk,
      Feature.unlimitedContainers => l.featUnlimited,
      Feature.auditExport => l.featAudit,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final e = a.entitlements;
    final lic = e.license;
    return Scaffold(
      appBar: AppBar(title: Text(l.license)),
      body: PageBody(
        children: [
          SectionCard(
            title: l.editionName(e.edition.name),
            icon: Icons.workspace_premium_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${l.status}: ${e.status.name}'),
                if (lic != null) ...[
                  Text('${l.licensee}: ${lic.licensee}'),
                  Text('${l.licenseId}: ${lic.licenseId}'),
                  Text('${l.expires}: ${lic.expiresAt ?? l.never}'),
                  Text('${l.maxDevices}: ${lic.maxDevices}'),
                ],
                const SizedBox(height: 8),
                Text(l.features),
                for (final f in Feature.values)
                  Row(
                    children: [
                      Icon(e.allows(f) ? Icons.check : Icons.remove, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_feature(f))),
                    ],
                  ),
                const SizedBox(height: 8),
                Text(l.dataNeverLocked, style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          SectionCard(
            title: l.manageLicense,
            icon: Icons.key_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!widget.state.licenseVerificationAvailable) Text(l.noVerificationKey),
                SelectableText('${l.deviceId}: ${a.deviceId}'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  children: [
                    FilledButton(
                      onPressed: widget.state.licenseVerificationAvailable ? _install : null,
                      child: Text(l.installLicense),
                    ),
                    if (lic != null)
                      OutlinedButton(
                        onPressed: () async {
                          if (await confirm(context, l.removeLicense, l.removeLicenseHelp)) {
                            a.removeLicense();
                            setState(() {});
                          }
                        },
                        child: Text(l.removeLicense),
                      ),
                    TextButton(
                      onPressed: () => showLicensePage(
                        context: context,
                        applicationName: 'ANATECH Studio',
                        applicationLegalese: '© 2026 AFRICA DIGITAL FACTORY',
                      ),
                      child: Text(l.thirdPartyLicenses),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
