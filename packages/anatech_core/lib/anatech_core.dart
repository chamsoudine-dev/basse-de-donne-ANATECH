/// ANATECH CORE: local, portable, transactional data engine.
///
/// Entry points:
/// * [AfdbContainer] — create/open `.afdb` containers;
/// * [AnatechDatabase] — tables, records, transactions, queries;
/// * [FileManager] — media and attachments;
/// * [BackupEngine] — `.afdbpack` backups and restore;
/// * [ImportEngine] / [ExportEngine] — Excel (XLSX), CSV, JSON;
/// * [SyncEngine] — optional multi-device synchronisation.
library;

export 'src/errors.dart';
export 'src/engine/types.dart';
export 'src/engine/schema.dart';
export 'src/engine/query.dart';
export 'src/engine/database.dart'
    show
        AnatechDatabase,
        OpenOptions,
        SqliteFiles,
        AuditEntry,
        DatabaseStats,
        TableStats,
        IntegrityReport;
export 'src/engine/meta_schema.dart' show MetaSchema;
export 'src/container/manifest.dart';
export 'src/container/container.dart';
export 'src/media/file_manager.dart';
export 'src/media/mime.dart' show mimeFromName, categoryOf;
export 'src/cache/lru_cache.dart';
export 'src/backup/backup_engine.dart';
export 'src/io/csv.dart';
export 'src/io/xlsx.dart';
export 'src/io/import_engine.dart';
export 'src/io/export_engine.dart';
export 'src/backup/pack_io.dart' show PackKind, detectPackKind;
export 'src/sync/hlc.dart';
export 'src/sync/sync_engine.dart';
export 'src/sync/lan.dart';
export 'src/license/license.dart';
export 'src/util/ids.dart';
export 'src/util/identifiers.dart' show Identifiers;
