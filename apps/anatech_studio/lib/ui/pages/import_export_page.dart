import 'dart:io';

import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../state.dart';
import '../common.dart';

/// Excel / CSV / JSON exchange. Excel is an exchange format only: data
/// always lives in the ANATECH container.
class ImportExportPage extends StatefulWidget {
  const ImportExportPage({super.key, required this.state});
  final StudioState state;

  @override
  State<ImportExportPage> createState() => _ImportExportPageState();
}

class _ImportExportPageState extends State<ImportExportPage> {
  AnatechDb get db => widget.state.current!;
  String? _table;
  ExportFormat _format = ExportFormat.xlsx;

  String _stamp() =>
      DateTime.now().toIso8601String().replaceAll(RegExp(r'[:.]'), '-').substring(0, 19);

  Future<void> _deliver(String path) async {
    if (!mounted) return;
    final l = context.l;
    final saved = await saveCopyAs(path);
    if (mounted) toast(context, saved ? l.saved : l.exportedTo(path));
  }

  Future<void> _exportTable() async {
    final t = _table;
    if (t == null) return;
    final ext = _format.name;
    final out = p.join(widget.state.exportsDirectory, '${t}_${_stamp()}.$ext');
    final r = await runTask(context, context.l.exporting, () => db.exportTable(t, out, _format));
    if (r != null) await _deliver(r.path);
  }

  Future<void> _exportDb(ExportFormat f) async {
    final out = p.join(widget.state.exportsDirectory, '${db.name}_${_stamp()}.${f.name}');
    final r = await runTask(context, context.l.exporting, () => db.exportDatabase(out, f));
    if (r != null) await _deliver(r.path);
  }

  Future<void> _exportMedia() async {
    final t = _table;
    if (t == null) return;
    final l = context.l;
    final dir = canPickWritableFolders
        ? await pickDirectoryPath()
        : p.join(widget.state.exportsDirectory, '${t}_media_${_stamp()}');
    if (dir == null || !mounted) return;
    final n = await runTask(
      context,
      l.exporting,
      () => ExportEngine.exportMedia(db.container, t, dir),
    );
    if (n != null && mounted) toast(context, l.mediaExported(n, dir));
  }

  Future<void> _import() async {
    final path = await pickInputFile(extensions: const ['xlsx', 'csv', 'tsv', 'txt', 'json']);
    if (path == null || !mounted) return;
    final preview = await runTask(context, context.l.reading, () => db.previewImport(path));
    if (preview == null || !mounted) return;
    final report = await Navigator.push<ImportReport>(
      context,
      MaterialPageRoute(
        builder: (_) => ImportWizard(db: db, path: path, preview: preview),
      ),
    );
    if (report != null) {
      widget.state.touch();
      if (mounted) await showImportReport(context, report);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final tables = db.engine.tables;
    _table ??= tables.isEmpty ? null : tables.first.name;
    return PageBody(
      children: [
        SectionCard(
          title: l.importData,
          icon: Icons.file_download_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.importHelp),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _import,
                icon: const Icon(Icons.upload_file),
                label: Text(l.chooseFileToImport),
              ),
            ],
          ),
        ),
        SectionCard(
          title: l.exportTable,
          icon: Icons.file_upload_outlined,
          child: tables.isEmpty
              ? Text(l.noTables)
              : Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DropdownButton<String>(
                      value: _table,
                      items: [
                        for (final t in tables)
                          DropdownMenuItem(value: t.name, child: Text(t.name)),
                      ],
                      onChanged: (v) => setState(() => _table = v),
                    ),
                    SegmentedButton<ExportFormat>(
                      segments: const [
                        ButtonSegment(value: ExportFormat.xlsx, label: Text('Excel')),
                        ButtonSegment(value: ExportFormat.csv, label: Text('CSV')),
                        ButtonSegment(value: ExportFormat.json, label: Text('JSON')),
                      ],
                      selected: {_format},
                      onSelectionChanged: (s) => setState(() => _format = s.first),
                    ),
                    FilledButton(onPressed: _exportTable, child: Text(l.export)),
                    OutlinedButton(onPressed: _exportMedia, child: Text(l.exportTableMedia)),
                  ],
                ),
        ),
        SectionCard(
          title: l.exportDatabase,
          icon: Icons.inventory_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.exportDatabaseHelp),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                children: [
                  FilledButton(
                    onPressed: () => _exportDb(ExportFormat.xlsx),
                    child: Text(l.exportAllExcel),
                  ),
                  OutlinedButton(
                    onPressed: () => _exportDb(ExportFormat.json),
                    child: Text(l.exportAllJson),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> showImportReport(BuildContext context, ImportReport r) => showDialog<void>(
  context: context,
  builder: (c) {
    final l = c.l;
    return AlertDialog(
      title: Text(l.importReport),
      content: SizedBox(
        width: 480,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              l.importSummary(r.totalRows, r.inserted, r.updated, r.skippedDuplicates, r.invalid),
            ),
            const SizedBox(height: 8),
            for (final e in r.errors.take(100))
              Text(
                '• ${l.lineN(e.row)}${e.column == null ? '' : ' [${e.column}]'}: ${e.message}',
                style: TextStyle(color: Theme.of(c).colorScheme.error),
              ),
            if (r.errors.length > 100) Text(l.moreErrors(r.errors.length - 100)),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(l.ok))],
    );
  },
);

