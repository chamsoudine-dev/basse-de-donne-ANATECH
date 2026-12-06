import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../backup/pack_io.dart';
import '../container/container.dart';
import '../engine/database.dart';
import '../engine/schema.dart';
import '../engine/types.dart';
import '../errors.dart';
import '../util/identifiers.dart';
import '../util/ids.dart';
import 'hlc.dart';

const syncFormat = 'anatech.sync';
const syncVersion = 1;
const syncExtension = '.afsync';

/// One logged operation, as exchanged between devices.
class SyncChange {
  SyncChange({
    required this.changeId,
    required this.deviceId,
    required this.hlc,
    required this.table,
    required this.recordId,
    required this.op,
    this.before,
    this.after,
    this.baseHlc = '',
    this.flags,
    this.seq = 0,
  });

  final String changeId;
  final String deviceId;
  final String hlc;
  final String table;
  final String recordId;
  final String op;
  final Map<String, Object?>? before;
  final Map<String, Object?>? after;
  final String baseHlc;
  final Map<String, Object?>? flags;
  final int seq;

  bool get isResolution => flags?['resolve'] == true;

  Map<String, Object?> toJson() => {
    'id': changeId,
    'device': deviceId,
    'hlc': hlc,
    'table': table,
    'record': recordId,
    'op': op,
    if (before != null) 'before': before,
    if (after != null) 'after': after,
    'base': baseHlc,
    if (flags != null) 'flags': flags,
    'seq': seq,
  };

  factory SyncChange.fromJson(Map<String, Object?> j) => SyncChange(
    changeId: j['id'] as String,
    deviceId: j['device'] as String,
    hlc: j['hlc'] as String,
    table: j['table'] as String,
    recordId: j['record'] as String,
    op: j['op'] as String,
    before: (j['before'] as Map?)?.cast(),
    after: (j['after'] as Map?)?.cast(),
    baseHlc: j['base'] as String? ?? '',
    flags: (j['flags'] as Map?)?.cast(),
    seq: j['seq'] as int? ?? 0,
  );

  factory SyncChange.fromRow(Map<String, Object?> r) => SyncChange(
    changeId: r['change_id'] as String,
    deviceId: r['device_id'] as String,
    hlc: r['hlc'] as String,
    table: r['table_name'] as String,
    recordId: r['record_id'] as String,
    op: r['op'] as String,
    before: r['before'] == null ? null : (jsonDecode(r['before'] as String) as Map).cast(),
    after: r['after'] == null ? null : (jsonDecode(r['after'] as String) as Map).cast(),
    baseHlc: r['base_hlc'] as String,
    flags: r['flags'] == null ? null : (jsonDecode(r['flags'] as String) as Map).cast(),
    seq: r['seq'] as int,
  );
}

class SyncBundle {
  SyncBundle({
    required this.bundleId,
    required this.containerId,
    required this.fromDevice,
    required this.fromName,
    required this.toDevice,
    required this.createdAt,
    required this.ack,
    required this.seqTo,
    required this.changes,
    required this.files,
  });

  final String bundleId;
  final String containerId;
  final String fromDevice;
  final String fromName;
  final String? toDevice;
  final String createdAt;

  /// Highest sequence number of [toDevice]'s log that the sender has
  /// received (lets the receiver stop resending them).
  final int ack;

  /// Highest sender sequence number included (or known) in this bundle.
  final int seqTo;
  final List<SyncChange> changes;

  /// File metadata rows for files referenced by the changes.
  final List<Map<String, Object?>> files;

  Map<String, Object?> toJson() => {
    'format': syncFormat,
    'version': syncVersion,
    'bundleId': bundleId,
    'containerId': containerId,
    'from': {'device': fromDevice, 'name': fromName},
    'to': toDevice,
    'createdAt': createdAt,
    'ack': ack,
    'seqTo': seqTo,
    'changes': [for (final c in changes) c.toJson()],
    'files': files,
  };

