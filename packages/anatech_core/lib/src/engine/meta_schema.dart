import 'package:sqlite3/sqlite3.dart' as sql;

import '../errors.dart';

/// Versioned migrations of the engine's own tables (`_anatech_*`).
///
/// Rules (see DATABASE_DESIGN.md):
/// * migrations are append-only and never edited once released;
/// * each migration runs in its own transaction with its version bump;
/// * a database created by a newer engine is refused instead of guessed.
class MetaSchema {
  static const currentVersion = 1;

  static final List<void Function(sql.Database)> _migrations = [
    _v1,
  ];

  static int version(sql.Database db) {
    final exists = db.select(
        "SELECT 1 FROM sqlite_schema WHERE name = '_anatech_meta'");
    if (exists.isEmpty) return 0;
    final r = db.select(
        "SELECT value FROM _anatech_meta WHERE key = 'engine.schema_version'");
    return r.isEmpty ? 0 : int.parse(r.first['value'] as String);
  }

  static void checkVersion(sql.Database db) {
    final v = version(db);
    if (v > currentVersion) {
      throw AnatechException(
          AnatechErrorCode.unsupportedVersion,
          'This database uses engine schema v$v; this version of ANATECH '
          'supports up to v$currentVersion. Update ANATECH to open it.',
          details: {'found': v, 'supported': currentVersion});
    }
    if (v == 0) {
      throw AnatechException(AnatechErrorCode.invalidState,
          'Not an ANATECH database (no engine metadata)');
    }
  }

  static void migrate(sql.Database db) {
    var v = version(db);
    if (v > currentVersion) return; // checkVersion reports it.
    while (v < currentVersion) {
      db.execute('BEGIN IMMEDIATE');
      try {
        _migrations[v](db);
        v++;
        db.execute(
            "INSERT INTO _anatech_meta(key, value) VALUES ('engine.schema_version', ?) "
            'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
            ['$v']);
        db.execute('COMMIT');
      } catch (_) {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
  }

  static void _v1(sql.Database db) {
    db.execute('''
CREATE TABLE _anatech_meta (
  key TEXT PRIMARY KEY NOT NULL,
  value TEXT
) STRICT;

CREATE TABLE _anatech_tables (
  name TEXT PRIMARY KEY NOT NULL,
  def TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
) STRICT;

CREATE TABLE _anatech_audit (
  seq INTEGER PRIMARY KEY AUTOINCREMENT,
  ts TEXT NOT NULL,
  actor TEXT NOT NULL,
  action TEXT NOT NULL,
  target TEXT NOT NULL,
  details TEXT NOT NULL,
  prev_hash TEXT NOT NULL,
  hash TEXT NOT NULL
) STRICT;

CREATE TABLE _anatech_files (
  id TEXT PRIMARY KEY NOT NULL,
  name TEXT NOT NULL,
  mime TEXT NOT NULL,
  category TEXT NOT NULL,
  size INTEGER NOT NULL,
  sha256 TEXT NOT NULL,
  rel_path TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  metadata TEXT NOT NULL DEFAULT '{}'
) STRICT;
CREATE INDEX _anatech_files_sha ON _anatech_files(sha256);
CREATE INDEX _anatech_files_name ON _anatech_files(name);

CREATE TABLE _anatech_file_links (
  file_id TEXT NOT NULL REFERENCES _anatech_files(id) ON DELETE CASCADE,
  table_name TEXT NOT NULL,
  record_id TEXT NOT NULL,
  field TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL,
  PRIMARY KEY (file_id, table_name, record_id, field)
) STRICT;
CREATE INDEX _anatech_file_links_rec ON _anatech_file_links(table_name, record_id);

CREATE TABLE _anatech_changes (
  seq INTEGER PRIMARY KEY AUTOINCREMENT,
  change_id TEXT NOT NULL UNIQUE,
  device_id TEXT NOT NULL,
  hlc TEXT NOT NULL,
  table_name TEXT NOT NULL,
  record_id TEXT NOT NULL,
  op TEXT NOT NULL CHECK (op IN ('insert', 'update', 'delete')),
  before TEXT,
  after TEXT,
  base_hlc TEXT NOT NULL DEFAULT '',
  flags TEXT,
  received_at TEXT
) STRICT;
CREATE INDEX _anatech_changes_rec ON _anatech_changes(table_name, record_id);

CREATE TABLE _anatech_sync_peers (
  device_id TEXT PRIMARY KEY NOT NULL,
  name TEXT NOT NULL DEFAULT '',
  last_acked_seq INTEGER NOT NULL DEFAULT 0,
  last_received_seq INTEGER NOT NULL DEFAULT 0,
  last_sync_at TEXT
) STRICT;

CREATE TABLE _anatech_conflicts (
  id TEXT PRIMARY KEY NOT NULL,
  created_at TEXT NOT NULL,
  table_name TEXT NOT NULL,
  record_id TEXT NOT NULL,
  kind TEXT NOT NULL,
  field TEXT,
  local_value TEXT,
  remote_value TEXT,
  remote_change_id TEXT NOT NULL,
  remote_device_id TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'open',
  resolution TEXT,
  resolved_at TEXT
) STRICT;
CREATE INDEX _anatech_conflicts_status ON _anatech_conflicts(status);

CREATE TABLE _anatech_backups (
  id TEXT PRIMARY KEY NOT NULL,
  created_at TEXT NOT NULL,
  path TEXT NOT NULL,
  size INTEGER NOT NULL,
  sha256 TEXT NOT NULL,
  include_media INTEGER NOT NULL,
  encrypted INTEGER NOT NULL,
  verified INTEGER NOT NULL,
  note TEXT
) STRICT;
''');
  }
}
