import 'dart:convert';

import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:material_ui/material_ui.dart';

import '../../state.dart';
import '../common.dart';

/// Paginated data grid with search, sort, create, edit, delete.
class RecordsPage extends StatefulWidget {
  const RecordsPage({super.key, required this.state, this.initialTable});
  final StudioState state;
  final String? initialTable;

  @override
  State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  static const pageSize = 50;
  late String? _table =
      widget.initialTable ?? (db.engine.tables.isEmpty ? null : db.engine.tables.first.name);
  final _search = TextEditingController();
  int _page = 0;
  Sort? _sort;
  QueryResult? _result;
  Object? _error;
  int _loadedRevision = -1;

  AnatechDb get db => widget.state.current!;

  Future<void> _load() async {
    final t = _table;
    if (t == null) return;
    try {
      final r = await db.query(
        t,
        Query(
          search: _search.text.trim().isEmpty ? null : _search.text.trim(),
          orderBy: _sort == null ? const [] : [_sort!],
          limit: pageSize,
          offset: _page * pageSize,
          withTotal: true,
        ),
      );
      if (mounted) {
        setState(() {
          _result = r;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _result = null;
          _error = e;
        });
      }
    }
  }

  void _goTo(int page) {
    setState(() => _page = page);
    _load();
  }

