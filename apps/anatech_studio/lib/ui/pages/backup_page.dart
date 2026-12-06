import 'dart:io';

import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../state.dart';
import '../common.dart';

class BackupPage extends StatefulWidget {
  const BackupPage({super.key, required this.state});
  final StudioState state;

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  AnatechDb get db => widget.state.current!;
  StudioState get s => widget.state;
  bool _media = true;
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  final _note = TextEditingController();
  String? _dest;

  String get _defaultDest => p.join(db.path, 'backups');

  Future<void> _backup() async {
    final l = context.l;
    if (_pw.text.isNotEmpty && _pw.text != _pw2.text) return toast(context, l.passwordsDiffer);
    if (_pw.text.isNotEmpty && _pw.text.length < 8) return toast(context, l.passwordTooShort);
    final r = await runTask(
      context,
      l.backingUp,
      () => db.backup(
        _dest ?? _defaultDest,
        options: BackupOptions(
          includeMedia: _media,
          password: _pw.text.isEmpty ? null : _pw.text,
          note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        ),
      ),
    );
    if (r == null || !mounted) return;
    _pw.clear();
    _pw2.clear();
    s.notify(NoticeLevel.success, l.backupCreated(r.path));
    setState(() {});
    if (_dest == null &&
        await confirm(
          context,
          l.backupCreatedTitle,
          l.copyBackupAdvice,
          confirmLabel: l.saveCopy,
        )) {
      await saveCopyAs(r.path);
    }
  }