  factory SyncBundle.fromJson(Map<String, Object?> j) {
    if (j['format'] != syncFormat) {
      throw AnatechException(AnatechErrorCode.formatError, 'Not an ANATECH sync bundle');
    }
    if ((j['version'] as int) > syncVersion) {
      throw AnatechException(
        AnatechErrorCode.unsupportedVersion,
        'Sync bundle v${j['version']} is newer than supported v$syncVersion',
      );
    }
    final from = (j['from'] as Map).cast<String, Object?>();
    return SyncBundle(
      bundleId: j['bundleId'] as String,
      containerId: j['containerId'] as String,
      fromDevice: from['device'] as String,
      fromName: from['name'] as String? ?? '',
      toDevice: j['to'] as String?,
      createdAt: j['createdAt'] as String,
      ack: j['ack'] as int,
      seqTo: j['seqTo'] as int,
      changes: [for (final c in (j['changes'] as List)) SyncChange.fromJson((c as Map).cast())],
      files: [for (final f in (j['files'] as List? ?? const [])) (f as Map).cast()],
    );
  }
}

enum ConflictKind {
  field,
  deleteVsUpdate,
  updateVsDelete,
  deleteBlocked,
  missingRecord,
  constraint,
}

class SyncConflict {
  SyncConflict({
    required this.id,
    required this.createdAt,
    required this.table,
    required this.recordId,
    required this.kind,
    required this.field,
    required this.localValue,
    required this.remoteValue,
    required this.remoteChangeId,
    required this.remoteDeviceId,
    required this.status,
    this.resolution,
  });
  final String id;
  final String createdAt;
  final String table;
  final String recordId;
  final ConflictKind kind;
  final String? field;
  final Object? localValue;
  final Object? remoteValue;
  final String remoteChangeId;
  final String remoteDeviceId;
  final String status;
  final String? resolution;

  bool get isOpen => status == 'open';

  factory SyncConflict.fromRow(Map<String, Object?> r) => SyncConflict(
    id: r['id'] as String,
    createdAt: r['created_at'] as String,
    table: r['table_name'] as String,
    recordId: r['record_id'] as String,
    kind: ConflictKind.values.byName(r['kind'] as String),
    field: r['field'] as String?,
    localValue: r['local_value'] == null ? null : jsonDecode(r['local_value'] as String),
    remoteValue: r['remote_value'] == null ? null : jsonDecode(r['remote_value'] as String),
    remoteChangeId: r['remote_change_id'] as String,
    remoteDeviceId: r['remote_device_id'] as String,
    status: r['status'] as String,
    resolution: r['resolution'] as String?,
  );
}

class SyncReport {
  int received = 0;
  int applied = 0;
  int alreadyKnown = 0;
  int conflicts = 0;
  int filesReceived = 0;
  int sent = 0;
  final List<String> warnings = [];
  Map<String, Object?> toJson() => {
    'received': received,
    'applied': applied,
    'alreadyKnown': alreadyKnown,
    'conflicts': conflicts,
    'filesReceived': filesReceived,
    'sent': sent,
    'warnings': warnings,
  };
}

class SyncPeer {
  SyncPeer(this.deviceId, this.name, this.lastAckedSeq, this.lastReceivedSeq, this.lastSyncAt);
  final String deviceId;
  final String name;
  final int lastAckedSeq;
  final int lastReceivedSeq;
  final String? lastSyncAt;
}

enum Resolution { keepLocal, takeRemote, custom }

/// ANATECH SYNC: optional, server-less, multi-device synchronisation of
/// containers sharing the same lineage (same container id).
class SyncEngine {
  SyncEngine(this.container, {this.deviceName = ''});

  final AfdbContainer container;
  final String deviceName;

  AnatechDatabase get db => container.db;
  String get deviceId => db.deviceId;

  /// Turns change tracking on. Devices must then start from the same
  /// snapshot (copy or restore a pack on the other devices).
  void enable() => db.changeTrackingEnabled = true;
  void disable() => db.changeTrackingEnabled = false;
  bool get enabled => db.changeTrackingEnabled;

  int get localSeq =>
      db.raw.select('SELECT coalesce(max(seq), 0) AS s FROM _anatech_changes').first['s'] as int;

  List<SyncPeer> peers() => [
    for (final r in db.raw.select('SELECT * FROM _anatech_sync_peers ORDER BY name'))
      SyncPeer(
        r['device_id'] as String,
        r['name'] as String,
        r['last_acked_seq'] as int,
        r['last_received_seq'] as int,
        r['last_sync_at'] as String?,
      ),
  ];

  SyncPeer _peer(String id) {
    final r = db.raw.select('SELECT * FROM _anatech_sync_peers WHERE device_id = ?', [id]);
    if (r.isEmpty) return SyncPeer(id, '', 0, 0, null);
    final x = r.first;
    return SyncPeer(
      id,
      x['name'] as String,
      x['last_acked_seq'] as int,
      x['last_received_seq'] as int,
      x['last_sync_at'] as String?,
    );
  }

