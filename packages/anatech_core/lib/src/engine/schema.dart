import '../errors.dart';
import '../util/identifiers.dart';
import 'types.dart';

/// Referential action when the referenced record is deleted.
enum OnDelete {
  /// Deleting a referenced record fails (default, safest).
  restrict,

  /// Deleting a referenced record deletes referencing records.
  cascade,

  /// Deleting a referenced record clears the reference.
  setNull;

  String get sql => switch (this) {
        OnDelete.restrict => 'RESTRICT',
        OnDelete.cascade => 'CASCADE',
        OnDelete.setNull => 'SET NULL',
      };
}

/// How concurrent edits of the same field on two devices are reconciled.
/// See SYNC_ARCHITECTURE.md.
enum MergeStrategy {
  /// Keep both versions and ask a human (default for safety).
  manual,

  /// Highest hybrid-logical-clock wins (acceptable for labels, notes...).
  lastWriterWins,

  /// Numeric delta of each side is added (stock quantities, counters).
  additive,
}

/// Table-level conflict policy used when no column-level strategy applies.
enum ConflictPolicy {
  /// Any concurrent change to the same record is a conflict.
  manual,

  /// Concurrent changes to different fields merge; same field => column
  /// strategy (default manual).
  fieldMerge,

  /// Whole record: highest hybrid logical clock wins.
  lastWriterWins,
}

class ForeignKey {
  const ForeignKey(this.table, {this.onDelete = OnDelete.restrict});
  final String table;
  final OnDelete onDelete;

  Map<String, Object?> toJson() => {'table': table, 'onDelete': onDelete.name};
  factory ForeignKey.fromJson(Map<String, Object?> j) => ForeignKey(
        j['table'] as String,
        onDelete: OnDelete.values.byName(j['onDelete'] as String? ?? 'restrict'),
      );
}

class ColumnDef {
  const ColumnDef(
    this.name,
    this.type, {
    this.required = false,
    this.unique = false,
    this.defaultValue,
    this.scale = 2,
    this.maxLength,
    this.references,
    this.label,
    this.merge,
    this.minValue,
    this.maxValue,
    this.allowedValues,
  });

  final String name;
  final FieldType type;
  final bool required;
  final bool unique;

  /// Default value in API form (validated against [type]).
  final Object? defaultValue;

  /// Number of decimal places for [FieldType.decimal] (0..9).
  final int scale;
  final int? maxLength;

  /// Foreign key to another table's `_id`. Requires type text/uuid.
  final ForeignKey? references;
  final String? label;

  /// Sync merge strategy for this column; null => table policy.
  final MergeStrategy? merge;

  /// Inclusive numeric bounds (integer/decimal) enforced by validation.
  final num? minValue;
  final num? maxValue;

  /// Enumeration of allowed values (text columns).
  final List<String>? allowedValues;

  ColumnDef copyWith({
    String? name,
    FieldType? type,
    bool? required,
    bool? unique,
    Object? defaultValue,
    int? maxLength,
    String? label,
  }) =>
      ColumnDef(name ?? this.name, type ?? this.type,
          required: required ?? this.required,
          unique: unique ?? this.unique,
          defaultValue: defaultValue ?? this.defaultValue,
          scale: scale,
          maxLength: maxLength ?? this.maxLength,
          references: references,
          label: label ?? this.label,
          merge: merge,
          minValue: minValue,
          maxValue: maxValue,
          allowedValues: allowedValues);

  void validateDefinition() {
    Identifiers.validate(name, kind: 'column name');
    if (type == FieldType.decimal && (scale < 0 || scale > 9)) {
      invalidArg('Decimal scale must be between 0 and 9', {'column': name});
    }
    if (references != null &&
        type != FieldType.uuid &&
        type != FieldType.text) {
      invalidArg('A reference column must be of type uuid', {'column': name});
    }
    if (references != null) {
      Identifiers.validate(references!.table, kind: 'referenced table');
      if (references!.onDelete == OnDelete.setNull && required) {
        invalidArg('A required column cannot use onDelete: setNull',
            {'column': name});
      }
    }
    if (merge == MergeStrategy.additive &&
        type != FieldType.integer &&
        type != FieldType.decimal) {
      invalidArg('Additive merge requires an integer or decimal column',
          {'column': name});
    }
    if (defaultValue != null) {
      const ValueCodec()
          .encode(type, defaultValue, scale: scale, column: name);
    }
  }