  Future<void> _verify(String path, bool encrypted) async {
    final l = context.l;
    String? pw;
    if (encrypted) {
      pw = await prompt(context, l.backupPassword, obscure: true);
      if (pw == null || !mounted) return;
    }
    final v = await runTask(context, l.verifying, () => s.anatech.verifyBackup(path, password: pw));
    if (v == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        icon: Icon(v.ok ? Icons.verified : Icons.gpp_bad),
        title: Text(v.ok ? l.backupValid : l.backupInvalid),
        content: Text(
          v.ok
              ? l.backupInfo(
                  v.info!.createdAt,
                  v.info!.tables,
                  v.info!.rows,
                  v.info!.entries.length,
                )
              : v.problems.join('\n'),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(l.ok))],
      ),
    );
  }

  Future<void> _restore(String path, bool encrypted) async {
    final l = context.l;
    String? pw;
    if (encrypted) {
      pw = await prompt(context, l.backupPassword, obscure: true);
      if (pw == null || !mounted) return;
    }
    final name = await prompt(
      context,
      l.restoreAs,
      label: l.databaseName,
      initial: '${db.name} ${DateTime.now().toIso8601String().substring(0, 10)}',
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final target = p.join(
      s.databasesDirectory,
      name.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '_'),
    );
    final out = await runTask(
      context,
      l.restoring,
      () => s.anatech.restoreBackup(path, target, password: pw),
    );
    if (out != null && mounted) {
      s.notify(NoticeLevel.success, l.restoredTo(out));
      toast(context, l.restoredTo(out));
    }
  }

  Future<void> _editPolicy(BackupPolicy cur) async {
    final l = context.l;
    var enabled = cur.enabled;
    var hours = cur.intervalHours;
    var keep = cur.keep;
    var media = cur.includeMedia;
    var dir = cur.directory;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(l.autoBackup),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                value: enabled,
                title: Text(l.enabled),
                onChanged: (v) => set(() => enabled = v),
              ),
              DropdownButtonFormField<int>(
                initialValue: hours,
                decoration: InputDecoration(labelText: l.interval),
                items: [
                  for (final h in const [1, 6, 12, 24, 48, 168])
                    DropdownMenuItem(value: h, child: Text(l.everyHours(h))),
                ],
                onChanged: (v) => set(() => hours = v!),
              ),
              DropdownButtonFormField<int>(
                initialValue: keep,
                decoration: InputDecoration(labelText: l.keepLast),
                items: [
                  for (final k in const [3, 7, 14, 30, 90])
                    DropdownMenuItem(value: k, child: Text('$k')),
                ],
                onChanged: (v) => set(() => keep = v!),
              ),
              SwitchListTile(
                value: media,
                title: Text(l.includeMedia),
                onChanged: (v) => set(() => media = v),
              ),
              ListTile(
                title: Text(l.location),
                subtitle: Text(dir ?? _defaultDest),
                trailing: canPickWritableFolders
                    ? TextButton(
                        onPressed: () async {
                          final d = await pickDirectoryPath();
                          if (d != null) set(() => dir = d);
                        },
                        child: Text(l.change),
                      )
                    : null,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.save)),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await db.setBackupPolicy(
        BackupPolicy(
          enabled: enabled,
          intervalHours: hours,
          keep: keep,
          includeMedia: media,
          directory: dir,
        ),
      );
      await s.runScheduledBackup();
    } catch (e) {
      if (mounted) await showError(context, e);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final policy = db.backupPolicy;
    final autoAllowed = s.anatech.entitlements.allows(Feature.autoBackup);
    return PageBody(
      children: [
        SectionCard(
          title: l.backupNow,
          icon: Icons.backup_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.backupHelp),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _media,
                title: Text(l.includeMedia),
                onChanged: (v) => setState(() => _media = v),
              ),
              TextField(
                controller: _pw,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l.backupPasswordOptional,
                  helperText: l.backupPasswordHelp,
                ),
              ),
              TextField(
                controller: _pw2,
                obscureText: true,
                decoration: InputDecoration(labelText: l.confirmPassword),
              ),
              TextField(
                controller: _note,
                decoration: InputDecoration(labelText: l.note),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.location),
                subtitle: Text(_dest ?? '$_defaultDest\n${l.insideContainerWarning}'),
                trailing: canPickWritableFolders
                    ? TextButton(
                        onPressed: () async {
                          final d = await pickDirectoryPath();
                          if (d != null) setState(() => _dest = d);
                        },
                        child: Text(l.change),
                      )
                    : null,
              ),
              FilledButton.icon(
                key: const Key('backup.create'),
                onPressed: _backup,
                icon: const Icon(Icons.save_alt),
                label: Text(l.createBackup),
              ),
            ],
          ),
        ),
        SectionCard(
          title: l.autoBackup,
          icon: Icons.schedule,
          trailing: TextButton(
            onPressed: autoAllowed ? () => _editPolicy(policy) : null,
            child: Text(l.configure),
          ),
          child: Text(
            autoAllowed
                ? (policy.enabled ? l.autoBackupEvery(policy.intervalHours) : l.autoBackupOff)
                : l.featureNeedsLicense,
          ),
        ),
        SectionCard(
          title: l.history,
          icon: Icons.history,
          child: FutureBuilder<List<BackupRecord>>(
            future: db.backupHistory(),
            builder: (c, snap) {
              final h = snap.data;
              if (h == null) return const LinearProgressIndicator();
              if (h.isEmpty) return Text(l.noBackupYet);
              return Column(
                children: [
                  for (final b in h)
                    ListTile(
                      leading: Icon(b.encrypted ? Icons.lock : Icons.inventory_2_outlined),
                      title: Text('${b.createdAt}${b.note == null ? '' : ' · ${b.note}'}'),
                      subtitle: Text(
                        '${formatBytes(b.size)} · ${b.verified ? l.verified : l.notVerified}'
                        '${b.includeMedia ? '' : ' · ${l.withoutMedia}'}'
                        '${File(b.path).existsSync() ? '' : ' · ${l.fileMissing}'}\n${b.path}',
                      ),
                      isThreeLine: true,
                      trailing: PopupMenuButton<String>(
                        enabled: File(b.path).existsSync(),
                        onSelected: (v) async {
                          switch (v) {
                            case 'verify':
                              await _verify(b.path, b.encrypted);
                            case 'copy':
                              await saveCopyAs(b.path);
                            case 'restore':
                              await _restore(b.path, b.encrypted);
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(value: 'verify', child: Text(l.verify)),
                          PopupMenuItem(value: 'copy', child: Text(l.saveCopy)),
                          PopupMenuItem(value: 'restore', child: Text(l.restoreAsNew)),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
