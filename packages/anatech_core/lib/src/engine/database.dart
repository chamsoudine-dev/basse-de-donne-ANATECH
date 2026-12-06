import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:meta/meta.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

import '../cache/lru_cache.dart';
import '../errors.dart';
import '../sync/hlc.dart';
import '../util/identifiers.dart';
import '../util/ids.dart';
import 'meta_schema.dart';
import 'query.dart';
import 'schema.dart';
import 'types.dart';

/// Options controlling how a database file is opened.
class OpenOptions {
  const OpenOptions({
    this.encryptionKey,
    this.cacheCapacity = 2000,
    this.readOnly = false,
    this.busyTimeout = const Duration(seconds: 5),
  });

  /// Passphrase for an encrypted database (SQLCipher v4 scheme). Never
  /// persisted by the engine.
  final String? encryptionKey;
  final int cacheCapacity;
  final bool readOnly;
  final Duration busyTimeout;
}

/// Low-level helpers to open SQLite files with the ANATECH cipher settings.
class SqliteFiles {
  static const cipherPragmas = "PRAGMA cipher = 'sqlcipher'; PRAGMA legacy = 4;";

  static String keyLiteral(String key) => "'${key.replaceAll("'", "''")}'";

  static bool? _cipherOk;

  /// Refuses to apply a key when the linked SQLite cannot encrypt: a plain
  /// SQLite ignores `PRAGMA key` and would write the data in clear.
  static void requireCipher() {
    if (_cipherOk ??= cipherLibraryVersion() != null) return;
    throw AnatechException(
      AnatechErrorCode.invalidState,
      'Encryption is unavailable: the SQLite library is not SQLite3 Multiple Ciphers. '
      'Add "hooks: user_defines: sqlite3: source: sqlite3mc" to the application pubspec.',
    );
  }

  /// Opens [path] and applies [key] (if any). Verifies the key immediately.
  static sql.Database open(
    String path, {
    String? key,
    bool readOnly = false,
    bool mustExist = true,
  }) {
    if (mustExist && !File(path).existsSync()) {
      throw AnatechException(AnatechErrorCode.notFound, 'Database file not found: $path');
    }
    final db = sql.sqlite3.open(
      path,
      mode: readOnly ? sql.OpenMode.readOnly : sql.OpenMode.readWriteCreate,
    );
    try {
      db.execute(cipherPragmas);
      if (key != null && key.isNotEmpty) {
        requireCipher();
        db.execute('PRAGMA key = ${keyLiteral(key)};');
      }
      db.select('SELECT count(*) FROM sqlite_schema');
    } on sql.SqliteException catch (e) {
      db.close();
      if (e.resultCode == 26) {
        throw AnatechException(
          AnatechErrorCode.wrongKey,
          key == null
              ? 'Database is encrypted or not a valid database'
              : 'Wrong encryption key or not a valid database',
          cause: e,
        );
      }
      throw mapSqlite(e);
    }
    return db;
  }

  /// Is the cipher library really the encryption-capable build?
  /// (Guards against silent fallback to a system SQLite, see ADR-0002.)
  static String? cipherLibraryVersion() {
    final db = sql.sqlite3.openInMemory();
    try {
      return db.select('SELECT sqlite3mc_version() AS v').first['v'] as String;
    } on sql.SqliteException {
      return null;
    } finally {
      db.close();
    }
  }
}

AnatechException mapSqlite(sql.SqliteException e, {String? context}) {
  final msg = context == null ? e.message : '$context: ${e.message}';
  switch (e.resultCode) {
    case 19: // SQLITE_CONSTRAINT
      return AnatechException(
        AnatechErrorCode.constraintViolation,
        msg,
        cause: e,
        details: {'sqlite': e.extendedResultCode},
      );
    case 5: // BUSY
    case 6: // LOCKED
      return AnatechException(AnatechErrorCode.locked, msg, cause: e);
    case 13: // FULL
      return AnatechException(AnatechErrorCode.io, 'Disk full: $msg', cause: e);
    case 10: // IOERR
    case 14: // CANTOPEN
      return AnatechException(AnatechErrorCode.io, msg, cause: e);
    case 11: // CORRUPT
    case 26: // NOTADB
      return AnatechException(AnatechErrorCode.corrupted, msg, cause: e);
    case 8: // READONLY
      return AnatechException(
        AnatechErrorCode.permissionDenied,
        'Database is read-only: $msg',
        cause: e,
      );
    default:
      return AnatechException(AnatechErrorCode.internal, msg, cause: e);
  }
}

class AuditEntry {
  AuditEntry(this.seq, this.ts, this.actor, this.action, this.target, this.details);
  final int seq;
  final String ts;
  final String actor;
  final String action;
  final String target;
  final Map<String, Object?> details;
}

class TableStats {
  TableStats(this.name, this.rows);
  final String name;
  final int rows;
}

class DatabaseStats {
  DatabaseStats({
    required this.fileBytes,
    required this.tables,
    required this.fileCount,
    required this.mediaBytes,
  });
  final int fileBytes;
  final List<TableStats> tables;
  final int fileCount;
  final int mediaBytes;
  int get totalRows => tables.fold(0, (a, t) => a + t.rows);
}

class IntegrityReport {
  IntegrityReport();
  final List<String> problems = [];
  final List<String> warnings = [];
  bool get ok => problems.isEmpty;
  Map<String, Object?> toJson() => {'ok': ok, 'problems': problems, 'warnings': warnings};
  @override
  String toString() => ok
      ? 'IntegrityReport(ok${warnings.isEmpty ? '' : ', ${warnings.length} warnings'})'
      : 'IntegrityReport(${problems.length} problems: ${problems.join('; ')})';
}

/// Change produced by a local write, before it is persisted to the log.
class _PendingChange {
  _PendingChange(
    this.table,
    this.recordId,
    this.op,
    this.before,
    this.after,
    this.baseHlc,
    this.hlc,
    this.flags,
  );
  final String? flags;
  final String table;
  final String recordId;
  final String op;
  final Map<String, Object?>? before;
  final Map<String, Object?>? after;
  final String baseHlc;
  final Hlc hlc;
}

/// The transactional ANATECH engine over a single SQLite database file.
///
/// All methods are synchronous and must be called from a single isolate.
/// Use the SDK (`anatech_sdk`) for an asynchronous API.
class AnatechDatabase {
  AnatechDatabase._(this._db, this.path, this.deviceId, OpenOptions options)
    : _cache = LruCache(options.cacheCapacity),
      readOnly = options.readOnly,
      clock = HlcClock(deviceId);

