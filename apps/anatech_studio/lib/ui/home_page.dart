import 'dart:io';

import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../state.dart';
import 'common.dart';
import 'database_shell.dart';
import 'pages/help_page.dart';
import 'pages/license_page.dart';
import 'pages/settings_page.dart';

/// Home: logo, databases (recent + found in the storage folder), create,
/// open, restore, storage and notifications.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.state});
  final StudioState state;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  StudioState get s => widget.state;

  List<String> _found() {
    final d = Directory(s.databasesDirectory);
    if (!d.existsSync()) return [];
    try {
      return d
          .listSync()
          .whereType<Directory>()
          .where((x) => x.path.endsWith('.afdb'))
          .map((x) => x.path)
          .toList()
        ..sort();
    } catch (_) {
      return [];
    }
  }

  Future<void> _openPath(String path) async {
    String? key;
    bool remember = false;
    ContainerInfo info;
    try {
      info = await s.anatech.inspect(path);
    } catch (e) {
      if (mounted) await showError(context, e);
      return;
    }
    if (info.manifest.encrypted) {
      key = await s.rememberedKey(path);
      if (key == null) {
        if (!mounted) return;
        final r = await _askKey(context, info.manifest.name);
        if (r == null) return;
        (key, remember) = r;
      }
    }
    if (!mounted) return;
    final db = await runTask(
      context,
      context.l.opening,
      () => s.open(path, encryptionKey: key, rememberKey: remember),
    );
    if (db != null && mounted) await _enter();
  }

  Future<void> _enter() async {
    final db = s.current!;
    if (db.access.enabled && db.session == null) {
      final ok = await _loginLoop(db);
      if (!ok) {
        await s.closeCurrent();
        return;
      }
    }
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => DatabaseShell(state: s)));
    await s.closeCurrent();
    if (mounted) setState(() {});
  }

  /// Users exist in this database: ask for credentials (3 attempts; every
  /// failure is written to the audit log by the SDK).
  Future<bool> _loginLoop(AnatechDb db) async {
    final l = context.l;
    for (var i = 0; i < 3; i++) {
      if (!mounted) return false;
      final u = await prompt(context, l.loginTo(db.name), label: l.username);
      if (u == null || !mounted) return false;
      final pw = await prompt(context, l.loginTo(db.name), label: l.password, obscure: true);
      if (pw == null) return false;
      try {
        await db.login(u.trim(), pw);
        return true;
      } catch (e) {
        if (mounted) await showError(context, e);
      }
    }
    return false;
  }

  Future<void> _create() async {
    final r = await showDialog<_NewDb>(
      context: context,
      builder: (_) => _NewDbDialog(state: s),
    );
    if (r == null || !mounted) return;
    final db = await runTask(
      context,
      context.l.creating,
      () => s.create(r.name, directory: r.directory, encryptionKey: r.key, rememberKey: r.remember),
    );
    if (db != null && mounted) await _enter();
  }

  Future<void> _openOther() async {
    final l = context.l;
    if (!canPickWritableFolders) {
      toast(context, l.openAndroidHint);
      return;
    }
    final dir = await pickDirectoryPath();
    if (dir == null) return;
    if (!dir.endsWith('.afdb')) {
      if (mounted) toast(context, l.notAContainer);
      return;
    }
    await _openPath(dir);
  }

  Future<void> _restore() async {
    final l = context.l;
    final pack = await pickInputFile(extensions: const ['afdbpack']);
    if (pack == null || !mounted) return;
    String? password;
    if (detectPackKind(pack) == PackKind.vault) {
      password = await prompt(context, l.backupPassword, obscure: true);
      if (password == null) return;
    }
    if (!mounted) return;
    final info = await runTask(
      context,
      l.verifying,
      () => s.anatech.readBackupInfo(pack, password: password),
    );
    if (info == null || !mounted) return;
    final name = await prompt(
      context,
      l.restoreAs,
      label: l.databaseName,
      initial: '${info.containerName} (restored)',
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final target = p.join(
      s.databasesDirectory,
      name.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '_'),
    );
    final restored = await runTask(
      context,
      l.restoring,
      () => s.anatech.restoreBackup(pack, target, password: password),
    );
    if (restored == null || !mounted) return;
    s.notify(NoticeLevel.success, l.restoredTo(restored));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final recent = s.anatech.recentDatabases();
    final recentPaths = recent.map((r) => r.path).toSet();
    final found = _found().where((x) => !recentPaths.contains(x)).toList();
    final ent = s.anatech.entitlements;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const AnatechLogo(size: 32),
            const SizedBox(width: 12),
            const Text('ANATECH Studio'),
          ],
        ),
        actions: [
          _NoticesButton(state: s),
          IconButton(
            tooltip: l.license,
            icon: const Icon(Icons.workspace_premium_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => LicensePageView(state: s)),
            ).then((_) => setState(() {})),
          ),
          IconButton(
            tooltip: l.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => SettingsPage(state: s)),
            ).then((_) => setState(() {})),
          ),
          IconButton(
            tooltip: l.help,
            icon: const Icon(Icons.help_outline),
            onPressed: () =>
                Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const HelpPage())),
          ),
        ],
      ),
      body: PageBody(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                const AnatechLogo(size: 72),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ANATECH DATABASE', style: Theme.of(context).textTheme.headlineSmall),
                      Text(l.tagline),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        children: [
                          Chip(label: Text(l.editionName(ent.edition.name))),
                          Chip(label: Text('v$anatechEngineVersion')),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                key: const Key('home.create'),
                onPressed: _create,
                icon: const Icon(Icons.add),
                label: Text(l.newDatabase),
              ),
              OutlinedButton.icon(
                onPressed: _openOther,
                icon: const Icon(Icons.folder_open),
                label: Text(l.openDatabase),
              ),
              OutlinedButton.icon(
                onPressed: _restore,
                icon: const Icon(Icons.restore),
                label: Text(l.restoreBackup),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SectionCard(
            title: l.recentDatabases,
            icon: Icons.history,
            child: recent.isEmpty
                ? Text(l.noRecent)
                : Column(
                    children: [
                      for (final r in recent)
                        ListTile(
                          leading: Icon(r.encrypted ? Icons.lock : Icons.storage),
                          title: Text(r.name),
                          subtitle: Text(
                            r.exists
                                ? '${r.path}\n${l.lastOpened(r.lastOpened)}'
                                : l.missingAt(r.path),
                          ),
                          isThreeLine: r.exists,
                          enabled: r.exists,
                          onTap: r.exists ? () => _openPath(r.path) : null,
                          trailing: IconButton(
                            tooltip: l.forget,
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() => s.anatech.forgetRecent(r.path)),
                          ),
                        ),
                    ],
                  ),
          ),
          if (found.isNotEmpty)
            SectionCard(
              title: l.otherDatabases,
              icon: Icons.inventory_2_outlined,
              child: Column(
                children: [
                  for (final f in found)
                    ListTile(
                      leading: const Icon(Icons.storage_outlined),
                      title: Text(p.basenameWithoutExtension(f)),
                      subtitle: Text(f),
                      onTap: () => _openPath(f),
                    ),
                ],
              ),
            ),
          SectionCard(
            title: l.storage,
            icon: Icons.sd_storage_outlined,
            child: _StorageInfo(directory: s.databasesDirectory),
          ),
        ],
      ),
    );
  }
}