  Map<String, Object?> toJson() => {
        'name': name,
        'type': type.name,
        if (required) 'required': true,
        if (unique) 'unique': true,
        if (defaultValue != null) 'default': defaultValue,
        if (type == FieldType.decimal) 'scale': scale,
        if (maxLength != null) 'maxLength': maxLength,
        if (references != null) 'references': references!.toJson(),
        if (label != null) 'label': label,
        if (merge != null) 'merge': merge!.name,
        if (minValue != null) 'min': minValue,
        if (maxValue != null) 'max': maxValue,
        if (allowedValues != null) 'allowed': allowedValues,
      };

  factory ColumnDef.fromJson(Map<String, Object?> j) => ColumnDef(
        j['name'] as String,
        FieldType.parse(j['type'] as String),
        required: j['required'] as bool? ?? false,
        unique: j['unique'] as bool? ?? false,
        defaultValue: j['default'],
        scale: j['scale'] as int? ?? 2,
        maxLength: j['maxLength'] as int?,
        references: j['references'] == null
            ? null
            : ForeignKey.fromJson((j['references'] as Map).cast()),
        label: j['label'] as String?,
        merge: j['merge'] == null
            ? null
            : MergeStrategy.values.byName(j['merge'] as String),
        minValue: j['min'] as num?,
        maxValue: j['max'] as num?,
        allowedValues: (j['allowed'] as List?)?.cast<String>(),
      );
}

class IndexDef {
  const IndexDef(this.name, this.columns, {this.unique = false});
  final String name;
  final List<String> columns;
  final bool unique;

  Map<String, Object?> toJson() =>
      {'name': name, 'columns': columns, if (unique) 'unique': true};
  factory IndexDef.fromJson(Map<String, Object?> j) => IndexDef(
      j['name'] as String, (j['columns'] as List).cast<String>(),
      unique: j['unique'] as bool? ?? false);
}

class TableDef {
  TableDef(
    this.name, {
    required List<ColumnDef> columns,
    List<IndexDef> indexes = const [],
    this.label,
    this.conflictPolicy = ConflictPolicy.fieldMerge,
    this.syncEnabled = true,
  })  : columns = List.unmodifiable(columns),
        indexes = List.unmodifiable(indexes);

  final String name;
  final List<ColumnDef> columns;
  final List<IndexDef> indexes;
  final String? label;
  final ConflictPolicy conflictPolicy;
  final bool syncEnabled;

  ColumnDef? column(String name) {
    for (final c in columns) {
      if (c.name == name) return c;
    }
    return null;
  }

  ColumnDef requireColumn(String name) =>
      column(name) ??
      (throw AnatechException(
          AnatechErrorCode.notFound, 'Unknown column "$name" in "${this.name}"',
          details: {'table': this.name, 'column': name}));

  void validateDefinition() {
    Identifiers.validate(name, kind: 'table name');
    final seen = <String>{};
    for (final c in columns) {
      c.validateDefinition();
      if (!seen.add(c.name.toLowerCase())) {
        invalidArg('Duplicate column "${c.name}"', {'table': name});
      }
    }
    final idxNames = <String>{};
    for (final i in indexes) {
      Identifiers.validate(i.name, kind: 'index name');
      if (!idxNames.add(i.name.toLowerCase())) {
        invalidArg('Duplicate index "${i.name}"');
      }
      if (i.columns.isEmpty) invalidArg('Index "${i.name}" has no column');
      for (final c in i.columns) {
        if (column(c) == null && !Identifiers.systemColumns.contains(c)) {
          invalidArg('Index "${i.name}" references unknown column "$c"');
        }
      }
    }
  }