  /// Opens (creating if needed) the database file at [path].
  static AnatechDatabase open(
    String path, {
    required String deviceId,
    OpenOptions options = const OpenOptions(),
    bool create = false,
  }) {
    if (deviceId.isEmpty) invalidArg('deviceId must not be empty');
    final raw = SqliteFiles.open(
      path,
      key: options.encryptionKey,
      readOnly: options.readOnly,
      mustExist: !create,
    );
    try {
      raw.execute('PRAGMA busy_timeout = ${options.busyTimeout.inMilliseconds}');
      raw.execute('PRAGMA foreign_keys = ON');
      if (!options.readOnly) {
        raw.execute('PRAGMA journal_mode = WAL');
        // FULL: a committed transaction survives power loss, at a modest
        // write cost. Data integrity first (see ARCHITECTURE.md).
        raw.execute('PRAGMA synchronous = FULL');
      }
      raw.execute('PRAGMA trusted_schema = OFF');
      final db = AnatechDatabase._(raw, path, deviceId, options);
      if (!options.readOnly) MetaSchema.migrate(raw);
      MetaSchema.checkVersion(raw);
      db._loadCatalog();
      db._restoreClock();
      return db;
    } on sql.SqliteException catch (e) {
      raw.close();
      throw mapSqlite(e, context: 'Cannot open database');
    } catch (_) {
      raw.close();
      rethrow;
    }
  }

  final sql.Database _db;
  final String path;
  final String deviceId;
  final bool readOnly;
  final HlcClock clock;
  final LruCache<String, Record> _cache;
  final Map<String, TableDef> _catalog = {};
  final ValueCodec _codec = const ValueCodec();
  final List<_PendingChange> _pendingChanges = [];
  int _txDepth = 0;
  bool _closed = false;

  /// Actor recorded in the audit log (set by the SDK session layer).
  String actor = 'local';

  /// Called after each successful top-level commit with the affected tables.
  void Function(Set<String> tables)? onCommit;
  final Set<String> _touched = {};

  LruCache<String, Record> get cache => _cache;
  bool get isClosed => _closed;

  @internal
  sql.Database get raw {
    _checkOpen();
    return _db;
  }

  void _checkOpen() {
    if (_closed) {
      throw AnatechException(AnatechErrorCode.invalidState, 'Database is closed');
    }
  }

  void _checkWritable() {
    _checkOpen();
    if (readOnly) {
      throw AnatechException(AnatechErrorCode.permissionDenied, 'Database opened read-only');
    }
  }

  /// Flushes the WAL into the main file and closes the connection.
  void close() {
    if (_closed) return;
    if (_txDepth > 0) {
      throw AnatechException(AnatechErrorCode.invalidState, 'Cannot close inside a transaction');
    }
    try {
      if (!readOnly) _db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
    } on sql.SqliteException {
      // Another connection may still be reading; WAL stays consistent.
    }
    _db.close();
    _closed = true;
    _cache.clear();
  }

  /// Writes all WAL frames to the main database file.
  void checkpoint() {
    _checkOpen();
    _db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
  }

  // ---------------------------------------------------------------------------
  // Meta
  // ---------------------------------------------------------------------------

  String? getMeta(String key) {
    final r = raw.select('SELECT value FROM _anatech_meta WHERE key = ?', [key]);
    return r.isEmpty ? null : r.first['value'] as String?;
  }

  void setMeta(String key, String? value) {
    _checkWritable();
    if (value == null) {
      _db.execute('DELETE FROM _anatech_meta WHERE key = ?', [key]);
    } else {
      _db.execute(
        'INSERT INTO _anatech_meta(key, value) VALUES (?, ?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        [key, value],
      );
    }
  }

  /// When true, every write to a sync-enabled table is recorded in the
  /// change log used by ANATECH SYNC.
  bool get changeTrackingEnabled => getMeta('sync.tracking') == '1';

  set changeTrackingEnabled(bool v) {
    setMeta('sync.tracking', v ? '1' : '0');
    audit('sync.tracking', '', {'enabled': v});
  }

  void _restoreClock() {
    final r = _db.select('SELECT max(hlc) AS h FROM _anatech_changes');
    final h = r.first['h'] as String?;
    if (h != null && h.isNotEmpty) {
      clock.receive(Hlc.parse(h));
    }
  }

  // ---------------------------------------------------------------------------
  // Transactions
  // ---------------------------------------------------------------------------

  bool get inTransaction => _txDepth > 0;

  /// Runs [action] atomically. Nested calls use savepoints: an exception in a
  /// nested block rolls back only that block (if caught by the caller).
  T transaction<T>(T Function() action) {
    _checkWritable();
    if (_txDepth == 0) {
      _db.execute('BEGIN IMMEDIATE');
      _txDepth++;
      try {
        final result = action();
        _flushChanges();
        _db.execute('COMMIT');
        _txDepth--;
        final touched = Set<String>.of(_touched);
        _touched.clear();
        if (touched.isNotEmpty) onCommit?.call(touched);
        return result;
      } catch (e) {
        _txDepth--;
        _pendingChanges.clear();
        _touched.clear();
        if (!_db.autocommit) _db.execute('ROLLBACK');
        _cache.clear();
        _loadCatalog(); // schema changes in the transaction are undone too
        if (e is sql.SqliteException) throw mapSqlite(e);
        rethrow;
      }
    } else {
      final sp = 'sp_${_txDepth}_${DateTime.now().microsecondsSinceEpoch}';
      _db.execute('SAVEPOINT $sp');
      _txDepth++;
      final pendingMark = _pendingChanges.length;
      try {
        final result = action();
        _db.execute('RELEASE $sp');
        _txDepth--;
        return result;
      } catch (e) {
        _txDepth--;
        _pendingChanges.removeRange(pendingMark, _pendingChanges.length);
        _db.execute('ROLLBACK TO $sp');
        _db.execute('RELEASE $sp');
        _cache.clear();
        _loadCatalog();
        if (e is sql.SqliteException) throw mapSqlite(e);
        rethrow;
      }
    }
  }

  T _write<T>(T Function() action) => transaction(action);

  /// Structural changes that rebuild tables must run with foreign key
  /// enforcement off (SQLite rebuild procedure); integrity is verified with
  /// `PRAGMA foreign_key_check` before commit.
  T _structural<T>(T Function() action) {
    _checkWritable();
    if (_txDepth > 0) {
      throw AnatechException(
        AnatechErrorCode.invalidState,
        'Structural changes cannot run inside an open transaction',
      );
    }
    _db.execute('PRAGMA foreign_keys = OFF');
    try {
      return transaction(action);
    } finally {
      _db.execute('PRAGMA foreign_keys = ON');
    }
  }

  // ---------------------------------------------------------------------------
  // Catalog / schema management
  // ---------------------------------------------------------------------------

  void _loadCatalog() {
    _catalog.clear();
    for (final row in _db.select('SELECT name, def FROM _anatech_tables')) {
      final def = TableDef.fromJson(
        (jsonDecode(row['def'] as String) as Map).cast<String, Object?>(),
      );
      _catalog[def.name] = def;
    }
  }