  void _savePeer(String id, {String? name, int? acked, int? received}) {
    db.raw.execute(
      'INSERT INTO _anatech_sync_peers(device_id, name, last_acked_seq, last_received_seq, last_sync_at) '
      'VALUES (?, ?, ?, ?, ?) ON CONFLICT(device_id) DO UPDATE SET '
      'name = CASE WHEN excluded.name <> \'\' THEN excluded.name ELSE name END, '
      'last_acked_seq = max(last_acked_seq, excluded.last_acked_seq), '
      'last_received_seq = max(last_received_seq, excluded.last_received_seq), '
      'last_sync_at = excluded.last_sync_at',
      [id, name ?? '', acked ?? 0, received ?? 0, nowIso()],
    );
  }

  /// Changes not yet acknowledged by [peerId] (excluding its own).
  SyncBundle buildBundle(String? peerId, {int limit = 50000}) {
    final peer = peerId == null ? null : _peer(peerId);
    final rows = db.raw.select(
      'SELECT * FROM _anatech_changes WHERE seq > ? AND device_id <> ? '
      "AND (flags IS NULL OR flags NOT LIKE '%compacted%') ORDER BY seq LIMIT ?",
      [peer?.lastAckedSeq ?? 0, peerId ?? '', limit],
    );
    final changes = [for (final r in rows) SyncChange.fromRow(r)];
    final fileIds = <String>{};
    for (final c in changes) {
      final def = db.hasTable(c.table) ? db.table(c.table) : null;
      if (def == null || c.after == null) continue;
      for (final col in def.columns.where((x) => x.type == FieldType.fileRef)) {
        final v = c.after![col.name];
        if (v is String) fileIds.add(v);
      }
    }
    final files = <Map<String, Object?>>[];
    for (final id in fileIds) {
      final r = db.raw.select('SELECT * FROM _anatech_files WHERE id = ?', [id]);
      if (r.isNotEmpty) files.add(Map.of(r.first));
    }
    return SyncBundle(
      bundleId: newId(),
      containerId: container.id,
      fromDevice: deviceId,
      fromName: deviceName,
      toDevice: peerId,
      createdAt: nowIso(),
      ack: peer?.lastReceivedSeq ?? 0,
      seqTo: changes.isEmpty ? localSeq : changes.last.seq,
      changes: changes,
      files: files,
    );
  }

  /// Writes a `.afsync` file for [peerId] (USB key, shared folder, e-mail).
  /// With [password], the bundle is encrypted (recommended outside LAN).
  String exportBundle(String path, {String? peerId, String? password}) {
    final b = buildBundle(peerId);
    final out = path.toLowerCase().endsWith(syncExtension)
        ? path
        : p.join(
            path,
            'sync_${_safe(deviceId)}_${b.bundleId.substring(b.bundleId.length - 12)}$syncExtension',
          );
    Directory(p.dirname(out)).createSync(recursive: true);
    final w = (password?.isNotEmpty ?? false)
        ? VaultPackWriter('$out.partial', password!)
        : ZipPackWriter('$out.partial');
    try {
      w.addBytes('bundle.json', utf8.encode(jsonEncode(b.toJson())));
      final seen = <String>{};
      for (final f in b.files) {
        final sha = f['sha256'] as String;
        if (!seen.add(sha)) continue;
        final abs = p.joinAll([container.path, ...(f['rel_path'] as String).split('/')]);
        if (File(abs).existsSync()) w.addFile('files/$sha', File(abs), compress: false);
      }
    } finally {
      w.close();
    }
    File('$out.partial').renameSync(out);
    db.transaction(
      () => db.audit('sync.export', out, {'peer': peerId, 'changes': b.changes.length}),
    );
    return out;
  }

  static String _safe(String s) {
    final t = s.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return t.length > 16 ? t.substring(0, 16) : t;
  }

