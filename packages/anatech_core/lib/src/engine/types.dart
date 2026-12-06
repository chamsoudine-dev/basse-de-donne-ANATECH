import 'dart:convert';
import 'dart:typed_data';

import '../errors.dart';

/// Logical data types supported by ANATECH columns.
///
/// Each logical type has a single canonical storage representation in a
/// SQLite STRICT table, so that values are unambiguous and portable:
///
/// | Type      | SQLite storage | Canonical form                         |
/// |-----------|----------------|----------------------------------------|
/// | text      | TEXT           | UTF-8 string                           |
/// | integer   | INTEGER        | 64-bit signed integer                  |
/// | decimal   | INTEGER        | value * 10^scale (exact, no float)     |
/// | boolean   | INTEGER        | 0 / 1                                  |
/// | date      | TEXT           | YYYY-MM-DD                             |
/// | time      | TEXT           | HH:MM:SS                               |
/// | datetime  | TEXT           | YYYY-MM-DDTHH:MM:SS.mmmZ (UTC)         |
/// | json      | TEXT           | compact JSON                           |
/// | blob      | BLOB           | raw bytes                              |
/// | fileRef   | TEXT           | UUID of a managed file                 |
/// | uuid      | TEXT           | lowercase canonical UUID               |
enum FieldType {
  text,
  integer,
  decimal,
  boolean,
  date,
  time,
  datetime,
  json,
  blob,
  fileRef,
  uuid;

  String get sqliteType => switch (this) {
        FieldType.integer ||
        FieldType.decimal ||
        FieldType.boolean =>
          'INTEGER',
        FieldType.blob => 'BLOB',
        _ => 'TEXT',
      };

  static FieldType parse(String s) => FieldType.values.firstWhere(
        (t) => t.name.toLowerCase() == s.toLowerCase(),
        orElse: () => invalidArg('Unknown field type "$s"'),
      );
}

final _uuidRe = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');
final _dateRe = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
final _timeRe = RegExp(r'^(\d{2}):(\d{2})(?::(\d{2}))?$');
final _decRe = RegExp(r'^([+-]?)(\d+)(?:\.(\d+))?$');

bool isUuid(String s) => _uuidRe.hasMatch(s.toLowerCase());

/// Converts values between their Dart API form and SQLite storage form.
///
/// [lenient] enables friendlier parsing used by importers (e.g. "oui"/"non",
/// "12,50", Excel date serials); the engine API itself is strict.
class ValueCodec {
  const ValueCodec();

  Object? encode(FieldType type, Object? value,
      {int scale = 2, bool lenient = false, String column = ''}) {
    if (value == null) return null;
    Never fail(String why) => throw AnatechException(
        AnatechErrorCode.validationFailed,
        'Invalid value for column "$column" (${type.name}): $why',
        details: {'column': column, 'type': type.name, 'value': '$value'});

    switch (type) {
      case FieldType.text:
        if (value is String) return value;
        if (lenient && (value is num || value is bool)) return '$value';
        fail('expected text');
      case FieldType.integer:
        if (value is int) return value;
        if (value is double && value == value.truncateToDouble() &&
            value.isFinite) {
          return value.toInt();
        }
        if (value is String) {
          final v = int.tryParse(value.trim());
          if (v != null) return v;
          if (lenient) {
            final d = double.tryParse(value.trim().replaceAll(' ', ''));
            if (d != null && d == d.truncateToDouble()) return d.toInt();
          }
        }
        fail('expected integer');
      case FieldType.decimal:
        return _encodeDecimal(value, scale, lenient, fail);
      case FieldType.boolean:
        if (value is bool) return value ? 1 : 0;
        if (value == 0 || value == 1) return value;
        if (value is String) {
          final s = value.trim().toLowerCase();
          if (s == 'true' || s == '1') return 1;
          if (s == 'false' || s == '0') return 0;
          if (lenient) {
            if (['oui', 'yes', 'vrai', 'y', 'o', 'x'].contains(s)) return 1;
            if (['non', 'no', 'faux', 'n', ''].contains(s)) return 0;
          }
        }
        fail('expected boolean');
      case FieldType.date:
        if (value is DateTime) return _fmtDate(value);
        if (value is String) {
          final s = value.trim();
          final m = _dateRe.firstMatch(s);
          if (m != null && _validYmd(m)) return s;
          if (lenient) {
            final fr = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(s);
            if (fr != null) {
              final dt = DateTime.utc(int.parse(fr[3]!), int.parse(fr[2]!),
                  int.parse(fr[1]!));
              if (dt.day == int.parse(fr[1]!)) return _fmtDate(dt);
            }
            final p = DateTime.tryParse(s);
            if (p != null) return _fmtDate(p);
          }
        }
        if (lenient && value is num) return _fmtDate(excelSerialToDate(value));
        fail('expected date YYYY-MM-DD');
      case FieldType.time:
        if (value is String) {
          final m = _timeRe.firstMatch(value.trim());
          if (m != null) {
            final h = int.parse(m[1]!), mi = int.parse(m[2]!);
            final s = int.parse(m[3] ?? '0');
            if (h < 24 && mi < 60 && s < 60) {
              return '${_p2(h)}:${_p2(mi)}:${_p2(s)}';
            }
          }
        }
        if (lenient && value is num && value >= 0 && value < 1) {
          final secs = (value * 86400).round();
          return '${_p2(secs ~/ 3600)}:${_p2(secs % 3600 ~/ 60)}:${_p2(secs % 60)}';
        }
        fail('expected time HH:MM[:SS]');
      case FieldType.datetime:
        if (value is DateTime) return formatDateTime(value);
        if (value is String) {
          final p = DateTime.tryParse(value.trim());
          if (p != null) return formatDateTime(p);
        }
        if (lenient && value is num) {
          return formatDateTime(excelSerialToDate(value));
        }
        fail('expected ISO-8601 date-time');
      case FieldType.json:
        if (value is String) {
          try {
            return jsonEncode(jsonDecode(value));
          } on FormatException {
            fail('invalid JSON text');
          }
        }
        try {
          return jsonEncode(value);
        } on JsonUnsupportedObjectError {
          fail('value is not JSON-encodable');
        }
      case FieldType.blob:
        if (value is Uint8List) return value;
        if (value is List<int>) return Uint8List.fromList(value);
        if (lenient && value is String) {
          try {
            return base64Decode(value);
          } on FormatException {
            fail('expected base64 bytes');
          }
        }
        fail('expected bytes');
      case FieldType.fileRef:
      case FieldType.uuid:
        if (value is String && isUuid(value.trim())) {
          return value.trim().toLowerCase();
        }
        fail('expected UUID');
    }
  }