  List<TableDef> get tables {
    _checkOpen();
    final l = _catalog.values.toList()..sort((a, b) => a.name.compareTo(b.name));
    return l;
  }

  bool hasTable(String name) => _catalog.containsKey(name);

  TableDef table(String name) {
    _checkOpen();
    return _catalog[name] ??
        (throw AnatechException(
          AnatechErrorCode.notFound,
          'Unknown table "$name"',
          details: {'table': name},
        ));
  }

  void _saveCatalog(TableDef def, {bool isNew = false}) {
    final now = nowIso();
    if (isNew) {
      _db.execute(
        'INSERT INTO _anatech_tables(name, def, created_at, updated_at) VALUES (?, ?, ?, ?)',
        [def.name, jsonEncode(def.toJson()), now, now],
      );
    } else {
      _db.execute('UPDATE _anatech_tables SET def = ?, updated_at = ? WHERE name = ?', [
        jsonEncode(def.toJson()),
        now,
        def.name,
      ]);
    }
    _catalog[def.name] = def;
    _cache.removeWhere((k) => k.startsWith('${def.name}/'));
  }

  void _checkReferences(TableDef def) {
    for (final c in def.columns) {
      final ref = c.references;
      if (ref == null) continue;
      if (ref.table != def.name && !_catalog.containsKey(ref.table)) {
        invalidArg('Column "${c.name}" references unknown table "${ref.table}"');
      }
    }
  }

  /// Creates a table. Fails if it already exists.
  TableDef createTable(TableDef def) {
    def.validateDefinition();
    return _write(() {
      if (_catalog.containsKey(def.name) || _sqliteObjectExists(def.name)) {
        throw AnatechException(
          AnatechErrorCode.alreadyExists,
          'Table "${def.name}" already exists',
          details: {'table': def.name},
        );
      }
      _checkReferences(def);
      _db.execute(def.createSql());
      for (final s in def.indexSql()) {
        _db.execute(s);
      }
      _saveCatalog(def, isNew: true);
      audit('table.create', def.name, {'columns': def.columns.length});
      return def;
    });
  }

  bool _sqliteObjectExists(String name) =>
      _db.select('SELECT 1 FROM sqlite_schema WHERE lower(name) = lower(?)', [name]).isNotEmpty;

  /// Creates a many-to-many junction table between [a] and [b].
  TableDef createManyToMany(String a, String b, {String? name}) {
    table(a);
    table(b);
    final n = name ?? '${a}_$b';
    final colA = '${a}_id', colB = a == b ? '${b}_id2' : '${b}_id';
    return createTable(
      TableDef(
        n,
        label: '$a ↔ $b',
        columns: [
          ColumnDef(
            colA,
            FieldType.uuid,
            required: true,
            references: ForeignKey(a, onDelete: OnDelete.cascade),
          ),
          ColumnDef(
            colB,
            FieldType.uuid,
            required: true,
            references: ForeignKey(b, onDelete: OnDelete.cascade),
          ),
        ],
        indexes: [
          IndexDef('pair', [colA, colB], unique: true),
        ],
      ),
    );
  }

  /// Adds a column. A required column needs a default value when the table
  /// already contains rows.
  TableDef addColumn(String tableName, ColumnDef column) {
    column.validateDefinition();
    final simple =
        !column.unique &&
        column.references == null &&
        column.type != FieldType.fileRef &&
        (!column.required || column.defaultValue != null);
    final run = simple ? _write<TableDef> : _structural<TableDef>;
    return run(() {
      final def = table(tableName);
      if (def.column(column.name) != null) {
        throw AnatechException(
          AnatechErrorCode.alreadyExists,
          'Column "${column.name}" already exists in "$tableName"',
        );
      }
      final next = def.copyWith(columns: [...def.columns, column]);
      next.validateDefinition();
      _checkReferences(next);
      if (simple) {
        final ddl = next.createSql();
        final colLine = ddl
            .split('\n')
            .map((l) => l.trim().replaceAll(RegExp(r',$'), ''))
            .firstWhere((l) => l.startsWith(Identifiers.q(column.name)));
        _db.execute('ALTER TABLE ${Identifiers.q(tableName)} ADD COLUMN $colLine');
        _saveCatalog(next);
      } else {
        if (column.required && column.defaultValue == null && count(tableName) > 0) {
          throw AnatechException(
            AnatechErrorCode.validationFailed,
            'Cannot add required column "${column.name}" without a default '
            'value to a non-empty table',
          );
        }
        _rebuildTable(def, next, {for (final c in def.columns) c.name: Identifiers.q(c.name)});
      }
      audit('column.add', '$tableName.${column.name}', column.toJson());
      return _catalog[tableName]!;
    });
  }

  /// Renames a column, preserving data.
  TableDef renameColumn(String tableName, String from, String to) {
    Identifiers.validate(to, kind: 'column name');
    return _write(() {
      final def = table(tableName);
      def.requireColumn(from);
      if (def.column(to) != null) {
        throw AnatechException(AnatechErrorCode.alreadyExists, 'Column "$to" already exists');
      }
      _db.execute(
        'ALTER TABLE ${Identifiers.q(tableName)} RENAME COLUMN '
        '${Identifiers.q(from)} TO ${Identifiers.q(to)}',
      );
      final next = def.copyWith(
        columns: [for (final c in def.columns) c.name == from ? c.copyWith(name: to) : c],
        indexes: [
          for (final i in def.indexes)
            IndexDef(i.name, [for (final c in i.columns) c == from ? to : c], unique: i.unique),
        ],
      );
      _saveCatalog(next);
      audit('column.rename', '$tableName.$from', {'to': to});
      return next;
    });
  }

  /// Drops a column. Destroys data: requires [confirmDataLoss].
  TableDef dropColumn(String tableName, String column, {bool confirmDataLoss = false}) {
    return _structural(() {
      final def = table(tableName);
      def.requireColumn(column);
      final nonNull =
          _db
                  .select(
                    'SELECT count(*) AS n FROM ${Identifiers.q(tableName)} '
                    'WHERE ${Identifiers.q(column)} IS NOT NULL',
                  )
                  .first['n']
              as int;
      if (nonNull > 0 && !confirmDataLoss) {
        throw AnatechException(
          AnatechErrorCode.confirmationRequired,
          'Dropping "$tableName.$column" would delete $nonNull values. '
          'Pass confirmDataLoss: true after backing up.',
          details: {'values': nonNull},
        );
      }
      final next = def.copyWith(
        columns: def.columns.where((c) => c.name != column).toList(),
        indexes: def.indexes.where((i) => !i.columns.contains(column)).toList(),
      );
      _rebuildTable(def, next, {for (final c in next.columns) c.name: Identifiers.q(c.name)});
      audit('column.drop', '$tableName.$column', {'lostValues': nonNull});
      return _catalog[tableName]!;
    });
  }

