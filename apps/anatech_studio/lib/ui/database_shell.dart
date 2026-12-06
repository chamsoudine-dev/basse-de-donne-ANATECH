import 'package:material_ui/material_ui.dart';

import '../state.dart';
import 'common.dart';
import 'home_page.dart';
import 'pages/backup_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/explorer_page.dart';
import 'pages/files_page.dart';
import 'pages/help_page.dart';
import 'pages/import_export_page.dart';
import 'pages/records_page.dart';
import 'pages/security_page.dart';
import 'pages/sync_page.dart';

/// Workspace of one open database: navigation rail on wide screens
/// (Windows, tablets), bottom drawer on phones.
class DatabaseShell extends StatefulWidget {
  const DatabaseShell({super.key, required this.state});
  final StudioState state;

  @override
  State<DatabaseShell> createState() => _DatabaseShellState();
}

class _DatabaseShellState extends State<DatabaseShell> {
  int _index = 0;
  String? _table;

  StudioState get s => widget.state;

  void openTable(String table) => setState(() {
    _table = table;
    _index = 2;
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final db = s.current;
        if (db == null || db.isClosed) {
          return Scaffold(body: Center(child: Text(l.databaseClosed)));
        }
        final dests = <(IconData, String)>[
          (Icons.dashboard_outlined, l.dashboard),
          (Icons.account_tree_outlined, l.explorer),
          (Icons.table_rows_outlined, l.records),
          (Icons.perm_media_outlined, l.files),
          (Icons.import_export, l.importExport),
          (Icons.backup_outlined, l.backup),
          (Icons.sync, l.sync),
          (Icons.shield_outlined, l.security),
        ];
        final page = switch (_index) {
          0 => DashboardPage(state: s, onOpenTable: openTable),
          1 => ExplorerPage(state: s, onOpenTable: openTable),
          2 => RecordsPage(key: ValueKey(_table), state: s, initialTable: _table),
          3 => FilesPage(state: s),
          4 => ImportExportPage(state: s),
          5 => BackupPage(state: s),
          6 => SyncPage(state: s),
          _ => SecurityPage(state: s),
        };
        final wide = MediaQuery.sizeOf(context).width >= 840;
        return Scaffold(
          appBar: AppBar(
            title: Text('${db.name} — ${dests[_index].$2}'),
            actions: [
              IconButton(
                tooltip: l.notifications,
                icon: Badge(
                  isLabelVisible: s.notices.isNotEmpty,
                  label: Text('${s.notices.length}'),
                  child: const Icon(Icons.notifications_outlined),
                ),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  builder: (_) => NoticesList(state: s),
                ),
              ),
              IconButton(
                tooltip: l.help,
                icon: const Icon(Icons.help_outline),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const HelpPage()),
                ),
              ),
              IconButton(
                tooltip: l.closeDatabase,
                icon: const Icon(Icons.logout),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          drawer: wide
              ? null
              : NavigationDrawer(
                  selectedIndex: _index,
                  onDestinationSelected: (i) {
                    Navigator.pop(context);
                    setState(() => _index = i);
                  },
                  children: [
                    const Padding(padding: EdgeInsets.all(16), child: AnatechLogo(size: 48)),
                    for (final d in dests)
                      NavigationDrawerDestination(icon: Icon(d.$1), label: Text(d.$2)),
                  ],
                ),
          body: Row(
            children: [
              if (wide)
                NavigationRail(
                  selectedIndex: _index,
                  labelType: NavigationRailLabelType.all,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  destinations: [
                    for (final d in dests)
                      NavigationRailDestination(icon: Icon(d.$1), label: Text(d.$2)),
                  ],
                ),
              Expanded(child: page),
            ],
          ),
        );
      },
    );
  }
}
