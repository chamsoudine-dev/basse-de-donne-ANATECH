import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:material_ui/material_ui.dart';

import '../../state.dart';
import '../common.dart';

/// Tables, columns, relations and indexes (schema editor).
class ExplorerPage extends StatefulWidget {
  const ExplorerPage({super.key, required this.state, required this.onOpenTable});
  final StudioState state;
  final void Function(String table) onOpenTable;

  @override
  State<ExplorerPage> createState() => _ExplorerPageState();
}

class _ExplorerPageState extends State<ExplorerPage> {
  String? _selected;
  AnatechDb get db => widget.state.current!;

  Future<void> _do(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) await showError(context, e);
    }
    widget.state.touch();
    if (mounted) setState(() {});
  }

  Future<void> _createTable() async {
    final l = context.l;
    final name = await prompt(context, l.newTable, label: l.tableName, hint: 'clients');
    if (name == null || name.trim().isEmpty || !mounted) return;
    final col = await showDialog<ColumnDef>(
      context: context,
      builder: (_) => ColumnDialog(tables: db.engine.tables, firstColumn: true),
    );
    if (col == null) return;
    await _do(() async {
      await db.createTable(TableDef(name.trim(), columns: [col]));
      _selected = name.trim();
    });
  }

  Future<void> _createLink() async {
    final l = context.l;
    final names = db.engine.tables.map((t) => t.name).toList();
    if (names.length < 2) return toast(context, l.needTwoTables);
    String a = names[0], b = names[1];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(l.manyToMany),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: a,
                items: [for (final n in names) DropdownMenuItem(value: n, child: Text(n))],
                onChanged: (v) => set(() => a = v!),
              ),
              DropdownButtonFormField<String>(
                initialValue: b,
                items: [for (final n in names) DropdownMenuItem(value: n, child: Text(n))],
                onChanged: (v) => set(() => b = v!),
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
    if (ok == true) await _do(() async => _selected = (await db.createManyToMany(a, b)).name);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final tables = db.engine.tables;
    if (_selected != null && !tables.any((t) => t.name == _selected)) _selected = null;
    final list = ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _createTable,
                icon: const Icon(Icons.add),
                label: Text(l.newTable),
              ),
              OutlinedButton.icon(
                onPressed: _createLink,
                icon: const Icon(Icons.link),
                label: Text(l.manyToMany),
              ),
            ],
          ),
        ),
        if (tables.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(l.noTables)),
        for (final t in tables)
          ListTile(
            selected: t.name == _selected,
            leading: const Icon(Icons.table_chart_outlined),
            title: Text(t.name),
            subtitle: Text(l.columnsCount(t.columns.length)),
            onTap: () => setState(() => _selected = t.name),
          ),
      ],
    );
    final detail = _selected == null
        ? Center(child: Text(l.selectTable))
        : _TableDetail(
            key: ValueKey('$_selected/${widget.state.revision}'),
            def: db.engine.table(_selected!),
            all: tables,
            onAction: _do,
            onOpen: () => widget.onOpenTable(_selected!),
            onRenamed: (n) => _selected = n,
            onDropped: () => _selected = null,
          );
    final wide = MediaQuery.sizeOf(context).width >= 700;
    if (wide) {
      return Row(
        children: [
          SizedBox(width: 280, child: list),
          const VerticalDivider(width: 1),
          Expanded(child: detail),
        ],
      );
    }
    return _selected == null
        ? list
        : Column(
            children: [
              ListTile(
                leading: const Icon(Icons.arrow_back),
                title: Text(l.allTables),
                onTap: () => setState(() => _selected = null),
              ),
              Expanded(child: detail),
            ],
          );
  }
}