  /// Changes a column definition (type, constraints, reference...).
  ///
  /// Every existing value is converted and validated first; if any value
  /// cannot be converted, nothing is changed and the error lists the
  /// offending rows.
  TableDef alterColumn(String tableName, ColumnDef newDef) {
    newDef.validateDefinition();
    return _structural(() {
      final def = table(tableName);
      final old = def.requireColumn(newDef.name);
      final next = def.copyWith(
        columns: [for (final c in def.columns) c.name == newDef.name ? newDef : c],
      );
      next.validateDefinition();
      _checkReferences(next);
      // Convert values in place before rebuild (inside the transaction).
      if (old.type != newDef.type || old.scale != newDef.scale) {
        final bad = <String>[];
        final rows = _db.select(
          'SELECT _id, ${Identifiers.q(old.name)} AS v FROM ${Identifiers.q(tableName)}',
        );
        final converted = <String, Object?>{};
        for (final r in rows) {
          final api = _codec.decode(old.type, r['v'], scale: old.scale);
          try {
            converted[r['_id'] as String] = _codec.encode(
              newDef.type,
              api is bool ? (api ? 1 : 0) : api,
              scale: newDef.scale,
              lenient: true,
              column: newDef.name,
            );
          } on AnatechException {
            if (bad.length < 20) bad.add(r['_id'] as String);
          }
        }
        if (bad.isNotEmpty) {
          throw AnatechException(
            AnatechErrorCode.validationFailed,
            'Some values of "${old.name}" cannot be converted to ${newDef.type.name}',
            details: {'recordIds': bad},
          );
        }
        _rebuildTable(def, next, {
          for (final c in def.columns)
            if (c.name != newDef.name) c.name: Identifiers.q(c.name),
        });
        final st = _db.prepare(
          'UPDATE ${Identifiers.q(tableName)} SET '
          '${Identifiers.q(newDef.name)} = ? WHERE _id = ?',
        );
        try {
          for (final e in converted.entries) {
            st.execute([e.value, e.key]);
          }
        } finally {
          st.close();
        }
        _validateRequired(next);
      } else {
        _rebuildTable(def, next, {for (final c in def.columns) c.name: Identifiers.q(c.name)});
      }
      _cache.removeWhere((k) => k.startsWith('$tableName/'));
      audit('column.alter', '$tableName.${newDef.name}', {
        'from': old.toJson(),
        'to': newDef.toJson(),
      });
      return _catalog[tableName]!;
    });
  }

  void _validateRequired(TableDef def) {
    for (final c in def.columns.where((c) => c.required)) {
      final n =
          _db
                  .select(
                    'SELECT count(*) AS n FROM ${Identifiers.q(def.name)} '
                    'WHERE ${Identifiers.q(c.name)} IS NULL',
                  )
                  .first['n']
              as int;
      if (n > 0) {
        throw AnatechException(
          AnatechErrorCode.validationFailed,
          '$n rows have no value for required column "${c.name}"',
        );
      }
    }
  }

  /// SQLite "12-step" table rebuild, run inside the current transaction.
  /// Foreign keys are checked explicitly before commit.
  void _rebuildTable(TableDef oldDef, TableDef newDef, Map<String, String> copyExprs) {
    final tmp = '_anatech_rebuild_${newDef.name}';
    _db.execute(newDef.createSql(overrideName: tmp));
    final sys = ['_id', '_version', '_created_at', '_updated_at', '_hlc'];
    final cols = [...sys, ...copyExprs.keys];
    final exprs = [...sys.map(Identifiers.q), ...copyExprs.values];
    _db.execute(
      'INSERT INTO ${Identifiers.q(tmp)} '
      '(${cols.map(Identifiers.q).join(', ')}) '
      'SELECT ${exprs.join(', ')} FROM ${Identifiers.q(oldDef.name)}',
    );
    // legacy_alter_table=ON keeps other tables' FK text pointing at the
    // original name while we swap (SQLite rebuild procedure).
    _db.execute('PRAGMA legacy_alter_table = ON');
    try {
      _db.execute('DROP TABLE ${Identifiers.q(oldDef.name)}');
      _db.execute(
        'ALTER TABLE ${Identifiers.q(tmp)} RENAME TO '
        '${Identifiers.q(newDef.name)}',
      );
    } finally {
      _db.execute('PRAGMA legacy_alter_table = OFF');
    }
    for (final s in newDef.indexSql()) {
      _db.execute(s);
    }
    final fk = _db.select('PRAGMA foreign_key_check');
    if (fk.isNotEmpty) {
      throw AnatechException(
        AnatechErrorCode.constraintViolation,
        'Change would break ${fk.length} references',
        details: {'first': fk.first.toString()},
      );
    }
    _saveCatalog(newDef);
  }

  TableDef renameTable(String from, String to) {
    Identifiers.validate(to, kind: 'table name');
    return _write(() {
      final def = table(from);
      if (_catalog.containsKey(to) || _sqliteObjectExists(to)) {
        throw AnatechException(AnatechErrorCode.alreadyExists, 'Table "$to" already exists');
      }
      // Modern ALTER TABLE RENAME also rewrites FK references in other tables.
      _db.execute('ALTER TABLE ${Identifiers.q(from)} RENAME TO ${Identifiers.q(to)}');
      for (final idx in _db.select(
        "SELECT name FROM sqlite_schema WHERE type = 'index' AND tbl_name = ? AND sql IS NOT NULL",
        [to],
      )) {
        final n = idx['name'] as String;
        if (n.startsWith('${from}__')) {
          final s =
              _db.select('SELECT sql FROM sqlite_schema WHERE name = ?', [n]).first['sql']
                  as String;
          _db.execute('DROP INDEX ${Identifiers.q(n)}');
          final nn = '${to}__${n.substring(from.length + 2)}';
          _db.execute(s.replaceFirst(Identifiers.q(n), Identifiers.q(nn)));
        }
      }
      _db.execute('DELETE FROM _anatech_tables WHERE name = ?', [from]);
      _catalog.remove(from);
      final next = def.copyWith(name: to);
      _saveCatalog(next, isNew: true);
      // Update references held in other tables' catalog entries.
      for (final other in _catalog.values.toList()) {
        if (other.columns.any((c) => c.references?.table == from)) {
          _saveCatalog(
            other.copyWith(
              columns: [
                for (final c in other.columns)
                  c.references?.table == from
                      ? ColumnDef(
                          c.name,
                          c.type,
                          required: c.required,
                          unique: c.unique,
                          defaultValue: c.defaultValue,
                          scale: c.scale,
                          maxLength: c.maxLength,
                          references: ForeignKey(to, onDelete: c.references!.onDelete),
                          label: c.label,
                          merge: c.merge,
                          minValue: c.minValue,
                          maxValue: c.maxValue,
                          allowedValues: c.allowedValues,
                        )
                      : c,
              ],
            ),
          );
        }
      }
      _db.execute('UPDATE _anatech_file_links SET table_name = ? WHERE table_name = ?', [to, from]);
      _cache.clear();
      audit('table.rename', from, {'to': to});
      return next;
    });
  }

