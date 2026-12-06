import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../state.dart';
import '../common.dart';

/// Optional synchronization: files (USB, shared folder, messaging), local
/// network, and explicit conflict resolution.
class SyncPage extends StatefulWidget {
  const SyncPage({super.key, required this.state});
  final StudioState state;

  @override
  State<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends State<SyncPage> {
  AnatechDb get db => widget.state.current!;
  LanSyncServer? _server;
  StreamSubscription<SyncReport>? _sub;
  List<String> _addresses = [];

  @override
  void dispose() {
    _sub?.cancel();
    _server?.stop();
    super.dispose();
  }

  String _reportText(SyncReport r) =>
      context.l.syncSummary(
        r.received,
        r.applied,
        r.alreadyKnown,
        r.conflicts,
        r.filesReceived,
        r.sent,
      ) +
      (r.warnings.isEmpty ? '' : '\n${r.warnings.join('\n')}');

  Future<void> _showReport(SyncReport r) async {
    widget.state.touch();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.l.syncReport),
        content: Text(_reportText(r)),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(c.l.ok))],
      ),
    );
  }

  Future<void> _export() async {
    final l = context.l;
    final peers = db.sync.peers();
    String? peer = peers.isEmpty ? null : peers.first.deviceId;
    final pw = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(l.exportChanges),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String?>(
                initialValue: peer,
                decoration: InputDecoration(labelText: l.forDevice),
                items: [
                  DropdownMenuItem(value: null, child: Text(l.allChanges)),
                  for (final x in peers) DropdownMenuItem(value: x.deviceId, child: Text(x.name)),
                ],
                onChanged: (v) => set(() => peer = v),
              ),
              TextField(
                controller: pw,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l.bundlePassword,
                  helperText: l.bundlePasswordHelp,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.export)),
          ],
        ),
      ),
    );
    if (go != true || !mounted) return;
    final dir = p.join(db.path, 'sync', 'outbox');
    final out = await runTask(
      context,
      l.exporting,
      () => db.exportSyncBundle(dir, peerId: peer, password: pw.text.isEmpty ? null : pw.text),
    );
    if (out == null || !mounted) return;
    final saved = await saveCopyAs(out);
    if (mounted) toast(context, saved ? l.saved : l.exportedTo(out));
  }

  Future<void> _import() async {
    final l = context.l;
    final path = await pickInputFile(extensions: const ['afsync']);
    if (path == null || !mounted) return;
    String? pw;
    if (detectPackKind(path) == PackKind.vault) {
      pw = await prompt(context, l.bundlePassword, obscure: true);
      if (pw == null || !mounted) return;
    }
    final r = await runTask(context, l.importing, () => db.importSyncBundle(path, password: pw));
    if (r != null) await _showReport(r);
  }

  Future<void> _startServer() async {
    try {
      final srv = await db.startLanSync();
      final ifs = await NetworkInterface.list(type: InternetAddressType.IPv4);
      _sub = srv.reports.listen(_showReport);
      setState(() {
        _server = srv;
        _addresses = [
          for (final i in ifs)
            for (final a in i.addresses) a.address,
        ];
      });
    } catch (e) {
      if (mounted) await showError(context, e);
    }
  }

  Future<void> _stopServer() async {
    await _sub?.cancel();
    await _server?.stop();
    setState(() => _server = null);
  }

  Future<void> _syncLan() async {
    final l = context.l;
    final host = TextEditingController();
    final port = TextEditingController(text: '47700');
    final code = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.syncWithDevice),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: host,
              decoration: InputDecoration(labelText: l.ipAddress, hintText: '192.168.1.20'),
            ),
            TextField(
              controller: port,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l.port),
            ),
            TextField(
              controller: code,
              decoration: InputDecoration(labelText: l.pairingCode),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.sync)),
        ],
      ),
    );
    if (go != true || !mounted) return;
    final r = await runTask(
      context,
      l.syncing,
      () => db.syncWithLan(host.text.trim(), int.tryParse(port.text) ?? 47700, code.text.trim()),
    );
    if (r != null) await _showReport(r);
  }

  Future<void> _resolve(SyncConflict c) async {
    final l = context.l;
    final choice = await showDialog<Resolution>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(l.resolveConflict),
        content: Text(
          '${c.table} · ${c.field ?? ''}\n'
          '${l.localValue}: ${jsonEncode(c.localValue)}\n'
          '${l.remoteValue}: ${jsonEncode(c.remoteValue)}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(l.cancel)),
          TextButton(
            onPressed: () => Navigator.pop(d, Resolution.custom),
            child: Text(l.otherValue),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, Resolution.keepLocal),
            child: Text(l.keepLocal),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, Resolution.takeRemote),
            child: Text(l.takeRemote),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    Object? custom;
    if (choice == Resolution.custom) {
      final v = await prompt(context, l.otherValue, label: c.field ?? '');
      if (v == null) return;
      custom = v;
    }
    try {
      db.sync.resolve(c.id, choice, customValue: custom);
      widget.state.touch();
    } catch (e) {
      if (mounted) await showError(context, e);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final sync = db.sync;
    final conflicts = sync.conflicts();
    final lanAllowed = widget.state.anatech.entitlements.allows(Feature.lanSync);
    return PageBody(
      children: [
        SectionCard(
          title: l.sync,
          icon: Icons.sync,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.syncHelp),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: sync.enabled,
                title: Text(l.trackChanges),
                subtitle: Text(l.trackChangesHelp),
                onChanged: (v) => setState(() => v ? sync.enable() : sync.disable()),
              ),
              SelectableText('${l.thisDevice}: ${sync.deviceId}'),
            ],
          ),
        ),
        SectionCard(
          title: l.syncByFile,
          icon: Icons.usb,
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: sync.enabled ? _export : null,
                icon: const Icon(Icons.outbox),
                label: Text(l.exportChanges),
              ),
              OutlinedButton.icon(
                onPressed: _import,
                icon: const Icon(Icons.move_to_inbox),
                label: Text(l.importChanges),
              ),
            ],
          ),
        ),
        SectionCard(
          title: l.syncLan,
          icon: Icons.wifi,
          child: !lanAllowed
              ? Text(l.featureNeedsLicense)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_server == null)
                      Wrap(
                        spacing: 12,
                        children: [
                          FilledButton(
                            onPressed: sync.enabled ? _startServer : null,
                            child: Text(l.receiveOnLan),
                          ),
                          OutlinedButton(
                            onPressed: sync.enabled ? _syncLan : null,
                            child: Text(l.syncWithDevice),
                          ),
                        ],
                      )
                    else ...[
                      Text(l.lanListening(_server!.port)),
                      SelectableText('${l.ipAddress}: ${_addresses.join(', ')}'),
                      SelectableText(
                        '${l.pairingCode}: ${_server!.pairingCode}',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      Text(l.lanWarning),
                      TextButton(onPressed: _stopServer, child: Text(l.stop)),
                    ],
                  ],
                ),
        ),
        SectionCard(
          title: l.devices,
          icon: Icons.devices,
          child: Column(
            children: [
              if (sync.peers().isEmpty) Text(l.noPeers),
              for (final x in sync.peers())
                ListTile(
                  dense: true,
                  title: Text(x.name),
                  subtitle: Text('${x.deviceId}\n${l.lastSync(x.lastSyncAt ?? '—')}'),
                ),
            ],
          ),
        ),
        SectionCard(
          title: l.conflicts(conflicts.length),
          icon: Icons.call_split,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.conflictsHelp),
              for (final c in conflicts)
                ListTile(
                  leading: const Icon(Icons.warning_amber),
                  title: Text('${c.table}${c.field == null ? '' : '.${c.field}'} · ${c.kind.name}'),
                  subtitle: Text(
                    '${l.localValue}: ${jsonEncode(c.localValue)}\n'
                    '${l.remoteValue}: ${jsonEncode(c.remoteValue)}',
                  ),
                  isThreeLine: true,
                  trailing: FilledButton.tonal(
                    onPressed: () => _resolve(c),
                    child: Text(l.resolve),
                  ),
                ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () async {
              if (!await confirm(context, l.compactLog, l.compactLogHelp)) return;
              try {
                final n = sync.compact();
                if (context.mounted) toast(context, l.compacted(n));
              } catch (e) {
                if (context.mounted) await showError(context, e);
              }
            },
            child: Text(l.compactLog),
          ),
        ),
      ],
    );
  }
}