  Object? decode(FieldType type, Object? stored, {int scale = 2}) {
    if (stored == null) return null;
    return switch (type) {
      FieldType.decimal => formatScaled(stored as int, scale),
      FieldType.boolean => stored == 1,
      FieldType.json => jsonDecode(stored as String),
      _ => stored,
    };
  }

  Object _encodeDecimal(
      Object value, int scale, bool lenient, Never Function(String) fail) {
    String s;
    if (value is int) {
      s = '$value';
    } else if (value is double) {
      if (!value.isFinite) fail('not a finite number');
      // Doubles are converted through their shortest exact decimal text, then
      // checked against the scale: no silent rounding.
      s = value.toString();
      if (s.contains('e') || s.contains('E')) s = value.toStringAsFixed(scale);
    } else if (value is String) {
      s = value.trim();
      if (lenient) {
        s = s.replaceAll(RegExp(r'[\s  ]'), '');
        if (s.contains(',') && !s.contains('.')) s = s.replaceAll(',', '.');
      }
    } else {
      fail('expected decimal');
    }
    final m = _decRe.firstMatch(s);
    if (m == null) fail('expected decimal number');
    var frac = m[3] ?? '';
    // Trailing zeros beyond the scale are harmless ("1.500" with scale 2).
    while (frac.length > scale && frac.endsWith('0')) {
      frac = frac.substring(0, frac.length - 1);
    }
    if (frac.length > scale) {
      fail('more than $scale decimal places (no silent rounding)');
    }
    final digits = m[2]! + frac.padRight(scale, '0');
    final big = BigInt.parse(digits) * (m[1] == '-' ? BigInt.from(-1) : BigInt.one);
    if (big.bitLength > 63) fail('out of range');
    return big.toInt();
  }

  static String formatScaled(int v, int scale) {
    if (scale == 0) return '$v';
    final neg = v < 0;
    final s = v.abs().toString().padLeft(scale + 1, '0');
    final r = '${s.substring(0, s.length - scale)}.${s.substring(s.length - scale)}';
    return neg ? '-$r' : r;
  }
}

String _p2(int v) => v.toString().padLeft(2, '0');

bool _validYmd(RegExpMatch m) {
  final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
  if (mo < 1 || mo > 12 || d < 1) return false;
  final dt = DateTime.utc(y, mo, d);
  return dt.month == mo && dt.day == d;
}

String _fmtDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_p2(d.month)}-${_p2(d.day)}';

/// Canonical UTC timestamp with millisecond precision.
String formatDateTime(DateTime d) {
  final u = d.toUtc();
  return '${_fmtDate(u)}T${_p2(u.hour)}:${_p2(u.minute)}:${_p2(u.second)}.'
      '${u.millisecond.toString().padLeft(3, '0')}Z';
}

String nowIso() => formatDateTime(DateTime.now());

/// Excel (1900 date system) serial number to UTC date-time.
DateTime excelSerialToDate(num serial) {
  final base = DateTime.utc(1899, 12, 30);
  final ms = (serial * 86400000).round();
  return base.add(Duration(milliseconds: ms));
}