  /// Drops a table and its rows. Requires [confirmDataLoss] when not empty.
  /// Refused while other tables reference it.
  void dropTable(String name, {bool confirmDataLoss = false}) {
    _write(() {
      table(name);
      final referencing = _catalog.values
          .where((t) => t.name != name && t.columns.any((c) => c.references?.table == name))
          .map((t) => t.name)
          .toList();
      if (referencing.isNotEmpty) {
        throw AnatechException(
          AnatechErrorCode.constraintViolation,
          'Table "$name" is referenced by: ${referencing.join(', ')}',
          details: {'referencedBy': referencing},
        );
      }
      final rows = count(name);
      if (rows > 0 && !confirmDataLoss) {
        throw AnatechException(
          AnatechErrorCode.confirmationRequired,
          'Dropping "$name" would delete $rows records. Pass confirmDataLoss: true after backing up.',
          details: {'rows': rows},
        );
      }
      _db.execute('DROP TABLE ${Identifiers.q(name)}');
      _db.execute('DELETE FROM _anatech_tables WHERE name = ?', [name]);
      _db.execute('DELETE FROM _anatech_file_links WHERE table_name = ?', [name]);
      _catalog.remove(name);
      _cache.removeWhere((k) => k.startsWith('$name/'));
      audit('table.drop', name, {'lostRows': rows});
    });
  }

  TableDef createIndex(String tableName, IndexDef index) {
    return _write(() {
      final def = table(tableName);
      final next = def.copyWith(indexes: [...def.indexes, index]);
      next.validateDefinition();
      _db.execute(
        'CREATE ${index.unique ? 'UNIQUE ' : ''}INDEX '
        '${Identifiers.q('${tableName}__${index.name}')} ON ${Identifiers.q(tableName)} '
        '(${index.columns.map(Identifiers.q).join(', ')})',
      );
      _saveCatalog(next);
      audit('index.create', '$tableName.${index.name}', index.toJson());
      return next;
    });
  }

  TableDef dropIndex(String tableName, String indexName) {
    return _write(() {
      final def = table(tableName);
      if (!def.indexes.any((i) => i.name == indexName)) {
        throw AnatechException(AnatechErrorCode.notFound, 'Unknown index "$indexName"');
      }
      _db.execute('DROP INDEX IF EXISTS ${Identifiers.q('${tableName}__$indexName')}');
      final next = def.copyWith(indexes: def.indexes.where((i) => i.name != indexName).toList());
      _saveCatalog(next);
      audit('index.drop', '$tableName.$indexName', const {});
      return next;
    });
  }

  /// Updates presentation and sync metadata (label, conflict policy).
  TableDef updateTableOptions(String tableName, {String? label, ConflictPolicy? conflictPolicy}) {
    return _write(() {
      final next = table(tableName).copyWith(label: label, conflictPolicy: conflictPolicy);
      _saveCatalog(next);
      return next;
    });
  }

  // ---------------------------------------------------------------------------
  // Records
  // ---------------------------------------------------------------------------

  Map<String, Object?> _encodeValues(
    TableDef def,
    Map<String, Object?> values, {
    required bool isInsert,
    bool lenient = false,
  }) {
    final out = <String, Object?>{};
    for (final e in values.entries) {
      if (Identifiers.systemColumns.contains(e.key)) {
        invalidArg('System column "${e.key}" cannot be written');
      }
      final col = def.column(e.key);
      if (col == null) {
        throw AnatechException(
          AnatechErrorCode.validationFailed,
          'Unknown column "${e.key}" in "${def.name}"',
          details: {'column': e.key, 'table': def.name},
        );
      }
      out[e.key] = _validateValue(col, e.value, lenient: lenient);
    }
    if (isInsert) {
      for (final c in def.columns) {
        if (!out.containsKey(c.name) && c.defaultValue != null) {
          out[c.name] = _codec.encode(c.type, c.defaultValue, scale: c.scale, column: c.name);
        }
        if (c.required && out[c.name] == null) {
          throw AnatechException(
            AnatechErrorCode.validationFailed,
            'Column "${c.name}" is required',
            details: {'column': c.name, 'table': def.name},
          );
        }
      }
    }
    return out;
  }

  Object? _validateValue(ColumnDef col, Object? value, {bool lenient = false}) {
    if (value is String &&
        (col.type != FieldType.text ? value.isEmpty : col.required && value.trim().isEmpty)) {
      // Blank values are "no value": a required text column cannot be blank.
      value = null;
    }
    if (value == null) {
      if (col.required) {
        throw AnatechException(
          AnatechErrorCode.validationFailed,
          'Column "${col.name}" is required',
          details: {'column': col.name},
        );
      }
      return null;
    }
    final enc = _codec.encode(
      col.type,
      value,
      scale: col.scale,
      lenient: lenient,
      column: col.name,
    );
    Never fail(String why) => throw AnatechException(
      AnatechErrorCode.validationFailed,
      'Column "${col.name}": $why',
      details: {'column': col.name, 'value': '$value'},
    );
    if (col.maxLength != null && enc is String && enc.length > col.maxLength!) {
      fail('longer than ${col.maxLength} characters');
    }
    if (col.allowedValues != null && enc is String && !col.allowedValues!.contains(enc)) {
      fail('must be one of ${col.allowedValues!.join(', ')}');
    }
    if (enc is int && (col.minValue != null || col.maxValue != null)) {
      final numeric = col.type == FieldType.decimal ? enc / _pow10(col.scale) : enc.toDouble();
      if (col.minValue != null && numeric < col.minValue!) {
        fail('must be >= ${col.minValue}');
      }
      if (col.maxValue != null && numeric > col.maxValue!) {
        fail('must be <= ${col.maxValue}');
      }
    }
    return enc;
  }

  static int _pow10(int s) {
    var r = 1;
    for (var i = 0; i < s; i++) {
      r *= 10;
    }
    return r;
  }

  Record _decodeRow(TableDef def, sql.Row row) {
    final values = <String, Object?>{};
    for (final c in def.columns) {
      values[c.name] = _codec.decode(c.type, row[c.name], scale: c.scale);
    }
    return Record(
      id: row['_id'] as String,
      version: row['_version'] as int,
      createdAt: row['_created_at'] as String,
      updatedAt: row['_updated_at'] as String,
      values: values,
    );
  }