class _TableDetail extends StatelessWidget {
  const _TableDetail({
    super.key,
    required this.def,
    required this.all,
    required this.onAction,
    required this.onOpen,
    required this.onRenamed,
    required this.onDropped,
  });
  final TableDef def;
  final List<TableDef> all;
  final Future<void> Function(Future<void> Function()) onAction;
  final VoidCallback onOpen;
  final void Function(String) onRenamed;
  final VoidCallback onDropped;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final state = context.findAncestorStateOfType<_ExplorerPageState>()!;
    final db = state.db;
    return PageBody(
      children: [
        Row(
          children: [
            Expanded(child: Text(def.name, style: Theme.of(context).textTheme.headlineSmall)),
            FilledButton.tonalIcon(
              onPressed: onOpen,
              icon: const Icon(Icons.table_rows_outlined),
              label: Text(l.viewData),
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'rename') {
                  final n = await prompt(context, l.renameTable, initial: def.name);
                  if (n != null && n.trim().isNotEmpty && n.trim() != def.name) {
                    await onAction(() async {
                      await db.renameTable(def.name, n.trim());
                      onRenamed(n.trim());
                    });
                  }
                } else if (v == 'drop') {
                  final rows = await db.count(def.name);
                  if (!context.mounted) return;
                  final ok = await confirmByTyping(
                    context,
                    l.dropTable,
                    l.dropTableWarning(def.name, rows),
                    def.name,
                  );
                  if (ok) {
                    await onAction(() async {
                      await db.dropTable(def.name, confirmDataLoss: true);
                      onDropped();
                    });
                  }
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'rename', child: Text(l.renameTable)),
                PopupMenuItem(value: 'drop', child: Text(l.dropTable)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<ConflictPolicy>(
          initialValue: def.conflictPolicy,
          decoration: InputDecoration(labelText: l.conflictPolicy),
          items: [
            DropdownMenuItem(value: ConflictPolicy.fieldMerge, child: Text(l.policyFieldMerge)),
            DropdownMenuItem(value: ConflictPolicy.manual, child: Text(l.policyManual)),
            DropdownMenuItem(value: ConflictPolicy.lastWriterWins, child: Text(l.policyLww)),
          ],
          onChanged: (v) => onAction(() => db.updateTableOptions(def.name, conflictPolicy: v)),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: l.columns,
          icon: Icons.view_column_outlined,
          trailing: IconButton(
            tooltip: l.addColumn,
            icon: const Icon(Icons.add),
            onPressed: () async {
              final c = await showDialog<ColumnDef>(
                context: context,
                builder: (_) => ColumnDialog(tables: all),
              );
              if (c != null) await onAction(() => db.addColumn(def.name, c));
            },
          ),
          child: Column(
            children: [
              for (final c in def.columns)
                ListTile(
                  dense: true,
                  title: Text(c.name),
                  subtitle: Text(
                    [
                      fieldTypeLabel(context, c.type),
                      if (c.type == FieldType.decimal) '${c.scale} ${l.decimals}',
                      if (c.required) l.required,
                      if (c.unique) l.unique,
                      if (c.references != null)
                        '→ ${c.references!.table} (${c.references!.onDelete.name})',
                      if (c.merge != null) '${l.mergeStrategy}: ${c.merge!.name}',
                      if (c.allowedValues != null) c.allowedValues!.join(' | '),
                    ].join(' · '),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      switch (v) {
                        case 'edit':
                          final n = await showDialog<ColumnDef>(
                            context: context,
                            builder: (_) => ColumnDialog(tables: all, initial: c),
                          );
                          if (n == null) return;
                          if (n.name != c.name) {
                            await onAction(() => db.renameColumn(def.name, c.name, n.name));
                          }
                          final cur = db.engine.table(def.name).column(n.name);
                          if (cur != null && cur.toJson().toString() != n.toJson().toString()) {
                            await onAction(() => db.alterColumn(def.name, n));
                          }
                        case 'drop':
                          final ok = await confirmByTyping(
                            context,
                            l.dropColumn,
                            l.dropColumnWarning(c.name),
                            c.name,
                          );
                          if (ok) {
                            await onAction(
                              () => db.dropColumn(def.name, c.name, confirmDataLoss: true),
                            );
                          }
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'edit', child: Text(l.edit)),
                      PopupMenuItem(value: 'drop', child: Text(l.delete)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        SectionCard(
          title: l.indexes,
          icon: Icons.bolt_outlined,
          trailing: IconButton(
            tooltip: l.addIndex,
            icon: const Icon(Icons.add),
            onPressed: () async {
              final idx = await showDialog<IndexDef>(
                context: context,
                builder: (_) => _IndexDialog(def: def),
              );
              if (idx != null) await onAction(() => db.createIndex(def.name, idx));
            },
          ),
          child: def.indexes.isEmpty
              ? Text(l.noIndexes)
              : Column(
                  children: [
                    for (final i in def.indexes)
                      ListTile(
                        dense: true,
                        title: Text(i.name),
                        subtitle: Text(
                          '${i.columns.join(', ')}${i.unique ? ' · ${l.unique}' : ''}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => onAction(() => db.dropIndex(def.name, i.name)),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _IndexDialog extends StatefulWidget {
  const _IndexDialog({required this.def});
  final TableDef def;
  @override
  State<_IndexDialog> createState() => _IndexDialogState();
}

class _IndexDialogState extends State<_IndexDialog> {
  final _name = TextEditingController();
  final _cols = <String>{};
  bool _unique = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AlertDialog(
      title: Text(l.addIndex),
      content: SizedBox(
        width: 360,
        child: ListView(
          shrinkWrap: true,
          children: [
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: l.indexName),
            ),
            for (final c in widget.def.columns)
              CheckboxListTile(
                value: _cols.contains(c.name),
                title: Text(c.name),
                onChanged: (v) => setState(() => v! ? _cols.add(c.name) : _cols.remove(c.name)),
              ),
            SwitchListTile(
              value: _unique,
              title: Text(l.unique),
              onChanged: (v) => setState(() => _unique = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          onPressed: _cols.isEmpty
              ? null
              : () {
                  final n = _name.text.trim().isEmpty
                      ? 'idx_${_cols.join('_')}'
                      : _name.text.trim();
                  Navigator.pop(context, IndexDef(n, _cols.toList(), unique: _unique));
                },
          child: Text(l.create),
        ),
      ],
    );
  }
}

/// Edits one column definition.
class ColumnDialog extends StatefulWidget {
  const ColumnDialog({super.key, required this.tables, this.initial, this.firstColumn = false});
  final List<TableDef> tables;
  final ColumnDef? initial;
  final bool firstColumn;

  @override
  State<ColumnDialog> createState() => _ColumnDialogState();
}

class _ColumnDialogState extends State<ColumnDialog> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late FieldType _type = widget.initial?.type ?? FieldType.text;
  late bool _required = widget.initial?.required ?? false;
  late bool _unique = widget.initial?.unique ?? false;
  late int _scale = widget.initial?.scale ?? 2;
  late String? _ref = widget.initial?.references?.table;
  late OnDelete _onDelete = widget.initial?.references?.onDelete ?? OnDelete.restrict;
  late MergeStrategy? _merge = widget.initial?.merge;
  late final _default = TextEditingController(text: widget.initial?.defaultValue?.toString() ?? '');
  late final _allowed = TextEditingController(
    text: widget.initial?.allowedValues?.join(', ') ?? '',
  );
  String? _err;

  Object? _parseDefault() {
    final t = _default.text.trim();
    if (t.isEmpty) return null;
    return switch (_type) {
      FieldType.integer => int.tryParse(t) ?? (throw FormatException(t)),
      FieldType.boolean => t == 'true' || t == '1' || t.toLowerCase() == 'oui',
      _ => t,
    };
  }

  void _submit() {
    try {
      final allowed = _allowed.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final c = ColumnDef(
        _name.text.trim(),
        _type,
        required: _required,
        unique: _unique,
        scale: _scale,
        defaultValue: _parseDefault(),
        references: _type == FieldType.uuid && _ref != null
            ? ForeignKey(_ref!, onDelete: _onDelete)
            : null,
        merge: _merge,
        allowedValues: allowed.isEmpty ? null : allowed,
        label: widget.initial?.label,
        minValue: widget.initial?.minValue,
        maxValue: widget.initial?.maxValue,
        maxLength: widget.initial?.maxLength,
      );
      c.validateDefinition();
      Navigator.pop(context, c);
    } catch (e) {
      setState(() => _err = e is AnatechException ? e.message : context.l.invalidValue);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AlertDialog(
      title: Text(
        widget.firstColumn
            ? l.firstColumn
            : widget.initial == null
            ? l.addColumn
            : l.editColumn,
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                decoration: InputDecoration(labelText: l.columnName, helperText: l.identifierRules),
              ),
              DropdownButtonFormField<FieldType>(
                initialValue: _type,
                decoration: InputDecoration(labelText: l.type),
                items: [
                  for (final t in FieldType.values)
                    DropdownMenuItem(value: t, child: Text(fieldTypeLabel(context, t))),
                ],
                onChanged: (v) => setState(() => _type = v!),
              ),
              if (_type == FieldType.decimal)
                DropdownButtonFormField<int>(
                  initialValue: _scale,
                  decoration: InputDecoration(labelText: l.decimals),
                  items: [
                    for (var i = 0; i <= 6; i++) DropdownMenuItem(value: i, child: Text('$i')),
                  ],
                  onChanged: (v) => setState(() => _scale = v!),
                ),
              if (_type == FieldType.uuid) ...[
                DropdownButtonFormField<String?>(
                  initialValue: _ref,
                  decoration: InputDecoration(labelText: l.referencesTable),
                  items: [
                    DropdownMenuItem(value: null, child: Text(l.none)),
                    for (final t in widget.tables)
                      DropdownMenuItem(value: t.name, child: Text(t.name)),
                  ],
                  onChanged: (v) => setState(() => _ref = v),
                ),
                if (_ref != null)
                  DropdownButtonFormField<OnDelete>(
                    initialValue: _onDelete,
                    decoration: InputDecoration(labelText: l.onDelete),
                    items: [
                      DropdownMenuItem(value: OnDelete.restrict, child: Text(l.onDeleteRestrict)),
                      DropdownMenuItem(value: OnDelete.cascade, child: Text(l.onDeleteCascade)),
                      DropdownMenuItem(value: OnDelete.setNull, child: Text(l.onDeleteSetNull)),
                    ],
                    onChanged: (v) => setState(() => _onDelete = v!),
                  ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _required,
                title: Text(l.required),
                onChanged: (v) => setState(() => _required = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _unique,
                title: Text(l.unique),
                onChanged: (v) => setState(() => _unique = v),
              ),
              TextField(
                controller: _default,
                decoration: InputDecoration(labelText: l.defaultValue),
              ),
              if (_type == FieldType.text)
                TextField(
                  controller: _allowed,
                  decoration: InputDecoration(
                    labelText: l.allowedValues,
                    helperText: l.commaSeparated,
                  ),
                ),
              if (_type == FieldType.integer ||
                  _type == FieldType.decimal ||
                  _type == FieldType.text)
                DropdownButtonFormField<MergeStrategy?>(
                  initialValue: _merge,
                  decoration: InputDecoration(labelText: l.mergeStrategy, helperText: l.mergeHelp),
                  items: [
                    DropdownMenuItem(value: null, child: Text(l.mergeDefault)),
                    DropdownMenuItem(value: MergeStrategy.lastWriterWins, child: Text(l.mergeLww)),
                    DropdownMenuItem(value: MergeStrategy.manual, child: Text(l.mergeManual)),
                    if (_type != FieldType.text)
                      DropdownMenuItem(value: MergeStrategy.additive, child: Text(l.mergeAdditive)),
                  ],
                  onChanged: (v) => setState(() => _merge = v),
                ),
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
        FilledButton(onPressed: _submit, child: Text(l.ok)),
      ],
    );
  }
}
