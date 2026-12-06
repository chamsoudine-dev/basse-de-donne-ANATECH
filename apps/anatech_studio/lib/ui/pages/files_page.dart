import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:material_ui/material_ui.dart';

import '../../state.dart';
import '../common.dart';

/// Managed files: images, documents, audio, video, attachments.
class FilesPage extends StatefulWidget {
  const FilesPage({super.key, required this.state});
  final StudioState state;

  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  final _search = TextEditingController();
  String? _category;
  AnatechDb get db => widget.state.current!;
  FileManager get fm => db.files;

  static const categories = ['images', 'documents', 'audio', 'video', 'attachments'];

  String _catLabel(String c) {
    final l = context.l;
    return switch (c) {
      'images' => l.catImages,
      'documents' => l.catDocuments,
      'audio' => l.catAudio,
      'video' => l.catVideo,
      _ => l.catAttachments,
    };
  }

  Future<void> _import() async {
    final path = await pickInputFile();
    if (path == null || !mounted) return;
    final f = await runTask(context, context.l.importingFile, () => db.importFile(path));
    if (f != null && mounted) {
      toast(context, context.l.fileImported(f.name));
      setState(() {});
    }
  }

  Future<void> _export(ManagedFile f) async {
    final l = context.l;
    final out = await runTask(
      context,
      l.exporting,
      () => fm.exportFile(f.id, widget.state.exportsDirectory, overwrite: true),
    );
    if (out == null || !mounted) return;
    final saved = await saveCopyAs(out);
    if (mounted) toast(context, saved ? l.saved : l.exportedTo(out));
  }

  Future<void> _delete(ManagedFile f) async {
    final l = context.l;
    final uses = fm.usageCount(f.id);
    final ok = await confirm(
      context,
      l.deleteFile,
      uses > 0 ? l.fileInUse(uses) : l.deleteFileWarning(f.name),
      danger: true,
      confirmLabel: l.delete,
    );
    if (!ok || !mounted) return;
    try {
      fm.delete(f.id, force: uses > 0);
    } catch (e) {
      if (mounted) await showError(context, e);
    }
    setState(() {});
  }

  Future<void> _verify() async {
    final l = context.l;
    final r = await runTask(context, l.verifying, () => db.verifyFiles());
    if (r == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(r.ok ? l.filesOk : l.filesProblems),
        content: Text(
          [
            l.missingFiles(r.missing.length),
            l.corruptedFiles(r.corrupted.length),
            l.orphanBlobs(r.orphanBlobs.length),
            ...r.missing.take(20).map((x) => '− $x'),
            ...r.corrupted.take(20).map((x) => '✗ $x'),
          ].join('\n'),
        ),
        actions: [
          if (r.orphanBlobs.isNotEmpty)
            TextButton(
              onPressed: () async {
                Navigator.pop(c);
                final freed = await runTask(context, l.cleaning, () => fm.collectGarbage());
                if (freed != null && mounted) toast(context, l.freed(formatBytes(freed)));
              },
              child: Text(l.cleanOrphans),
            ),
          TextButton(onPressed: () => Navigator.pop(c), child: Text(l.ok)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    List<ManagedFile> files;
    try {
      files = fm.list(search: _search.text, category: _category, limit: 500);
    } catch (e) {
      return Center(child: Text(errorText(context, e)));
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: _import,
                icon: const Icon(Icons.upload_file),
                label: Text(l.importFile),
              ),
              SizedBox(
                width: 220,
                child: TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: l.search,
                    isDense: true,
                  ),
                  onSubmitted: (_) => setState(() {}),
                ),
              ),
              DropdownButton<String?>(
                value: _category,
                items: [
                  DropdownMenuItem(value: null, child: Text(l.allCategories)),
                  for (final c in categories) DropdownMenuItem(value: c, child: Text(_catLabel(c))),
                ],
                onChanged: (v) => setState(() => _category = v),
              ),
              OutlinedButton.icon(
                onPressed: _verify,
                icon: const Icon(Icons.verified_outlined),
                label: Text(l.verifyFiles),
              ),
              Text(l.storedBytes(formatBytes(fm.storedBytes()))),
            ],
          ),
        ),
        Expanded(
          child: files.isEmpty
              ? Center(child: Text(l.noFiles))
              : ListView(
                  children: [
                    for (final f in files)
                      ListTile(
                        leading: Icon(switch (f.category) {
                          'images' => Icons.image_outlined,
                          'documents' => Icons.description_outlined,
                          'audio' => Icons.audiotrack_outlined,
                          'video' => Icons.movie_outlined,
                          _ => Icons.attach_file,
                        }),
                        title: Text(f.name),
                        subtitle: Text(
                          '${f.mime} · ${formatBytes(f.size)} · ${l.usedBy(fm.usageCount(f.id))}',
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) async {
                            switch (v) {
                              case 'export':
                                await _export(f);
                              case 'rename':
                                final n = await prompt(context, l.rename, initial: f.name);
                                if (n != null && n.trim().isNotEmpty) {
                                  try {
                                    fm.rename(f.id, n.trim());
                                  } catch (e) {
                                    if (context.mounted) await showError(context, e);
                                  }
                                  setState(() {});
                                }
                              case 'delete':
                                await _delete(f);
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 'export', child: Text(l.saveCopy)),
                            PopupMenuItem(value: 'rename', child: Text(l.rename)),
                            PopupMenuItem(value: 'delete', child: Text(l.delete)),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