  /// Inserts a record and returns it. [id] may be supplied (UUID) for
  /// idempotent imports; otherwise a new UUID v7 is generated.
  Record insert(String tableName, Map<String, Object?> values, {String? id, bool lenient = false}) {
    _checkWritable();
    final def = table(tableName);
    final enc = _encodeValues(def, values, isInsert: true, lenient: lenient);
    final rid = id == null ? newId() : _checkId(id);
    return _write(() {
      final now = nowIso();
      final hlc = clock.tick();
      final cols = ['_id', '_version', '_created_at', '_updated_at', '_hlc', ...enc.keys];
      _db.execute(
        'INSERT INTO ${Identifiers.q(tableName)} (${cols.map(Identifiers.q).join(', ')}) '
        'VALUES (${List.filled(cols.length, '?').join(', ')})',
        [rid, 1, now, now, hlc.toString(), ...enc.values],
      );
      _touched.add(tableName);
      final rec = get(tableName, rid)!;
      _trackChange(def, rid, 'insert', null, _storedValues(def, rid), '', hlc);
      return rec;
    });
  }

  String _checkId(String id) {
    if (!isUuid(id)) invalidArg('Record id must be a UUID: "$id"');
    return id.toLowerCase();
  }

  Map<String, Object?> _storedValues(TableDef def, String id) {
    final r = _db.select('SELECT * FROM ${Identifiers.q(def.name)} WHERE _id = ?', [id]);
    if (r.isEmpty) return {};
    return {for (final c in def.columns) c.name: _jsonSafe(r.first[c.name])};
  }

  static Object? _jsonSafe(Object? v) => v is List<int> ? {'\$b64': base64Encode(v)} : v;

  /// Updates the given columns. With [expectedVersion], fails with
  /// [AnatechErrorCode.versionConflict] if the record changed meanwhile.
  Record update(
    String tableName,
    String id,
    Map<String, Object?> changes, {
    int? expectedVersion,
    bool lenient = false,
  }) {
    _checkWritable();
    final def = table(tableName);
    final enc = _encodeValues(def, changes, isInsert: false, lenient: lenient);
    return _write(() {
      final cur = _db.select('SELECT * FROM ${Identifiers.q(tableName)} WHERE _id = ?', [id]);
      if (cur.isEmpty) {
        throw AnatechException(
          AnatechErrorCode.notFound,
          'Record "$id" not found in "$tableName"',
          details: {'table': tableName, 'id': id},
        );
      }
      final row = cur.first;
      final version = row['_version'] as int;
      if (expectedVersion != null && expectedVersion != version) {
        throw AnatechException(
          AnatechErrorCode.versionConflict,
          'Record "$id" was modified (version $version, expected $expectedVersion)',
          details: {'current': version, 'expected': expectedVersion},
        );
      }
      final changed = <String, Object?>{};
      final before = <String, Object?>{};
      for (final e in enc.entries) {
        final old = row[e.key];
        if (!_sameStored(old, e.value)) {
          changed[e.key] = e.value;
          before[e.key] = _jsonSafe(old);
        }
      }
      if (changed.isEmpty) return _decodeRow(def, row);
      final hlc = clock.tick();
      final now = nowIso();
      _db.execute(
        'UPDATE ${Identifiers.q(tableName)} SET '
        '${changed.keys.map((k) => '${Identifiers.q(k)} = ?').join(', ')}, '
        '_version = _version + 1, _updated_at = ?, _hlc = ? WHERE _id = ?',
        [...changed.values, now, hlc.toString(), id],
      );
      _cache.remove('$tableName/$id');
      _touched.add(tableName);
      _trackChange(
        def,
        id,
        'update',
        before,
        changed.map((k, v) => MapEntry(k, _jsonSafe(v))),
        row['_hlc'] as String,
        hlc,
      );
      return get(tableName, id)!;
    });
  }