Future<(String, bool)?> _askKey(BuildContext context, String name) async {
  final ctrl = TextEditingController();
  var remember = false;
  return showDialog<(String, bool)>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(c.l.encryptedDatabase(name)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ctrl,
              obscureText: true,
              autofocus: true,
              decoration: InputDecoration(labelText: c.l.encryptionKey),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: remember,
              onChanged: (v) => set(() => remember = v ?? false),
              title: Text(c.l.rememberKey),
              subtitle: Text(c.l.rememberKeyHint),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(c.l.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(c, (ctrl.text, remember)),
            child: Text(c.l.open),
          ),
        ],
      ),
    ),
  );
}

class _NewDb {
  _NewDb(this.name, this.directory, this.key, this.remember);
  final String name;
  final String? directory;
  final String? key;
  final bool remember;
}

class _NewDbDialog extends StatefulWidget {
  const _NewDbDialog({required this.state});
  final StudioState state;
  @override
  State<_NewDbDialog> createState() => _NewDbDialogState();
}

class _NewDbDialogState extends State<_NewDbDialog> {
  final _name = TextEditingController();
  final _key = TextEditingController();
  final _key2 = TextEditingController();
  bool _encrypt = false;
  bool _remember = false;
  String? _dir;
  String? _err;

  void _submit() {
    final l = context.l;
    if (_name.text.trim().isEmpty) return setState(() => _err = l.nameRequired);
    if (_encrypt) {
      if (_key.text.length < 8) return setState(() => _err = l.keyTooShort);
      if (_key.text != _key2.text) return setState(() => _err = l.keysDiffer);
    }
    Navigator.pop(context, _NewDb(_name.text.trim(), _dir, _encrypt ? _key.text : null, _remember));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AlertDialog(
      title: Text(l.newDatabase),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('newdb.name'),
                controller: _name,
                autofocus: true,
                decoration: InputDecoration(labelText: l.databaseName),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.location),
                subtitle: Text(_dir ?? widget.state.databasesDirectory),
                trailing: canPickWritableFolders
                    ? TextButton(
                        onPressed: () async {
                          final d = await pickDirectoryPath();
                          if (d != null) setState(() => _dir = d);
                        },
                        child: Text(l.change),
                      )
                    : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _encrypt,
                onChanged: (v) => setState(() => _encrypt = v),
                title: Text(l.encryptDatabase),
                subtitle: Text(l.encryptHint),
              ),
              if (_encrypt) ...[
                TextField(
                  controller: _key,
                  obscureText: true,
                  decoration: InputDecoration(labelText: l.encryptionKey),
                ),
                TextField(
                  controller: _key2,
                  obscureText: true,
                  decoration: InputDecoration(labelText: l.confirmKey),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _remember,
                  onChanged: (v) => setState(() => _remember = v ?? false),
                  title: Text(l.rememberKey),
                  subtitle: Text(l.rememberKeyHint),
                ),
                Text(
                  l.keyLossWarning,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              if (_err != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_err!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(key: const Key('newdb.submit'), onPressed: _submit, child: Text(l.create)),
      ],
    );
  }
}