  TableDef copyWith({
    String? name,
    List<ColumnDef>? columns,
    List<IndexDef>? indexes,
    String? label,
    ConflictPolicy? conflictPolicy,
  }) =>
      TableDef(name ?? this.name,
          columns: columns ?? this.columns,
          indexes: indexes ?? this.indexes,
          label: label ?? this.label,
          conflictPolicy: conflictPolicy ?? this.conflictPolicy,
          syncEnabled: syncEnabled);

  Map<String, Object?> toJson() => {
        'name': name,
        if (label != null) 'label': label,
        'conflictPolicy': conflictPolicy.name,
        'syncEnabled': syncEnabled,
        'columns': [for (final c in columns) c.toJson()],
        'indexes': [for (final i in indexes) i.toJson()],
      };

  factory TableDef.fromJson(Map<String, Object?> j) => TableDef(
        j['name'] as String,
        label: j['label'] as String?,
        conflictPolicy: ConflictPolicy.values
            .byName(j['conflictPolicy'] as String? ?? 'fieldMerge'),
        columns: [
          for (final c in (j['columns'] as List))
            ColumnDef.fromJson((c as Map).cast())
        ],
        indexes: [
          for (final i in (j['indexes'] as List? ?? const []))
            IndexDef.fromJson((i as Map).cast())
        ],
      )._withSync(j['syncEnabled'] as bool? ?? true);

  TableDef _withSync(bool s) => s == syncEnabled
      ? this
      : TableDef(name,
          columns: columns,
          indexes: indexes,
          label: label,
          conflictPolicy: conflictPolicy,
          syncEnabled: s);

  /// SQL for the STRICT table. Every table carries system columns.
  String createSql({String? overrideName}) {
    final q = Identifiers.q;
    final codec = const ValueCodec();
    final lines = <String>[
      '${q('_id')} TEXT PRIMARY KEY NOT NULL',
      '${q('_version')} INTEGER NOT NULL DEFAULT 1',
      '${q('_created_at')} TEXT NOT NULL',
      '${q('_updated_at')} TEXT NOT NULL',
      '${q('_hlc')} TEXT NOT NULL DEFAULT \'\'',
    ];
    for (final c in columns) {
      final b = StringBuffer('${q(c.name)} ${c.type.sqliteType}');
      if (c.required) b.write(' NOT NULL');
      if (c.unique) b.write(' UNIQUE');
      if (c.defaultValue != null) {
        final enc = codec.encode(c.type, c.defaultValue,
            scale: c.scale, column: c.name);
        b.write(' DEFAULT ${_sqlLiteral(enc)}');
      }
      if (c.type == FieldType.boolean) {
        b.write(' CHECK (${q(c.name)} IN (0, 1))');
      }
      if (c.references != null) {
        b.write(' REFERENCES ${q(c.references!.table)}(${q('_id')})'
            ' ON DELETE ${c.references!.onDelete.sql}');
      }
      if (c.type == FieldType.fileRef) {
        b.write(' REFERENCES ${q('_anatech_files')}(${q('id')})'
            ' ON DELETE RESTRICT');
      }
      lines.add(b.toString());
    }
    return 'CREATE TABLE ${q(overrideName ?? name)} (\n  ${lines.join(',\n  ')}\n) STRICT';
  }

  List<String> indexSql() => [
        for (final i in indexes)
          'CREATE ${i.unique ? 'UNIQUE ' : ''}INDEX ${Identifiers.q('${name}__${i.name}')} '
              'ON ${Identifiers.q(name)} (${i.columns.map(Identifiers.q).join(', ')})',
        // Foreign keys are always indexed: cheap and avoids full scans on
        // cascade / restrict checks.
        for (final c in columns)
          if (c.references != null || c.type == FieldType.fileRef)
            'CREATE INDEX ${Identifiers.q('${name}__fk_${c.name}')} '
                'ON ${Identifiers.q(name)} (${Identifiers.q(c.name)})',
      ];
}

String _sqlLiteral(Object? v) {
  if (v == null) return 'NULL';
  if (v is int) return '$v';
  if (v is String) return "'${v.replaceAll("'", "''")}'";
  invalidArg('Unsupported default value type ${v.runtimeType}');
}
