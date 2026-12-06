/// Normalized error model for ANATECH.
///
/// Every failure surfaced by the engine is an [AnatechException] with a stable
/// [AnatechErrorCode]. Applications should branch on [code], never on
/// [message] (messages may change and are not localized).
library;

enum AnatechErrorCode {
  /// Invalid argument supplied by the caller (bad name, bad value...).
  invalidArgument,

  /// A value does not satisfy its column type or constraints.
  validationFailed,

  /// Target object (container, table, record, file...) does not exist.
  notFound,

  /// Target object already exists.
  alreadyExists,

  /// Unique / foreign key / not-null constraint violated in SQLite.
  constraintViolation,

  /// Optimistic concurrency check failed (record changed meanwhile).
  versionConflict,

  /// Operation would destroy data and was not explicitly confirmed.
  confirmationRequired,

  /// Container or database is not in a usable state (closed, locked...).
  invalidState,

  /// Container is locked by another process.
  locked,

  /// Wrong or missing encryption key.
  wrongKey,

  /// Data corruption or integrity check failure detected.
  corrupted,

  /// Unsupported format version (newer than this engine understands).
  unsupportedVersion,

  /// Caller lacks permission for this operation.
  permissionDenied,

  /// Feature not available under the current license.
  licenseRequired,

  /// Underlying I/O failure (disk full, permissions, missing file).
  io,

  /// Import / export parsing failure.
  formatError,

  /// Synchronisation failure.
  sync,

  /// Unexpected internal error.
  internal,
}

class AnatechException implements Exception {
  AnatechException(this.code, this.message, {this.details, this.cause});

  final AnatechErrorCode code;
  final String message;

  /// Machine-readable context (column name, row number...).
  final Map<String, Object?>? details;

  /// Original error, if any.
  final Object? cause;

  @override
  String toString() {
    final d = details == null || details!.isEmpty ? '' : ' $details';
    return 'AnatechException(${code.name}): $message$d';
  }
}

/// Convenience throwers.
Never invalidArg(String message, [Map<String, Object?>? details]) =>
    throw AnatechException(AnatechErrorCode.invalidArgument, message,
        details: details);
