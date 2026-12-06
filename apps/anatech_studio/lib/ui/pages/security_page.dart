import 'dart:convert';

import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:material_ui/material_ui.dart';

import '../../state.dart';
import '../common.dart';

class SecurityPage extends StatefulWidget {
  const SecurityPage({super.key, required this.state});
  final StudioState state;

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  StudioState get s => widget.state;
  AnatechDb get db => s.current!;

  Future<void> _changeKey() async {
    final l = context.l;
    final encrypted = db.container.manifest.encrypted;
    final cur = TextEditingController();
    final k1 = TextEditingController();
    final k2 = TextEditingController();
    var remove = false;
    var remember = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(encrypted ? l.changeKey : l.enableEncryption),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (encrypted)
                  TextField(
                    controller: cur,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l.currentKey),
                  ),
                if (encrypted)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: remove,
                    title: Text(l.removeEncryption),
                    onChanged: (v) => set(() => remove = v),
                  ),
                if (!remove) ...[
                  TextField(
                    controller: k1,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l.newKey),
                  ),
                  TextField(
                    controller: k2,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l.confirmKey),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: remember,
                    title: Text(l.rememberKey),
                    onChanged: (v) => set(() => remember = v ?? false),
                  ),
                ],
                Text(l.keyChangeWarning, style: TextStyle(color: Theme.of(c).colorScheme.error)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.apply)),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    if (!remove && (k1.text.length < 8)) return toast(context, l.keyTooShort);
    if (!remove && k1.text != k2.text) return toast(context, l.keysDiffer);
    final id = db.container.manifest.containerId;
    final newKey = remove ? null : k1.text;
    final next = await runTask(
      context,
      l.reencrypting,
      () => db.changeEncryptionKey(encrypted ? cur.text : null, newKey),
    );
    if (next == null) return;
    s.replaceCurrent(next);
    if (newKey == null || !remember) {
      await s.vault.forget(id);
    } else {
      await s.vault.write(id, newKey);
    }
    if (mounted) toast(context, l.encryptionUpdated);
  }

  Future<void> _addUser() async {
    final l = context.l;
    final name = TextEditingController();
    final pw = TextEditingController();
    var role = 'viewer';
    final roles = db.access.roles().keys.toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(l.addUser),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!db.access.enabled) Text(l.firstUserWarning),
              TextField(
                controller: name,
                decoration: InputDecoration(labelText: l.username),
              ),
              TextField(
                controller: pw,
                obscureText: true,
                decoration: InputDecoration(labelText: l.password),
              ),
              DropdownButtonFormField<String>(
                initialValue: db.access.enabled ? role : 'admin',
                decoration: InputDecoration(labelText: l.role),
                items: [for (final r in roles) DropdownMenuItem(value: r, child: Text(r))],
                onChanged: db.access.enabled ? (v) => set(() => role = v!) : null,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.create)),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final first = !db.access.enabled;
    try {
      await db.access.addUser(name.text.trim(), pw.text, first ? 'admin' : role);
      if (first) await db.login(name.text.trim(), pw.text);
    } catch (e) {
      if (mounted) await showError(context, e);
    }
    setState(() {});
  }

  Future<void> _login() async {
    final l = context.l;
    final u = await prompt(context, l.login, label: l.username);
    if (u == null || !mounted) return;
    final pw = await prompt(context, l.login, label: l.password, obscure: true);
    if (pw == null || !mounted) return;
    try {
      await db.login(u.trim(), pw);
      s.touch();
    } catch (e) {
      if (mounted) await showError(context, e);
    }
    setState(() {});
  }

  Future<void> _integrity() async {
    final l = context.l;
    final r = await runTask(context, l.checking, () => db.checkIntegrity());
    if (r == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        icon: Icon(r.ok ? Icons.verified : Icons.report_problem),
        title: Text(r.ok ? l.integrityOk : l.integrityProblems),
        content: SingleChildScrollView(child: Text([...r.problems, ...r.warnings].join('\n'))),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(l.ok))],
      ),
    );
  }

  Future<void> _audit() async {
    final l = context.l;
    List<AuditEntry> entries;
    try {
      entries = await db.auditLog(limit: 500);
    } catch (e) {
      if (mounted) await showError(context, e);
      return;
    }
    final broken = db.engine.verifyAuditChain();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (c) => Scaffold(
          appBar: AppBar(title: Text(l.auditLog)),
          body: Column(
            children: [
              ListTile(
                leading: Icon(broken == null ? Icons.link : Icons.link_off),
                title: Text(broken == null ? l.auditChainOk : l.auditChainBroken(broken)),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final e in entries)
                      ListTile(
                        dense: true,
                        title: Text('${e.action} · ${e.target}'),
                        subtitle: Text('#${e.seq} ${e.ts} · ${e.actor}\n${jsonEncode(e.details)}'),
                        isThreeLine: true,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final encrypted = db.container.manifest.encrypted;
    final session = db.session;
    final users = db.access.users();
    return PageBody(
      children: [
        SectionCard(
          title: l.encryption,
          icon: encrypted ? Icons.lock : Icons.lock_open,
          trailing: TextButton(
            onPressed: _changeKey,
            child: Text(encrypted ? l.changeKey : l.enableEncryption),
          ),
          child: Text(encrypted ? l.encryptedInfo : l.notEncryptedInfo),
        ),
        SectionCard(
          title: l.usersAndRoles,
          icon: Icons.people_outline,
          trailing: IconButton(
            tooltip: l.addUser,
            icon: const Icon(Icons.person_add),
            onPressed: _addUser,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.accessControlHelp),
              const SizedBox(height: 8),
              if (users.isEmpty) Text(l.noUsers),
              if (users.isNotEmpty)
                Text(
                  session == null
                      ? l.notLoggedIn
                      : l.loggedInAs(session.username, session.role.name),
                ),
              if (users.isNotEmpty)
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(onPressed: _login, child: Text(l.login)),
                    if (session != null)
                      TextButton(
                        onPressed: () => setState(() {
                          db.logout();
                          s.touch();
                        }),
                        child: Text(l.logout),
                      ),
                  ],
                ),
              for (final u in users)
                ListTile(
                  dense: true,
                  leading: Icon(u.disabled ? Icons.person_off : Icons.person),
                  title: Text(u.username),
                  subtitle: Text(u.role),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      try {
                        if (v == 'pw') {
                          final pw = await prompt(context, l.newPassword, obscure: true);
                          if (pw != null) await db.access.setPassword(u.username, pw);
                        } else {
                          db.access.setDisabled(u.username, !u.disabled);
                        }
                      } catch (e) {
                        if (context.mounted) await showError(context, e);
                      }
                      setState(() {});
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'pw', child: Text(l.newPassword)),
                      PopupMenuItem(
                        value: 'toggle',
                        child: Text(u.disabled ? l.enable : l.disable),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        SectionCard(
          title: l.integrity,
          icon: Icons.health_and_safety_outlined,
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton.tonal(onPressed: _integrity, child: Text(l.checkIntegrity)),
              OutlinedButton(onPressed: _audit, child: Text(l.auditLog)),
            ],
          ),
        ),
      ],
    );
  }
}