  static bool _sameStored(Object? a, Object? b) {
    if (a is List<int> && b is List<int>) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) return false;
      }
      return true;
    }
    return a == b;
  }

  /// Deletes a record (and its file links). Referential actions of other
  /// tables apply (restrict / cascade / set null).
  void delete(String tableName, String id, {int? expectedVersion}) {
    _checkWritable();
    final def = table(tableName);
    _write(() {
      final cur = _db.select(
        'SELECT _version, _hlc FROM ${Identifiers.q(tableName)} WHERE _id = ?',
        [id],
      );
      if (cur.isEmpty) {
        throw AnatechException(AnatechErrorCode.notFound, 'Record "$id" not found in "$tableName"');
      }
      if (expectedVersion != null && cur.first['_version'] != expectedVersion) {
        throw AnatechException(
          AnatechErrorCode.versionConflict,
          'Record "$id" was modified',
          details: {'current': cur.first['_version']},
        );
      }
      final before = _storedValues(def, id);
      final cascaded = _captureCascade(tableName, id);
      _db.execute('DELETE FROM ${Identifiers.q(tableName)} WHERE _id = ?', [id]);
      _db.execute('DELETE FROM _anatech_file_links WHERE table_name = ? AND record_id = ?', [
        tableName,
        id,
      ]);
      _cache.remove('$tableName/$id');
      _touched.add(tableName);
      _trackChange(def, id, 'delete', before, null, cur.first['_hlc'] as String, clock.tick());
      for (final c in cascaded) {
        _cache.remove('${c.$1}/${c.$2}');
        _touched.add(c.$1);
      }
    });
  }

  /// Records that will be removed by ON DELETE CASCADE (for cache and change
  /// log consistency).
  List<(String, String)> _captureCascade(String tableName, String id) {
    final out = <(String, String)>[];
    void walk(String t, String rid, int depth) {
      if (depth > 16) return;
      for (final other in _catalog.values) {
        for (final c in other.columns) {
          if (c.references?.table == t && c.references!.onDelete == OnDelete.cascade) {
            final rows = _db.select(
              'SELECT _id, _hlc FROM ${Identifiers.q(other.name)} WHERE ${Identifiers.q(c.name)} = ?',
              [rid],
            );
            for (final r in rows) {
              final cid = r['_id'] as String;
              out.add((other.name, cid));
              _trackChange(
                other,
                cid,
                'delete',
                _storedValues(other, cid),
                null,
                r['_hlc'] as String,
                clock.tick(),
              );
              walk(other.name, cid, depth + 1);
            }
          }
        }
      }
    }

    walk(tableName, id, 0);
    return out;
  }

  T _read<T>(T Function() action) {
    _checkOpen();
    try {
      return action();
    } on sql.SqliteException catch (e) {
      throw mapSqlite(e);
    }
  }

  Record? get(String tableName, String id) => _read(() => _get(tableName, id));

  Record? _get(String tableName, String id) {
    final key = '$tableName/$id';
    final c = _cache.get(key);
    if (c != null) return c;
    final def = table(tableName);
    final r = _db.select('SELECT * FROM ${Identifiers.q(tableName)} WHERE _id = ?', [id]);
    if (r.isEmpty) return null;
    final rec = _decodeRow(def, r.first);
    _cache.put(key, rec);
    return rec;
  }

  (String, List<Object?>) _whereClause(TableDef def, Query q) {
    final parts = <String>[];
    final args = <Object?>[];
    for (final f in q.where) {
      final isSys = Identifiers.systemColumns.contains(f.field);
      final col = isSys ? null : def.requireColumn(f.field);
      final c = Identifiers.q(f.field);
      Object? enc(Object? v) => col == null
          ? v
          : _codec.encode(col.type, v, scale: col.scale, column: col.name, lenient: true);
      String like(String v) =>
          v.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
      switch (f.op) {
        case FilterOp.eq:
          if (f.value == null) {
            parts.add('$c IS NULL');
          } else {
            parts.add('$c = ?');
            args.add(enc(f.value));
          }
        case FilterOp.ne:
          if (f.value == null) {
            parts.add('$c IS NOT NULL');
          } else {
            parts.add('($c IS NULL OR $c <> ?)');
            args.add(enc(f.value));
          }
        case FilterOp.lt:
          parts.add('$c < ?');
          args.add(enc(f.value));
        case FilterOp.lte:
          parts.add('$c <= ?');
          args.add(enc(f.value));
        case FilterOp.gt:
          parts.add('$c > ?');
          args.add(enc(f.value));
        case FilterOp.gte:
          parts.add('$c >= ?');
          args.add(enc(f.value));
        case FilterOp.contains:
          parts.add("$c LIKE ? ESCAPE '\\'");
          args.add('%${like('${f.value}')}%');
        case FilterOp.startsWith:
          parts.add("$c LIKE ? ESCAPE '\\'");
          args.add('${like('${f.value}')}%');
        case FilterOp.endsWith:
          parts.add("$c LIKE ? ESCAPE '\\'");
          args.add('%${like('${f.value}')}');
        case FilterOp.inList:
          final list = (f.value as List?) ?? const [];
          if (list.isEmpty) {
            parts.add('0');
          } else {
            parts.add('$c IN (${List.filled(list.length, '?').join(', ')})');
            args.addAll(list.map(enc));
          }
        case FilterOp.isNull:
          parts.add('$c IS NULL');
        case FilterOp.isNotNull:
          parts.add('$c IS NOT NULL');
      }
    }
    final s = q.search?.trim();
    if (s != null && s.isNotEmpty) {
      final textCols = def.columns
          .where((c) => c.type == FieldType.text || c.type == FieldType.json)
          .toList();
      if (textCols.isEmpty) {
        parts.add('0');
      } else {
        final esc = s.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
        parts.add(
          '(${textCols.map((c) => "${Identifiers.q(c.name)} LIKE ? ESCAPE '\\'").join(' OR ')})',
        );
        args.addAll(List.filled(textCols.length, '%$esc%'));
      }
    }
    return (parts.isEmpty ? '' : ' WHERE ${parts.join(' AND ')}', args);
  }

  QueryResult query(String tableName, [Query q = const Query()]) =>
      _read(() => _query(tableName, q));

  QueryResult _query(String tableName, Query q) {
    q.check();
    final def = table(tableName);
    final (where, args) = _whereClause(def, q);
    final order = q.orderBy.isEmpty
        ? ' ORDER BY _created_at, _id'
        : ' ORDER BY ${q.orderBy.map((s) {
            if (!Identifiers.systemColumns.contains(s.field)) {
              def.requireColumn(s.field);
            }
            return '${Identifiers.q(s.field)}${s.descending ? ' DESC' : ''}';
          }).join(', ')}, _id';
    final rows = _db.select(
      'SELECT * FROM ${Identifiers.q(tableName)}$where$order LIMIT ? OFFSET ?',
      [...args, q.limit, q.offset],
    );
    final records = [for (final r in rows) _decodeRow(def, r)];
    int? total;
    if (q.withTotal) {
      total =
          _db.select('SELECT count(*) AS n FROM ${Identifiers.q(tableName)}$where', args).first['n']
              as int;
    }
    return QueryResult(records, total: total);
  }

  /// Iterates all matching records in pages without loading them at once.
  Iterable<Record> scan(
    String tableName, {
    List<Filter> where = const [],
    int pageSize = 1000,
  }) sync* {
    final def = table(tableName);
    final (w, args) = _whereClause(def, Query(where: where));
    var lastKey = '';
    var lastId = '';
    // Keyset pagination on (_created_at, _id): stable under concurrent reads.
    while (true) {
      final rows = _db.select(
        'SELECT * FROM ${Identifiers.q(tableName)}'
        '${w.isEmpty ? ' WHERE' : '$w AND'} (_created_at, _id) > (?, ?) '
        'ORDER BY _created_at, _id LIMIT ?',
        [...args, lastKey, lastId, pageSize],
      );
      if (rows.isEmpty) return;
      for (final r in rows) {
        yield _decodeRow(def, r);
      }
      lastKey = rows.last['_created_at'] as String;
      lastId = rows.last['_id'] as String;
      if (rows.length < pageSize) return;
    }
  }

  int count(String tableName, [List<Filter> where = const []]) =>
      _read(() => _count(tableName, where));

  int _count(String tableName, List<Filter> where) {
    final def = table(tableName);
    final (w, args) = _whereClause(def, Query(where: where));
    return _db.select('SELECT count(*) AS n FROM ${Identifiers.q(tableName)}$w', args).first['n']
        as int;
  }

  /// Read-only SQL for advanced users and reports. Statements that could
  /// modify the database are refused; parameters are always bound.
  List<Map<String, Object?>> selectSql(String sqlText, [List<Object?> params = const []]) {
    _checkOpen();
    final stmts = _db.prepareMultiple(sqlText);
    try {
      if (stmts.length != 1) {
        invalidArg('Exactly one SQL statement is allowed');
      }
      if (!stmts.single.isReadOnly) {
        throw AnatechException(
          AnatechErrorCode.permissionDenied,
          'Only read-only statements are allowed here',
        );
      }
      final rs = stmts.single.select(params);
      return [for (final r in rs) Map<String, Object?>.of(r)];
    } on sql.SqliteException catch (e) {
      throw mapSqlite(e);
    } finally {
      for (final s in stmts) {
        s.close();
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Change tracking (for ANATECH SYNC)
  // ---------------------------------------------------------------------------

  void _trackChange(
    TableDef def,
    String id,
    String op,
    Map<String, Object?>? before,
    Map<String, Object?>? after,
    String baseHlc,
    Hlc hlc,
  ) {
    if (!def.syncEnabled || _suppressTracking) return;
    if (!changeTrackingEnabled) return;
    _pendingChanges.add(
      _PendingChange(def.name, id, op, before, after, baseHlc, hlc, nextChangeFlags),
    );
  }

  bool _suppressTracking = false;

  /// Flags attached to changes recorded while set (sync conflict
  /// resolutions). Internal to the sync engine.
  @internal
  String? nextChangeFlags;

  /// Runs [action] without recording changes (used when applying remote
  /// changes, which are logged with their original identity instead).
  @internal
  T withoutTracking<T>(T Function() action) {
    final prev = _suppressTracking;
    _suppressTracking = true;
    try {
      return action();
    } finally {
      _suppressTracking = prev;
    }
  }

  void _flushChanges() {
    if (_pendingChanges.isEmpty) return;
    final st = _db.prepare(
      'INSERT INTO _anatech_changes(change_id, device_id, hlc, table_name, '
      'record_id, op, before, after, base_hlc, flags, received_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
    );
    try {
      for (final c in _pendingChanges) {
        st.execute([
          newId(),
          deviceId,
          c.hlc.toString(),
          c.table,
          c.recordId,
          c.op,
          c.before == null ? null : jsonEncode(c.before),
          c.after == null ? null : jsonEncode(c.after),
          c.baseHlc,
          c.flags,
          null,
        ]);
      }
    } finally {
      st.close();
      _pendingChanges.clear();
    }
  }

  /// Logs a change verbatim (remote or forced). Internal to the sync engine.
  @internal
  void logChangeRaw(Map<String, Object?> c, {String? receivedAt}) {
    _db.execute(
      'INSERT OR IGNORE INTO _anatech_changes(change_id, device_id, hlc, table_name, '
      'record_id, op, before, after, base_hlc, flags, received_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        c['change_id'],
        c['device_id'],
        c['hlc'],
        c['table_name'],
        c['record_id'],
        c['op'],
        c['before'],
        c['after'],
        c['base_hlc'],
        c['flags'],
        receivedAt,
      ],
    );
  }

  @internal
  void markTouched(String table) {
    _touched.add(table);
    _cache.removeWhere((k) => k.startsWith('$table/'));
  }

  // ---------------------------------------------------------------------------
  // Audit log (hash-chained, tamper-evident)
  // ---------------------------------------------------------------------------

  void audit(String action, String target, Map<String, Object?> details) {
    if (readOnly) return;
    final last = _db.select('SELECT hash FROM _anatech_audit ORDER BY seq DESC LIMIT 1');
    final prev = last.isEmpty ? '' : last.first['hash'] as String;
    final ts = nowIso();
    final d = jsonEncode(details);
    final hash = _auditHash(prev, ts, actor, action, target, d);
    _db.execute(
      'INSERT INTO _anatech_audit(ts, actor, action, target, details, prev_hash, hash) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      [ts, actor, action, target, d, prev, hash],
    );
  }

  static String _auditHash(
    String prev,
    String ts,
    String actor,
    String action,
    String target,
    String details,
  ) => sha256
      .convert(utf8.encode(jsonEncode([prev, ts, actor, action, target, details])))
      .toString();

  List<AuditEntry> auditLog({int limit = 200, int offset = 0, String? action}) {
    final rows = _db.select(
      'SELECT * FROM _anatech_audit ${action == null ? '' : 'WHERE action LIKE ?'} '
      'ORDER BY seq DESC LIMIT ? OFFSET ?',
      [if (action != null) '$action%', limit, offset],
    );
    return [
      for (final r in rows)
        AuditEntry(
          r['seq'] as int,
          r['ts'] as String,
          r['actor'] as String,
          r['action'] as String,
          r['target'] as String,
          (jsonDecode(r['details'] as String) as Map).cast(),
        ),
    ];
  }

  /// Verifies the audit hash chain. Returns the seq of the first broken
  /// entry, or null when the chain is intact.
  int? verifyAuditChain() {
    var prev = '';
    for (final r in _db.select('SELECT * FROM _anatech_audit ORDER BY seq')) {
      final h = _auditHash(
        prev,
        r['ts'] as String,
        r['actor'] as String,
        r['action'] as String,
        r['target'] as String,
        r['details'] as String,
      );
      if (r['prev_hash'] != prev || r['hash'] != h) return r['seq'] as int;
      prev = h;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Diagnostics
  // ---------------------------------------------------------------------------

  DatabaseStats stats() {
    _checkOpen();
    final pages = _db.select('PRAGMA page_count').first.values.first as int;
    final size = _db.select('PRAGMA page_size').first.values.first as int;
    final files = _db
        .select(
          'SELECT count(*) AS n, coalesce(sum(size), 0) AS s FROM '
          '(SELECT DISTINCT sha256, size FROM _anatech_files)',
        )
        .first;
    final fileRows = _db.select('SELECT count(*) AS n FROM _anatech_files').first['n'] as int;
    return DatabaseStats(
      fileBytes: pages * size,
      tables: [for (final t in tables) TableStats(t.name, count(t.name))],
      fileCount: fileRows,
      mediaBytes: files['s'] as int,
    );
  }

  /// Full structural check: SQLite integrity, foreign keys, catalog
  /// consistency and audit chain.
  IntegrityReport checkIntegrity({bool quick = false}) {
    _checkOpen();
    final report = IntegrityReport();
    try {
      _integrity(report, quick);
    } on sql.SqliteException catch (e) {
      report.problems.add('sqlite: ${e.message}');
    }
    return report;
  }

  void _integrity(IntegrityReport report, bool quick) {
    final ic = _db.select(quick ? 'PRAGMA quick_check' : 'PRAGMA integrity_check');
    for (final r in ic) {
      final v = r.values.first as String;
      if (v != 'ok') report.problems.add('sqlite: $v');
    }
    final fk = _db.select('PRAGMA foreign_key_check');
    for (final r in fk.take(50)) {
      report.problems.add(
        'foreign key: table ${r['table']} rowid ${r['rowid']} '
        '-> ${r['parent']}',
      );
    }
    for (final t in _catalog.values) {
      final info = _db.select('PRAGMA table_info(${Identifiers.q(t.name)})');
      if (info.isEmpty) {
        report.problems.add('catalog: table "${t.name}" missing in database');
        continue;
      }
      final cols = info.map((r) => r['name'] as String).toSet();
      for (final c in t.columns) {
        if (!cols.contains(c.name)) {
          report.problems.add('catalog: column "${t.name}.${c.name}" missing');
        }
      }
    }
    final broken = verifyAuditChain();
    if (broken != null) {
      report.problems.add('audit: hash chain broken at entry $broken');
    }
  }
}
