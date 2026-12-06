import '../errors.dart';

/// Comparison operators available in [Filter].
enum FilterOp {
  eq,
  ne,
  lt,
  lte,
  gt,
  gte,
  contains,
  startsWith,
  endsWith,
  inList,
  isNull,
  isNotNull,
}

/// A single condition on a column. Conditions in a [Query] are AND-ed.
class Filter {
  const Filter(this.field, this.op, [this.value]);
  const Filter.eq(this.field, this.value) : op = FilterOp.eq;
  const Filter.contains(this.field, String this.value)
      : op = FilterOp.contains;

  final String field;
  final FilterOp op;
  final Object? value;

  Map<String, Object?> toJson() => {'field': field, 'op': op.name, 'value': value};
  factory Filter.fromJson(Map<String, Object?> j) =>
      Filter(j['field'] as String, FilterOp.values.byName(j['op'] as String),
          j['value']);
}

class Sort {
  const Sort(this.field, {this.descending = false});
  final String field;
  final bool descending;
}

class Query {
  const Query({
    this.where = const [],
    this.search,
    this.orderBy = const [],
    this.limit = 100,
    this.offset = 0,
    this.withTotal = false,
  });

  final List<Filter> where;

  /// Case-insensitive substring searched in every text-like column.
  final String? search;
  final List<Sort> orderBy;

  /// Page size. Use a bounded value: unbounded reads are refused above
  /// [maxLimit] to protect memory on mobile devices.
  final int limit;
  final int offset;

  /// Also compute the total number of matching rows (extra COUNT query).
  final bool withTotal;

  static const maxLimit = 100000;

  Query copyWith({int? limit, int? offset, bool? withTotal}) => Query(
      where: where,
      search: search,
      orderBy: orderBy,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
      withTotal: withTotal ?? this.withTotal);

  void check() {
    if (limit < 0 || limit > maxLimit) {
      invalidArg('Query limit must be between 0 and $maxLimit');
    }
    if (offset < 0) invalidArg('Query offset must be >= 0');
  }
}

/// A row of a user table, with its system metadata.
class Record {
  Record({
    required this.id,
    required this.version,
    required this.createdAt,
    required this.updatedAt,
    required this.values,
  });

  final String id;
  final int version;
  final String createdAt;
  final String updatedAt;

  /// Column values in API form (decimals as exact strings, booleans as bool,
  /// JSON decoded).
  final Map<String, Object?> values;

  Object? operator [](String column) => values[column];

  Map<String, Object?> toJson() => {
        '_id': id,
        '_version': version,
        '_created_at': createdAt,
        '_updated_at': updatedAt,
        ...values,
      };

  @override
  String toString() => 'Record($id v$version $values)';
}

class QueryResult {
  QueryResult(this.records, {this.total});
  final List<Record> records;

  /// Total matching rows, when requested with [Query.withTotal].
  final int? total;
}
