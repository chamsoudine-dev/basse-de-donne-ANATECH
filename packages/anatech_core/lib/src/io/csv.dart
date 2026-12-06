import 'dart:convert';
import 'dart:io';

import '../errors.dart';

/// RFC 4180 CSV reader/writer with delimiter detection, BOM handling,
/// quoted fields containing delimiters, quotes and newlines.
class Csv {
  /// Guesses the delimiter from the first lines (',', ';', tab, '|').
  /// French-locale Excel exports use ';'.
  static String detectDelimiter(String sample) {
    final lines = sample.split(RegExp(r'\r?\n')).where((l) => l.isNotEmpty).take(5);
    var best = ',';
    var bestScore = -1;
    for (final d in [',', ';', '\t', '|']) {
      final counts = lines.map((l) => _countOutsideQuotes(l, d)).toList();
      if (counts.isEmpty || counts.first == 0) continue;
      final consistent = counts.every((c) => c == counts.first);
      final score = counts.first * (consistent ? 10 : 1);
      if (score > bestScore) {
        bestScore = score;
        best = d;
      }
    }
    return best;
  }

  static int _countOutsideQuotes(String line, String d) {
    var inQ = false, n = 0;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') inQ = !inQ;
      if (!inQ && ch == d) n++;
    }
    return n;
  }

  /// Parses a whole CSV text into rows.
  static List<List<String>> parse(String text, {String? delimiter}) {
    final p = CsvParser(delimiter ?? detectDelimiter(text.substring(0, text.length.clamp(0, 8192))));
    final rows = <List<String>>[];
    p.add(text, rows.add);
    p.close(rows.add);
    return rows;
  }

  /// Streams rows from a file with constant memory (UTF-8, BOM stripped).
  static Stream<List<String>> readFile(String path, {String? delimiter}) async* {
    final file = File(path);
    String delim;
    if (delimiter != null) {
      delim = delimiter;
    } else {
      final raf = file.openSync();
      final head = raf.readSync(8192);
      raf.closeSync();
      delim = detectDelimiter(utf8.decode(head, allowMalformed: true));
    }
    final parser = CsvParser(delim);
    final pending = <List<String>>[];
    var first = true;
    await for (var chunk in file.openRead().transform(utf8.decoder)) {
      if (first) {
        if (chunk.startsWith('\uFEFF')) chunk = chunk.substring(1);
        first = false;
      }
      parser.add(chunk, pending.add);
      yield* Stream.fromIterable(List.of(pending));
      pending.clear();
    }
    parser.close(pending.add);
    yield* Stream.fromIterable(pending);
  }

  static String _field(Object? v, String d, bool protectFormulas) {
    if (v == null) return '';
    final s = v is String ? v : '$v';
    final needs = s.contains(d) ||
        s.contains('"') ||
        s.contains('\n') ||
        s.contains('\r') ||
        s.startsWith(' ') ||
        s.endsWith(' ');
    // Neutralise spreadsheet formula injection (=, +, -, @ at start).
    final safe = (protectFormulas &&
            s.isNotEmpty &&
            '=+-@'.contains(s[0]) &&
            double.tryParse(s) == null)
        ? "'$s"
        : s;
    return needs || safe != s ? '"${safe.replaceAll('"', '""')}"' : safe;
  }

  /// [protectFormulas] prefixes text starting with = + - @ with an
  /// apostrophe (OWASP "CSV injection") so spreadsheets do not execute it.
  static String encodeRow(List<Object?> row,
          {String delimiter = ',', bool protectFormulas = true}) =>
      row.map((v) => _field(v, delimiter, protectFormulas)).join(delimiter);

  /// Writes rows to [sink] with CRLF line endings (RFC 4180) and a UTF-8 BOM
  /// so that Excel detects the encoding.
  static void write(IOSink sink, Iterable<List<Object?>> rows,
      {String delimiter = ',', bool bom = true, bool protectFormulas = true}) {
    if (bom) sink.write('\uFEFF');
    for (final r in rows) {
      sink.write(encodeRow(r,
          delimiter: delimiter, protectFormulas: protectFormulas));
      sink.write('\r\n');
    }
  }
}

/// Incremental CSV state machine.
class CsvParser {
  CsvParser(this.delimiter) {
    if (delimiter.length != 1) invalidArg('Delimiter must be one character');
  }
  final String delimiter;
  final StringBuffer _field = StringBuffer();
  List<String> _row = [];
  bool _inQuotes = false;
  bool _quotePending = false; // saw a quote inside quotes: escape or end?
  bool _lastWasCR = false;
  bool _fieldStarted = false;

  void add(String chunk, void Function(List<String>) emit) {
    for (var i = 0; i < chunk.length; i++) {
      final ch = chunk[i];
      if (_quotePending) {
        _quotePending = false;
        if (ch == '"') {
          _field.write('"');
          continue;
        }
        _inQuotes = false;
      }
      if (_inQuotes) {
        if (ch == '"') {
          _quotePending = true;
        } else {
          _field.write(ch);
        }
        continue;
      }
      if (_lastWasCR) {
        _lastWasCR = false;
        if (ch == '\n') continue;
      }
      if (ch == '"' && !_fieldStarted) {
        _inQuotes = true;
        _fieldStarted = true;
      } else if (ch == delimiter) {
        _endField();
      } else if (ch == '\n' || ch == '\r') {
        _lastWasCR = ch == '\r';
        _endRow(emit);
      } else {
        _field.write(ch);
        _fieldStarted = true;
      }
    }
  }

  void _endField() {
    _row.add(_field.toString());
    _field.clear();
    _fieldStarted = false;
  }

  void _endRow(void Function(List<String>) emit) {
    _endField();
    if (!(_row.length == 1 && _row.first.isEmpty)) emit(_row);
    _row = [];
  }

  void close(void Function(List<String>) emit) {
    if (_quotePending) {
      _quotePending = false;
      _inQuotes = false;
    }
    if (_inQuotes) {
      throw AnatechException(
          AnatechErrorCode.formatError, 'CSV ends inside a quoted field');
    }
    if (_field.isNotEmpty || _row.isNotEmpty || _fieldStarted) _endRow(emit);
  }
}