  /// Imports a `.afsync` file produced by another device.
  SyncReport importBundle(String path, {String? password}) {
    final r = openPackReader(path, password: password);
    final tmp = Directory(p.join(container.dir('tmp'), 'sync-${newRandomId()}'))
      ..createSync(recursive: true);
    try {
      final b = SyncBundle.fromJson(
        (jsonDecode(utf8.decode(r.readBytes('bundle.json'))) as Map).cast(),
      );
      final blobs = <String, String>{};
      for (final f in b.files) {
        final sha = f['sha256'] as String;
        if (r.contains('files/$sha') && !blobs.containsKey(sha)) {
          final out = p.join(tmp.path, sha);
          final h = r.extractTo('files/$sha', out);
          if (h != sha) {
            throw AnatechException(AnatechErrorCode.corrupted, 'File $sha in bundle is damaged');
          }
          blobs[sha] = out;
        }
      }
      return applyBundle(b, blobs: blobs);
    } finally {
      r.close();
      tmp.deleteSync(recursive: true);
    }
  }

  /// Applies a bundle atomically. Already-known changes are skipped
  /// (idempotent): the same bundle can be imported any number of times.
  SyncReport applyBundle(SyncBundle b, {Map<String, String> blobs = const {}}) {
    if (b.containerId != container.id) {
      throw AnatechException(
        AnatechErrorCode.sync,
        'This bundle belongs to another database (container id mismatch)',
      );
    }
    if (b.fromDevice == deviceId) {
      throw AnatechException(AnatechErrorCode.sync, 'This bundle was produced by this device');
    }
    if (!enabled) {
      throw AnatechException(
        AnatechErrorCode.invalidState,
        'Synchronisation is not enabled for this database',
      );
    }
    _checkSchema(b);
    final report = SyncReport()..received = b.changes.length;
    db.transaction(() {
      db.raw.execute('PRAGMA defer_foreign_keys = ON');
      for (final f in b.files) {
        _receiveFile(f, blobs, report);
      }
      for (final c in b.changes) {
        final known = db.raw.select('SELECT 1 FROM _anatech_changes WHERE change_id = ?', [
          c.changeId,
        ]);
        if (known.isNotEmpty) {
          report.alreadyKnown++;
          continue;
        }
        db.clock.receive(Hlc.parse(c.hlc));
        db.withoutTracking(() => _apply(c, report));
        db.logChangeRaw({
          'change_id': c.changeId,
          'device_id': c.deviceId,
          'hlc': c.hlc,
          'table_name': c.table,
          'record_id': c.recordId,
          'op': c.op,
          'before': c.before == null ? null : jsonEncode(c.before),
          'after': c.after == null ? null : jsonEncode(c.after),
          'base_hlc': c.baseHlc,
          'flags': c.flags == null ? null : jsonEncode(c.flags),
        }, receivedAt: nowIso());
        db.markTouched(c.table);
        report.applied++;
      }
      final fk = db.raw.select('PRAGMA foreign_key_check');
      if (fk.isNotEmpty) {
        throw AnatechException(
          AnatechErrorCode.sync,
          'Bundle would break ${fk.length} references; nothing was applied',
          details: {'first': fk.first.toString()},
        );
      }
      _savePeer(b.fromDevice, name: b.fromName, acked: b.ack, received: b.seqTo);
      db.audit('sync.apply', b.fromDevice, report.toJson());
    });
    return report;
  }

  void _checkSchema(SyncBundle b) {
    for (final c in b.changes) {
      if (!db.hasTable(c.table)) {
        throw AnatechException(
          AnatechErrorCode.sync,
          'Schema mismatch: table "${c.table}" does not exist on this device. '
          'Apply the same structure changes on every device (or restore a '
          'common snapshot) before synchronising.',
          details: {'table': c.table},
        );
      }
      final def = db.table(c.table);
      for (final k in [...?c.after?.keys, ...?c.before?.keys]) {
        if (def.column(k) == null) {
          throw AnatechException(
            AnatechErrorCode.sync,
            'Schema mismatch: column "${c.table}.$k" does not exist on this device',
            details: {'table': c.table, 'column': k},
          );
        }
      }
    }
  }