class _StorageInfo extends StatelessWidget {
  const _StorageInfo({required this.directory});
  final String directory;

  Future<int> _size() async {
    var total = 0;
    final d = Directory(directory);
    if (!await d.exists()) return 0;
    await for (final e in d.list(recursive: true, followLinks: false)) {
      if (e is File) total += await e.length();
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(directory),
        const SizedBox(height: 4),
        FutureBuilder<int>(
          future: _size(),
          builder: (c, snap) =>
              Text(snap.hasData ? l.usedSpace(formatBytes(snap.data!)) : l.computing),
        ),
      ],
    );
  }
}

class _NoticesButton extends StatelessWidget {
  const _NoticesButton({required this.state});
  final StudioState state;

  @override
  Widget build(BuildContext context) {
    final n = state.notices.length;
    return IconButton(
      tooltip: context.l.notifications,
      icon: Badge(
        isLabelVisible: n > 0,
        label: Text('$n'),
        child: const Icon(Icons.notifications_outlined),
      ),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        builder: (c) => NoticesList(state: state),
      ),
    );
  }
}

class NoticesList extends StatelessWidget {
  const NoticesList({super.key, required this.state});
  final StudioState state;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    if (state.notices.isEmpty) {
      return Padding(padding: const EdgeInsets.all(24), child: Text(l.noNotifications));
    }
    return ListView(
      children: [
        for (final n in state.notices)
          ListTile(
            leading: Icon(switch (n.level) {
              NoticeLevel.info => Icons.info_outline,
              NoticeLevel.success => Icons.check_circle_outline,
              NoticeLevel.warning => Icons.warning_amber,
              NoticeLevel.error => Icons.error_outline,
            }),
            title: Text(switch (n.code) {
              'autoBackup' => l.autoBackupDone(n.detail),
              'autoBackupFailed' => l.autoBackupFailed(n.detail),
              _ => n.detail,
            }),
            subtitle: Text(
              MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(n.time)),
            ),
          ),
      ],
    );
  }
}