  Future<void> _edit([Record? r]) async {
    final def = db.engine.table(_table!);
    final values = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (_) => RecordDialog(db: db, def: def, record: r),
    );
    if (values == null || !mounted) return;
    try {
      if (r == null) {
        await db.insert(def.name, values);
      } else {
        await db.update(def.name, r.id, values, expectedVersion: r.version);
      }
    } catch (e) {
      if (mounted) await showError(context, e);
    }
    await _load();
  }

  Future<void> _delete(Record r) async {
    final l = context.l;
    if (!await confirm(
      context,
      l.deleteRecord,
      l.deleteRecordWarning,
      danger: true,
      confirmLabel: l.delete,
    )) {
      return;
    }
    try {
      await db.delete(_table!, r.id, expectedVersion: r.version);
    } catch (e) {
      if (mounted) await showError(context, e);
    }
    await _load();
  }

  String _display(ColumnDef c, Object? v) {
    if (v == null) return '';
    switch (c.type) {
      case FieldType.fileRef:
        return db.files.get(v as String)?.name ?? '⚠ $v';
      case FieldType.boolean:
        return v == true ? '✓' : '✗';
      case FieldType.json:
        return jsonEncode(v);
      case FieldType.blob:
        return '<${(v as List).length} B>';
      case FieldType.uuid:
        final s = v.toString();
        return s.length > 13 ? '…${s.substring(s.length - 8)}' : s;
      default:
        final s = v.toString();
        return s.length > 80 ? '${s.substring(0, 80)}…' : s;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final tables = db.engine.tables;
    if (_table == null || !tables.any((t) => t.name == _table)) {
      _table = tables.isEmpty ? null : tables.first.name;
    }
    if (_table == null) return Center(child: Text(l.noTables));
    if (_loadedRevision != widget.state.revision) {
      _loadedRevision = widget.state.revision;
      _load();
    }
    final def = db.engine.table(_table!);
    final total = _result?.total ?? 0;
    final pages = (total / pageSize).ceil().clamp(1, 1 << 30);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DropdownButton<String>(
                value: _table,
                items: [
                  for (final t in tables) DropdownMenuItem(value: t.name, child: Text(t.name)),
                ],
                onChanged: (v) => setState(() {
                  _table = v;
                  _page = 0;
                  _sort = null;
                  _load();
                }),
              ),
              SizedBox(
                width: 260,
                child: TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: l.search,
                    isDense: true,
                  ),
                  onSubmitted: (_) {
                    _page = 0;
                    _load();
                  },
                ),
              ),
              FilledButton.icon(
                key: const Key('records.add'),
                onPressed: () => _edit(),
                icon: const Icon(Icons.add),
                label: Text(l.addRecord),
              ),
              Text(l.recordsTotal(total)),
            ],
          ),
        ),
        if (_error != null)
          Padding(padding: const EdgeInsets.all(16), child: Text(errorText(context, _error!))),
        Expanded(
          child: _result == null
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      showCheckboxColumn: false,
                      sortColumnIndex: _sort == null
                          ? null
                          : def.columns.indexWhere((c) => c.name == _sort!.field),
                      sortAscending: !(_sort?.descending ?? false),
                      columns: [
                        for (final c in def.columns)
                          DataColumn(
                            label: Text(c.label ?? c.name),
                            onSort: c.type == FieldType.blob || c.type == FieldType.json
                                ? null
                                : (_, asc) => setState(() {
                                    _sort = Sort(c.name, descending: !asc);
                                    _load();
                                  }),
                          ),
                        DataColumn(label: Text(l.actions)),
                      ],
                      rows: [
                        for (final r in _result!.records)
                          DataRow(
                            onSelectChanged: (_) => _edit(r),
                            cells: [
                              for (final c in def.columns) DataCell(Text(_display(c, r[c.name]))),
                              DataCell(
                                IconButton(
                                  tooltip: l.delete,
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _delete(r),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              onPressed: _page == 0 ? null : () => _goTo(_page - 1),
              icon: const Icon(Icons.chevron_left),
            ),
            Text(l.pageOf(_page + 1, pages)),
            IconButton(
              onPressed: _page + 1 >= pages ? null : () => _goTo(_page + 1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ],
    );
  }
}

/// Form for one record. Returns the changed values (create: all values).
class RecordDialog extends StatefulWidget {
  const RecordDialog({super.key, required this.db, required this.def, this.record});
  final AnatechDb db;
  final TableDef def;
  final Record? record;

  @override
  State<RecordDialog> createState() => _RecordDialogState();
}

class _RecordDialogState extends State<RecordDialog> {
  final _ctrls = <String, TextEditingController>{};
  final _values = <String, Object?>{};
  String? _err;

  @override
  void initState() {
    super.initState();
    for (final c in widget.def.columns) {
      final v = widget.record?[c.name];
      _values[c.name] = v;
      if (_usesText(c)) {
        _ctrls[c.name] = TextEditingController(
          text: v == null ? '' : (c.type == FieldType.json ? jsonEncode(v) : v.toString()),
        );
      }
    }
  }

  bool _usesText(ColumnDef c) =>
      c.allowedValues == null &&
      !(c.type == FieldType.uuid && c.references != null) &&
      !const {FieldType.boolean, FieldType.fileRef, FieldType.blob}.contains(c.type);

  Map<String, Object?> _collect() {
    final out = <String, Object?>{};
    for (final c in widget.def.columns) {
      if (c.type == FieldType.blob) continue;
      Object? v;
      if (_usesText(c)) {
        final t = _ctrls[c.name]!.text;
        v = t.trim().isEmpty && c.type != FieldType.text
            ? null
            : switch (c.type) {
                FieldType.integer =>
                  int.tryParse(t.trim()) ??
                      (throw AnatechException(
                        AnatechErrorCode.validationFailed,
                        '${c.name}: ${context.l.invalidNumber}',
                      )),
                FieldType.json => jsonDecode(t),
                FieldType.decimal => t.trim().replaceAll(' ', '').replaceAll(',', '.'),
                _ => t,
              };
      } else {
        v = _values[c.name];
      }
      final before = widget.record?[c.name];
      if (widget.record == null || jsonEncode(before) != jsonEncode(v)) out[c.name] = v;
    }
    return out;
  }

  Widget _field(ColumnDef c) {
    final l = context.l;
    final label = '${c.label ?? c.name}${c.required ? ' *' : ''}';
    if (c.type == FieldType.blob) {
      return ListTile(title: Text(label), subtitle: Text(l.blobNotEditable));
    }
    if (c.type == FieldType.boolean) {
      return CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        tristate: !c.required,
        value: _values[c.name] as bool?,
        title: Text(label),
        onChanged: (v) => setState(() => _values[c.name] = v),
      );
    }
    if (c.allowedValues != null) {
      return DropdownButtonFormField<String?>(
        initialValue: _values[c.name] as String?,
        decoration: InputDecoration(labelText: label),
        items: [
          if (!c.required) DropdownMenuItem(value: null, child: Text(l.none)),
          for (final v in c.allowedValues!) DropdownMenuItem(value: v, child: Text(v)),
        ],
        onChanged: (v) => setState(() => _values[c.name] = v),
      );
    }
    if (c.type == FieldType.uuid && c.references != null) {
      return _RefPicker(
        db: widget.db,
        table: c.references!.table,
        label: label,
        value: _values[c.name] as String?,
        onChanged: (v) => setState(() => _values[c.name] = v),
      );
    }
    if (c.type == FieldType.fileRef) {
      final id = _values[c.name] as String?;
      final f = id == null ? null : widget.db.files.get(id);
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        subtitle: Text(f == null ? l.noFile : '${f.name} · ${formatBytes(f.size)}'),
        trailing: Wrap(
          children: [
            IconButton(
              tooltip: l.chooseFile,
              icon: const Icon(Icons.upload_file),
              onPressed: () async {
                final path = await pickInputFile();
                if (path == null || !mounted) return;
                final mf = await runTask(
                  context,
                  l.importingFile,
                  () => widget.db.importFile(path),
                );
                if (mf != null) setState(() => _values[c.name] = mf.id);
              },
            ),
            if (id != null && !c.required)
              IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => setState(() => _values[c.name] = null),
              ),
          ],
        ),
      );
    }
    final isDate = c.type == FieldType.date;
    return TextField(
      controller: _ctrls[c.name],
      maxLines: c.type == FieldType.json ? 4 : 1,
      keyboardType: switch (c.type) {
        FieldType.integer ||
        FieldType.decimal => const TextInputType.numberWithOptions(decimal: true, signed: true),
        _ => TextInputType.text,
      },
      decoration: InputDecoration(
        labelText: label,
        helperText: switch (c.type) {
          FieldType.date => 'AAAA-MM-JJ',
          FieldType.time => 'HH:MM:SS',
          FieldType.datetime => 'AAAA-MM-JJTHH:MM:SS',
          FieldType.decimal => l.decimalHelp(c.scale),
          _ => null,
        },
        suffixIcon: isDate
            ? IconButton(
                icon: const Icon(Icons.calendar_month),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2200),
                    initialDate: DateTime.tryParse(_ctrls[c.name]!.text) ?? DateTime.now(),
                  );
                  if (d != null) {
                    _ctrls[c.name]!.text = d.toIso8601String().substring(0, 10);
                  }
                },
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final r = widget.record;
    return AlertDialog(
      title: Text(r == null ? l.addRecord : l.editRecord),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final c in widget.def.columns)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: _field(c)),
              if (r != null)
                Text(
                  'ID ${r.id}\nv${r.version} · ${r.updatedAt}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              if (_err != null)
                Text(_err!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const Key('record.save'),
          onPressed: () {
            try {
              Navigator.pop(context, _collect());
            } on FormatException {
              setState(() => _err = l.invalidJson);
            } on AnatechException catch (e) {
              setState(() => _err = e.message);
            }
          },
          child: Text(l.save),
        ),
      ],
    );
  }
}

/// Chooses a record of [table] (shows the first text column as label).
class _RefPicker extends StatelessWidget {
  const _RefPicker({
    required this.db,
    required this.table,
    required this.label,
    this.value,
    required this.onChanged,
  });
  final AnatechDb db;
  final String table;
  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final def = db.engine.table(table);
    final display = def.columns.where((c) => c.type == FieldType.text).firstOrNull;
    return FutureBuilder<QueryResult>(
      future: db.query(table, const Query(limit: 500)),
      builder: (c, snap) {
        final recs = snap.data?.records ?? const <Record>[];
        final known = recs.any((r) => r.id == value);
        return DropdownButtonFormField<String?>(
          initialValue: known ? value : null,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: label,
            helperText: recs.length >= 500 ? c.l.first500 : null,
          ),
          items: [
            DropdownMenuItem(value: null, child: Text(c.l.none)),
            for (final r in recs)
              DropdownMenuItem(
                value: r.id,
                child: Text(
                  display == null
                      ? r.id
                      : '${r[display.name] ?? ''} (…${r.id.substring(r.id.length - 6)})',
                ),
              ),
          ],
          onChanged: onChanged,
        );
      },
    );
  }
}
