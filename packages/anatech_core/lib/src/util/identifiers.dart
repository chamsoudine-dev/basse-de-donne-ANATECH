import '../errors.dart';

/// Rules for user-defined identifiers (table, column, index names).
///
/// Identifiers are restricted to a safe ASCII subset so that they can be
/// embedded in SQL after quoting without any injection risk, and so that
/// containers remain portable across platforms and tools.
class Identifiers {
  static final RegExp _pattern = RegExp(r'^[A-Za-z][A-Za-z0-9_]{0,62}$');

  /// Prefixes reserved for engine-managed objects.
  static const reservedPrefixes = ['_', 'sqlite_', 'anatech_'];

  /// System columns present on every user table.
  static const systemColumns = {
    '_id',
    '_version',
    '_created_at',
    '_updated_at',
    '_hlc',
  };

  static bool isValid(String name) {
    if (!_pattern.hasMatch(name)) return false;
    final lower = name.toLowerCase();
    for (final p in reservedPrefixes) {
      if (lower.startsWith(p)) return false;
    }
    return true;
  }

  static String validate(String name, {String kind = 'identifier'}) {
    if (!isValid(name)) {
      invalidArg(
          'Invalid $kind "$name": must start with a letter, contain only '
          'letters, digits and "_", be at most 63 characters and not use a '
          'reserved prefix (${reservedPrefixes.join(', ')}).',
          {'name': name, 'kind': kind});
    }
    return name;
  }

  /// Quotes an identifier for SQL. Only call with validated or system names.
  static String q(String name) => '"${name.replaceAll('"', '""')}"';
}
