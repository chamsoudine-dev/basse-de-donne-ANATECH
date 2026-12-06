import 'dart:convert';
import 'dart:io';

import '../errors.dart';
import '../engine/types.dart';
import '../util/fs.dart';

/// Version of the `.afdb` container layout understood by this engine.
const afdbFormatVersion = 1;
const anatechEngineVersion = '0.9.0';

/// `manifest.json` at the root of every `.afdb` container.
///
/// Contains everything needed to recognise and open the container, and
/// never any secret.
class Manifest {
  Manifest({
    required this.containerId,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    required this.encrypted,
    this.formatVersion = afdbFormatVersion,
    this.engineVersion = anatechEngineVersion,
    this.description = '',
    Map<String, Object?>? extra,
  }) : extra = extra ?? {};

  final String containerId;
  String name;
  final String createdAt;
  String updatedAt;
  bool encrypted;
  final int formatVersion;
  String engineVersion;
  String description;

  /// Unknown keys from newer engines, preserved on rewrite.
  final Map<String, Object?> extra;

  static const fileName = 'manifest.json';
  static const format = 'anatech.afdb';

  Map<String, Object?> toJson() => {
        ...extra,
        'format': format,
        'formatVersion': formatVersion,
        'containerId': containerId,
        'name': name,
        'description': description,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'engine': {'name': 'anatech_core', 'version': engineVersion},
        'database': {
          'file': 'database.db',
          'encrypted': encrypted,
          if (encrypted) 'cipher': 'sqlcipher-v4 (SQLite3 Multiple Ciphers)',
        },
        'layout': {
          'media': 'media',
          'backups': 'backups',
          'exports': 'exports',
          'sync': 'sync',
          'logs': 'logs',
        },
      };

  factory Manifest.fromJson(Map<String, Object?> j) {
    if (j['format'] != format) {
      throw AnatechException(
          AnatechErrorCode.formatError, 'Not an ANATECH container manifest');
    }
    final v = j['formatVersion'] as int? ?? 0;
    if (v > afdbFormatVersion) {
      throw AnatechException(AnatechErrorCode.unsupportedVersion,
          'Container format v$v is newer than supported v$afdbFormatVersion',
          details: {'found': v, 'supported': afdbFormatVersion});
    }
    final known = {
      'format', 'formatVersion', 'containerId', 'name', 'description',
      'createdAt', 'updatedAt', 'engine', 'database', 'layout'
    };
    final db = (j['database'] as Map?)?.cast<String, Object?>() ?? const {};
    return Manifest(
      containerId: j['containerId'] as String,
      name: j['name'] as String,
      description: j['description'] as String? ?? '',
      createdAt: j['createdAt'] as String,
      updatedAt: j['updatedAt'] as String,
      encrypted: db['encrypted'] as bool? ?? false,
      formatVersion: v,
      engineVersion:
          ((j['engine'] as Map?)?['version'] as String?) ?? anatechEngineVersion,
      extra: {
        for (final e in j.entries)
          if (!known.contains(e.key)) e.key: e.value
      },
    );
  }

  static Manifest read(String containerPath) {
    final f = File('$containerPath${Platform.pathSeparator}$fileName');
    if (!f.existsSync()) {
      throw AnatechException(AnatechErrorCode.notFound,
          'No manifest.json: "$containerPath" is not an ANATECH container');
    }
    try {
      return Manifest.fromJson(
          (jsonDecode(f.readAsStringSync()) as Map).cast<String, Object?>());
    } on FormatException catch (e) {
      throw AnatechException(
          AnatechErrorCode.corrupted, 'manifest.json is not valid JSON',
          cause: e);
    } on TypeError catch (e) {
      throw AnatechException(
          AnatechErrorCode.corrupted, 'manifest.json is incomplete',
          cause: e);
    }
  }

  void write(String containerPath) {
    updatedAt = nowIso();
    writeFileAtomic('$containerPath${Platform.pathSeparator}$fileName',
        utf8.encode(const JsonEncoder.withIndent('  ').convert(toJson())));
  }
}