/// Mapping, types, duplicates and validation before importing.
class ImportWizard extends StatefulWidget {
  const ImportWizard({super.key, required this.db, required this.path, required this.preview});
  final AnatechDb db;
  final String path;
  final ImportPreview preview;

  @override
  State<ImportWizard> createState() => _ImportWizardState();
}

class _ImportWizardState extends State<ImportWizard> {
  late ImportPreview _preview = widget.preview;
  String? _sheet;
  bool _newTable = true;
  final _newName = TextEditingController();
  String? _target;
  // New table: header -> (include, column name, type)
  final _include = <String, bool>{};
  final _names = <String, TextEditingController>{};
  final _types = <String, FieldType>{};
  // Existing table: target column -> source header (or null)
  final _mapping = <String, String?>{};
  final _keys = <String>{};
  DuplicateMode _dup = DuplicateMode.skip;
  ErrorMode _errMode = ErrorMode.abortAll;

  @override
  void initState() {
    super.initState();
    _sheet = _preview.sheets.isEmpty ? null : _preview.sheets.first;
    _newName.text = p
        .basenameWithoutExtension(widget.path)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_]'), '_')
        .replaceAll(RegExp(r'^[^a-z]+'), '');
    if (_newName.text.isEmpty) _newName.text = 'import';
    _resetFromPreview();
    final tables = widget.db.engine.tables;
    if (tables.isNotEmpty) _target = tables.first.name;
    _autoMap();
  }

  void _resetFromPreview() {
    for (final h in _preview.headers) {
      _include[h] = true;
      _names[h] = TextEditingController(text: _preview.suggestedColumnNames[h]);
      _types[h] = _preview.suggestedTypes[h] ?? FieldType.text;
    }
  }

  void _autoMap() {
    _mapping.clear();
    _keys.clear();
    if (_target == null) return;
    final def = widget.db.engine.table(_target!);
    for (final c in def.columns) {
      _mapping[c.name] = _preview.headers
          .where(
            (h) =>
                _preview.suggestedColumnNames[h] == c.name ||
                h.toLowerCase() == c.name.toLowerCase(),
          )
          .firstOrNull;
    }
  }

  ImportPlan _plan({required bool dryRun}) {
    if (_newTable) {
      final mapping = <String, String>{};
      final types = <String, FieldType>{};
      for (final h in _preview.headers) {
        if (_include[h] != true) continue;
        final n = _names[h]!.text.trim();
        mapping[n] = h;
        types[n] = _types[h]!;
      }
      return ImportPlan(
        table: _newName.text.trim(),
        mapping: mapping,
        createTable: true,
        columnTypes: types,
        keyColumns: _keys.toList(),
        duplicateMode: _dup,
        errorMode: _errMode,
        dryRun: dryRun,
        sheet: _sheet,
      );
    }
    return ImportPlan(
      table: _target!,
      mapping: {
        for (final e in _mapping.entries)
          if (e.value != null) e.key: e.value!,
      },
      keyColumns: _keys.toList(),
      duplicateMode: _dup,
      errorMode: _errMode,
      dryRun: dryRun,
      sheet: _sheet,
    );
  }

  Future<void> _run({required bool dryRun}) async {
    final l = context.l;
    final ImportPlan plan;
    try {
      plan = _plan(dryRun: dryRun);
    } catch (e) {
      return showError(context, e);
    }
    final r = await runTask(
      context,
      dryRun ? l.simulating : l.importing,
      () => widget.db.importData(widget.path, plan),
    );
    if (r == null || !mounted) return;
    if (dryRun) {
      await showImportReport(context, r);
    } else {
      Navigator.pop(context, r);
    }
  }

  List<String> get _keyCandidates => _newTable
      ? [
          for (final h in _preview.headers)
            if (_include[h] == true) _names[h]!.text.trim(),
        ]
      : [
          for (final e in _mapping.entries)
            if (e.value != null) e.key,
        ];

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final tables = widget.db.engine.tables;
    return Scaffold(
      appBar: AppBar(title: Text(l.importFrom(p.basename(widget.path)))),
      body: PageBody(
        children: [
          if (_preview.sheets.length > 1)
            DropdownButtonFormField<String>(
              initialValue: _sheet,
              decoration: InputDecoration(labelText: l.sheet),
              items: [for (final s in _preview.sheets) DropdownMenuItem(value: s, child: Text(s))],
              onChanged: (v) async {
                final pr = await runTask(
                  context,
                  l.reading,
                  () => widget.db.previewImport(widget.path, sheet: v),
                );
                if (pr != null) {
                  setState(() {
                    _sheet = v;
                    _preview = pr;
                    _resetFromPreview();
                    _autoMap();
                  });
                }
              },
            ),
          SectionCard(
            title: l.preview(_preview.sampledRows),
            icon: Icons.preview_outlined,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [for (final h in _preview.headers) DataColumn(label: Text(h))],
                rows: [
                  for (final row in _preview.sample.take(10))
                    DataRow(
                      cells: [
                        for (var i = 0; i < _preview.headers.length; i++)
                          DataCell(Text(i < row.length ? '${row[i] ?? ''}' : '')),
                      ],
                    ),
                ],
              ),
            ),
          ),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(l.newTable)),
              ButtonSegment(value: false, label: Text(l.existingTable), enabled: tables.isNotEmpty),
            ],
            selected: {_newTable},
            onSelectionChanged: (s) => setState(() {
              _newTable = s.first;
              _keys.clear();
            }),
          ),
          const SizedBox(height: 12),
          if (_newTable)
            SectionCard(
              title: l.columns,
              icon: Icons.view_column_outlined,
              child: Column(
                children: [
                  TextField(
                    controller: _newName,
                    decoration: InputDecoration(labelText: l.tableName),
                  ),
                  for (final h in _preview.headers)
                    Row(
                      children: [
                        Checkbox(
                          value: _include[h],
                          onChanged: (v) => setState(() => _include[h] = v!),
                        ),
                        Expanded(child: Text(h, overflow: TextOverflow.ellipsis)),
                        const Icon(Icons.arrow_forward, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _names[h],
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        DropdownButton<FieldType>(
                          value: _types[h],
                          items: [
                            for (final t in FieldType.values.where(
                              (t) =>
                                  t != FieldType.blob &&
                                  t != FieldType.fileRef &&
                                  t != FieldType.uuid,
                            ))
                              DropdownMenuItem(value: t, child: Text(fieldTypeLabel(context, t))),
                          ],
                          onChanged: (v) => setState(() => _types[h] = v!),
                        ),
                      ],
                    ),
                ],
              ),
            )
          else
            SectionCard(
              title: l.mapping,
              icon: Icons.compare_arrows,
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _target,
                    decoration: InputDecoration(labelText: l.targetTable),
                    items: [
                      for (final t in tables) DropdownMenuItem(value: t.name, child: Text(t.name)),
                    ],
                    onChanged: (v) => setState(() {
                      _target = v;
                      _autoMap();
                    }),
                  ),
                  for (final c in _mapping.keys)
                    Row(
                      children: [
                        Expanded(child: Text(c)),
                        const Icon(Icons.arrow_back, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButton<String?>(
                            isExpanded: true,
                            value: _mapping[c],
                            items: [
                              DropdownMenuItem(value: null, child: Text(l.ignore)),
                              for (final h in _preview.headers)
                                DropdownMenuItem(value: h, child: Text(h)),
                            ],
                            onChanged: (v) => setState(() => _mapping[c] = v),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          SectionCard(
            title: l.duplicatesAndErrors,
            icon: Icons.rule,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.keyColumnsHelp),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final k in _keyCandidates.where((k) => k.isNotEmpty))
                      FilterChip(
                        label: Text(k),
                        selected: _keys.contains(k),
                        onSelected: (v) => setState(() => v ? _keys.add(k) : _keys.remove(k)),
                      ),
                  ],
                ),
                DropdownButtonFormField<DuplicateMode>(
                  initialValue: _dup,
                  decoration: InputDecoration(labelText: l.duplicates),
                  items: [
                    DropdownMenuItem(value: DuplicateMode.skip, child: Text(l.dupSkip)),
                    DropdownMenuItem(value: DuplicateMode.update, child: Text(l.dupUpdate)),
                    DropdownMenuItem(value: DuplicateMode.fail, child: Text(l.dupFail)),
                    DropdownMenuItem(value: DuplicateMode.insertAll, child: Text(l.dupInsertAll)),
                  ],
                  onChanged: (v) => setState(() => _dup = v!),
                ),
                DropdownButtonFormField<ErrorMode>(
                  initialValue: _errMode,
                  decoration: InputDecoration(labelText: l.onInvalidRows),
                  items: [
                    DropdownMenuItem(value: ErrorMode.abortAll, child: Text(l.errAbortAll)),
                    DropdownMenuItem(value: ErrorMode.skipInvalid, child: Text(l.errSkipInvalid)),
                  ],
                  onChanged: (v) => setState(() => _errMode = v!),
                ),
              ],
            ),
          ),
          Text(l.importTransactional),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            children: [
              OutlinedButton.icon(
                onPressed: () => _run(dryRun: true),
                icon: const Icon(Icons.science_outlined),
                label: Text(l.simulate),
              ),
              FilledButton.icon(
                onPressed: () => _run(dryRun: false),
                icon: const Icon(Icons.check),
                label: Text(l.import),
              ),
            ],
          ),
          if (!File(widget.path).existsSync()) Text(l.errNotFound),
        ],
      ),
    );
  }
}