  void _receiveFile(Map<String, Object?> f, Map<String, String> blobs, SyncReport report) {
    final id = f['id'] as String;
    if (db.raw.select('SELECT 1 FROM _anatech_files WHERE id = ?', [id]).isNotEmpty) return;
    final rel = f['rel_path'] as String;
    if (rel.contains('..') || !rel.startsWith('media/')) {
      throw AnatechException(AnatechErrorCode.sync, 'Unsafe file path in bundle');
    }
    final abs = p.joinAll([container.path, ...rel.split('/')]);
    final blob = blobs[f['sha256']];
    if (!File(abs).existsSync()) {
      if (blob == null) {
        report.warnings.add('File "${f['name']}" content not included in bundle');
      } else {
        Directory(p.dirname(abs)).createSync(recursive: true);
        File(blob).copySync(abs);
      }
    }
    db.raw.execute(
      'INSERT INTO _anatech_files(id, name, mime, category, size, sha256, rel_path, created_at, updated_at, metadata) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        id,
        f['name'],
        f['mime'],
        f['category'],
        f['size'],
        f['sha256'],
        rel,
        f['created_at'],
        f['updated_at'],
        f['metadata'] ?? '{}',
      ],
    );
    report.filesReceived++;
  }

  static Object? _stored(Object? v) {
    if (v is Map && v.containsKey(r'$b64')) return base64Decode(v[r'$b64'] as String);
    return v;
  }

  static bool _eq(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);

  Map<String, Object?>? _row(String table, String id) {
    final r = db.raw.select('SELECT * FROM ${Identifiers.q(table)} WHERE _id = ?', [id]);
    return r.isEmpty ? null : Map.of(r.first);
  }

  String _fieldHlc(String table, String id, String field, String fallback) {
    final r = db.raw.select(
      "SELECT max(hlc) AS h FROM _anatech_changes WHERE table_name = ? AND record_id = ? "
      "AND op <> 'delete' AND json_type(after, ?) IS NOT NULL",
      [table, id, '\$."$field"'],
    );
    return (r.first['h'] as String?) ?? fallback;
  }

  void _conflict(
    SyncChange c,
    ConflictKind kind,
    SyncReport report, {
    String? field,
    Object? local,
    Object? remote,
  }) {
    db.raw.execute(
      'INSERT INTO _anatech_conflicts(id, created_at, table_name, record_id, kind, field, '
      'local_value, remote_value, remote_change_id, remote_device_id) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        newId(),
        nowIso(),
        c.table,
        c.recordId,
        kind.name,
        field,
        jsonEncode(local),
        jsonEncode(remote),
        c.changeId,
        c.deviceId,
      ],
    );
    report.conflicts++;
  }

  void _apply(SyncChange c, SyncReport report) {
    final def = db.table(c.table);
    final t = Identifiers.q(c.table);
    final local = _row(c.table, c.recordId);
    switch (c.op) {
      case 'insert':
        if (local == null) {
          final vals = c.after ?? const {};
          final cols = ['_id', '_version', '_created_at', '_updated_at', '_hlc', ...vals.keys];
          try {
            db.raw.execute(
              'INSERT INTO $t (${cols.map(Identifiers.q).join(', ')}) '
              'VALUES (${List.filled(cols.length, '?').join(', ')})',
              [c.recordId, 1, nowIso(), nowIso(), c.hlc, ...vals.values.map(_stored)],
            );
          } on Exception catch (e) {
            _conflict(c, ConflictKind.constraint, report, remote: vals, local: '$e');
          }
        } else {
          _merge(c, def, local, report, treatAllConcurrent: true);
        }
      case 'update':
        if (local == null) {
          final deleted = db.raw.select(
            "SELECT hlc FROM _anatech_changes WHERE table_name = ? AND record_id = ? AND op = 'delete' "
            'ORDER BY hlc DESC LIMIT 1',
            [c.table, c.recordId],
          );
          _conflict(
            c,
            deleted.isEmpty ? ConflictKind.missingRecord : ConflictKind.updateVsDelete,
            report,
            remote: c.after,
          );
        } else {
          _merge(c, def, local, report);
        }
      case 'delete':
        if (local == null) return;
        final concurrent =
            local['_hlc'] != c.baseHlc && (local['_hlc'] as String).compareTo(c.baseHlc) > 0;
        if (concurrent && !c.isResolution) {
          final lww = def.conflictPolicy == ConflictPolicy.lastWriterWins;
          if (!(lww && c.hlc.compareTo(local['_hlc'] as String) > 0)) {
            if (!lww) {
              _conflict(
                c,
                ConflictKind.deleteVsUpdate,
                report,
                local: {
                  for (final col in def.columns)
                    col.name: local[col.name] is List<int> ? null : local[col.name],
                },
              );
            }
            return;
          }
        }
        if (_restrictedBy(c.table, c.recordId)) {
          _conflict(c, ConflictKind.deleteBlocked, report);
          return;
        }
        try {
          db.raw.execute('SAVEPOINT sync_del');
          // RESTRICT is checked immediately even with deferred foreign keys.
          db.raw.execute('DELETE FROM $t WHERE _id = ?', [c.recordId]);
          db.raw.execute('DELETE FROM _anatech_file_links WHERE table_name = ? AND record_id = ?', [
            c.table,
            c.recordId,
          ]);
          db.raw.execute('RELEASE sync_del');
        } on Exception {
          db.raw.execute('ROLLBACK TO sync_del');
          db.raw.execute('RELEASE sync_del');
          _conflict(c, ConflictKind.deleteBlocked, report);
        }
    }
  }

  /// Does a RESTRICT reference still point at this record locally?
  bool _restrictedBy(String table, String id) {
    for (final t in db.tables) {
      for (final col in t.columns) {
        final ref = col.references;
        if (ref == null || ref.table != table || ref.onDelete != OnDelete.restrict) continue;
        final n = db.raw.select(
          'SELECT 1 FROM ${Identifiers.q(t.name)} WHERE ${Identifiers.q(col.name)} = ? LIMIT 1',
          [id],
        );
        if (n.isNotEmpty) return true;
      }
    }
    return false;
  }

  void _merge(
    SyncChange c,
    TableDef def,
    Map<String, Object?> local,
    SyncReport report, {
    bool treatAllConcurrent = false,
  }) {
    final after = c.after ?? const {};
    final before = c.before ?? const {};
    final updates = <String, Object?>{};
    final localHlc = local['_hlc'] as String;
    for (final e in after.entries) {
      final col = def.requireColumn(e.key);
      final lv = local[e.key] is List<int>
          ? {r'$b64': base64Encode(local[e.key] as List<int>)}
          : local[e.key];
      final a = e.value;
      if (c.isResolution) {
        updates[e.key] = _stored(a);
        db.raw.execute(
          "UPDATE _anatech_conflicts SET status = 'resolved', resolution = 'remote', resolved_at = ? "
          "WHERE table_name = ? AND record_id = ? AND (field = ? OR field IS NULL) AND status = 'open'",
          [nowIso(), c.table, c.recordId, e.key],
        );
        continue;
      }
      if (col.merge == MergeStrategy.additive && !treatAllConcurrent && before.containsKey(e.key)) {
        final delta = ((a as int?) ?? 0) - ((before[e.key] as int?) ?? 0);
        if (delta != 0) updates[e.key] = ((lv as int?) ?? 0) + delta;
        continue;
      }
      if (_eq(lv, a)) continue;
      if (!treatAllConcurrent && before.containsKey(e.key) && _eq(lv, before[e.key])) {
        updates[e.key] = _stored(a); // local did not touch this field
        continue;
      }
      // Both sides changed the same field.
      final strategy =
          col.merge ??
          (def.conflictPolicy == ConflictPolicy.lastWriterWins
              ? MergeStrategy.lastWriterWins
              : MergeStrategy.manual);
      if (strategy == MergeStrategy.lastWriterWins || (strategy == MergeStrategy.additive)) {
        final fh = _fieldHlc(c.table, c.recordId, e.key, localHlc);
        if (c.hlc.compareTo(fh) > 0) updates[e.key] = _stored(a);
      } else {
        _conflict(c, ConflictKind.field, report, field: e.key, local: lv, remote: a);
      }
    }
    final newHlc = c.hlc.compareTo(localHlc) > 0 ? c.hlc : localHlc;
    if (updates.isEmpty) {
      if (newHlc != localHlc) {
        db.raw.execute('UPDATE ${Identifiers.q(c.table)} SET _hlc = ? WHERE _id = ?', [
          newHlc,
          c.recordId,
        ]);
      }
      return;
    }
    try {
      db.raw.execute(
        'UPDATE ${Identifiers.q(c.table)} SET '
        '${updates.keys.map((k) => '${Identifiers.q(k)} = ?').join(', ')}, '
        '_version = _version + 1, _updated_at = ?, _hlc = ? WHERE _id = ?',
        [...updates.values, nowIso(), newHlc, c.recordId],
      );
    } on Exception catch (e) {
      _conflict(c, ConflictKind.constraint, report, remote: after, local: '$e');
    }
  }

  // --------------------------------------------------------------------------
  // Conflicts
  // --------------------------------------------------------------------------

  List<SyncConflict> conflicts({bool openOnly = true}) => [
    for (final r in db.raw.select(
      'SELECT * FROM _anatech_conflicts ${openOnly ? "WHERE status = 'open'" : ''} ORDER BY created_at',
    ))
      SyncConflict.fromRow(r),
  ];

  /// Resolves a conflict explicitly. The decision is propagated to other
  /// devices as a "resolution" change that they apply authoritatively.
  void resolve(String conflictId, Resolution resolution, {Object? customValue}) {
    final rows = db.raw.select('SELECT * FROM _anatech_conflicts WHERE id = ?', [conflictId]);
    if (rows.isEmpty) {
      throw AnatechException(AnatechErrorCode.notFound, 'Conflict not found');
    }
    final cf = SyncConflict.fromRow(rows.first);
    if (!cf.isOpen) {
      throw AnatechException(AnatechErrorCode.invalidState, 'Conflict already resolved');
    }
    db.transaction(() {
      final rec = db.get(cf.table, cf.recordId);
      if (cf.kind == ConflictKind.field && rec != null && cf.field != null) {
        final def = db.table(cf.table);
        final col = def.requireColumn(cf.field!);
        final codec = const ValueCodec();
        Object? apiValue;
        switch (resolution) {
          case Resolution.keepLocal:
            apiValue = rec[cf.field!];
          case Resolution.takeRemote:
            apiValue = codec.decode(col.type, _stored(cf.remoteValue), scale: col.scale);
          case Resolution.custom:
            apiValue = customValue;
        }
        db.nextChangeFlags = jsonEncode({'resolve': true, 'conflict': cf.id});
        try {
          // Force a logged change even when the value is unchanged so that
          // the other devices converge to the decision.
          final cur = db.get(cf.table, cf.recordId)!;
          if (_eq(cur[cf.field!], apiValue) && db.changeTrackingEnabled) {
            _logForced(def, cf.recordId, cf.field!, apiValue);
          } else {
            db.update(cf.table, cf.recordId, {cf.field!: apiValue});
          }
        } finally {
          db.nextChangeFlags = null;
        }
      } else if (cf.kind == ConflictKind.updateVsDelete && resolution == Resolution.takeRemote) {
        throw AnatechException(
          AnatechErrorCode.invalidArgument,
          'A deleted record cannot be restored from a partial update; '
          're-create it manually if needed.',
        );
      } else if (cf.kind == ConflictKind.deleteVsUpdate && resolution == Resolution.takeRemote) {
        db.delete(cf.table, cf.recordId);
      }
      db.raw.execute(
        "UPDATE _anatech_conflicts SET status = 'resolved', resolution = ?, resolved_at = ? WHERE id = ?",
        [resolution.name, nowIso(), conflictId],
      );
      db.audit('sync.resolve', '${cf.table}/${cf.recordId}', {
        'conflict': conflictId,
        'resolution': resolution.name,
      });
    });
  }

  void _logForced(TableDef def, String id, String field, Object? apiValue) {
    final col = def.requireColumn(field);
    final stored = const ValueCodec().encode(col.type, apiValue, scale: col.scale, column: field);
    final hlc = db.clock.tick();
    db.raw.execute(
      'UPDATE ${Identifiers.q(def.name)} SET _hlc = ?, _version = _version + 1 WHERE _id = ?',
      [hlc.toString(), id],
    );
    db.logChangeRaw({
      'change_id': newId(),
      'device_id': deviceId,
      'hlc': hlc.toString(),
      'table_name': def.name,
      'record_id': id,
      'op': 'update',
      'before': jsonEncode({field: stored}),
      'after': jsonEncode({field: stored}),
      'base_hlc': '',
      'flags': db.nextChangeFlags,
    });
  }

  /// Drops the payload of log entries acknowledged by every known peer.
  /// Change ids are kept forever so that an old change relayed again by a
  /// third device is still recognised and never applied twice (which would
  /// double-count additive values such as stock).
  int compact() {
    final ps = peers();
    if (ps.isEmpty) return 0;
    final minAck = ps.map((x) => x.lastAckedSeq).reduce((a, b) => a < b ? a : b);
    db.raw.execute(
      "UPDATE _anatech_changes SET before = NULL, after = NULL, flags = '{\"compacted\":true}' "
      'WHERE seq <= ? AND after IS NOT NULL',
      [minAck],
    );
    return db.raw.updatedRows;
  }
}
