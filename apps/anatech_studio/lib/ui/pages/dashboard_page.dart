import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:material_ui/material_ui.dart';

import '../../state.dart';
import '../common.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.state, required this.onOpenTable});
  final StudioState state;
  final void Function(String table) onOpenTable;

  Future<(DatabaseStats, List<BackupRecord>, int)> _load() async {
    final db = state.current!;
    final stats = await db.stats();
    final history = await db.backupHistory();
    final conflicts = db.sync.conflicts().length;
    return (stats, history, conflicts);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final db = state.current!;
    final info = db.info();
    return FutureBuilder(
      key: ValueKey(state.revision),
      future: _load(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(errorText(context, snap.error!)));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final (stats, history, conflicts) = snap.data!;
        final policy = db.backupPolicy;
        final last = history.isEmpty ? null : history.first;
        Widget tile(IconData i, String label, String value) => SizedBox(
          width: 220,
          child: Card(
            child: ListTile(leading: Icon(i), title: Text(value), subtitle: Text(label)),
          ),
        );
        return PageBody(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                tile(Icons.table_chart_outlined, l.tables, '${stats.tables.length}'),
                tile(
                  Icons.format_list_numbered,
                  l.rows,
                  '${stats.tables.fold<int>(0, (a, t) => a + t.rows)}',
                ),
                tile(
                  Icons.attach_file,
                  l.files,
                  '${stats.fileCount} · ${formatBytes(stats.mediaBytes)}',
                ),
                tile(Icons.storage, l.size, formatBytes(info.totalBytes)),
                tile(
                  info.manifest.encrypted ? Icons.lock : Icons.lock_open,
                  l.encryption,
                  info.manifest.encrypted ? l.enabled : l.disabled,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SectionCard(
              title: l.backup,
              icon: Icons.backup_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(last == null ? l.noBackupYet : l.lastBackup(last.createdAt)),
                  Text(policy.enabled ? l.autoBackupEvery(policy.intervalHours) : l.autoBackupOff),
                  if (last == null)
                    Text(
                      l.backupAdvice,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                ],
              ),
            ),
            SectionCard(
              title: l.sync,
              icon: Icons.sync,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(db.sync.enabled ? l.syncEnabled : l.syncDisabled),
                  Text(l.peersCount(db.sync.peers().length)),
                  if (conflicts > 0)
                    Text(
                      l.openConflicts(conflicts),
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                ],
              ),
            ),
            SectionCard(
              title: l.tables,
              icon: Icons.table_chart_outlined,
              child: stats.tables.isEmpty
                  ? Text(l.noTables)
                  : Column(
                      children: [
                        for (final t in stats.tables)
                          ListTile(
                            dense: true,
                            title: Text(t.name),
                            trailing: Text(l.rowsCount(t.rows)),
                            onTap: () => onOpenTable(t.name),
                          ),
                      ],
                    ),
            ),
            SectionCard(
              title: l.container,
              icon: Icons.info_outline,
              child: SelectableText(
                '${info.path}\n'
                'ID: ${info.manifest.containerId}\n'
                '${l.createdAt}: ${info.manifest.createdAt}\n'
                '${l.formatVersion}: ${info.manifest.formatVersion} · engine ${info.manifest.engineVersion}',
              ),
            ),
          ],
        );
      },
    );
  }
}
