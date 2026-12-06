import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

import '../engine/types.dart';
import '../errors.dart';
import '../util/zip_writer.dart';

/// Minimal, dependency-light XLSX (Office Open XML SpreadsheetML) support.
///
/// Implemented in-house on top of `archive` + `xml` instead of depending on
/// an unmaintained Excel package (see ADR-0005). Reads values (shared
/// strings, inline strings, numbers, booleans, dates via number formats);
/// formulas are read as their cached value. Writes typed cells with a bold
/// header row and real Excel dates.
class XlsxSheetInfo {
  XlsxSheetInfo(this.name, this.path);
  final String name;
  final String path;
}

class XlsxReader {
  XlsxReader._(this._input, this._archive) {
    _loadWorkbook();
  }

  factory XlsxReader.open(String path) {
    final input = InputFileStream(path);
    try {
      return XlsxReader._(input, ZipDecoder().decodeStream(input));
    } on AnatechException {
      input.closeSync();
      rethrow;
    } on Object catch (e) {
      input.closeSync();
      throw AnatechException(AnatechErrorCode.formatError, 'Not a valid .xlsx file', cause: e);
    }
  }

  final InputFileStream _input;
  final Archive _archive;
  final List<XlsxSheetInfo> sheets = [];
  final List<String> _shared = [];
  final Set<int> _dateStyles = {};

  void close() => _input.closeSync();

  String _text(String name) {
    final f = _archive.findFile(name);
    if (f == null) {
      throw AnatechException(AnatechErrorCode.formatError, 'Missing $name in xlsx');
    }
    return utf8.decode(f.readBytes()!, allowMalformed: true);
  }

  String? _textOpt(String name) => _archive.findFile(name) == null ? null : _text(name);

  void _loadWorkbook() {
    final wb = XmlDocument.parse(_text('xl/workbook.xml'));
    final rels = XmlDocument.parse(_text('xl/_rels/workbook.xml.rels'));
    final targets = <String, String>{
      for (final r in rels.findAllElements('Relationship'))
        r.getAttribute('Id')!: r.getAttribute('Target')!,
    };
    for (final s in wb.findAllElements('sheet')) {
      final rid = s.attributes.firstWhere((a) => a.name.local == 'id').value;
      var t = targets[rid]!;
      t = t.startsWith('/') ? t.substring(1) : 'xl/$t';
      sheets.add(XlsxSheetInfo(s.getAttribute('name')!, p.posix.normalize(t)));
    }
    final ss = _textOpt('xl/sharedStrings.xml');
    if (ss != null) {
      for (final si in XmlDocument.parse(ss).findAllElements('si')) {
        _shared.add(
          si
              .findAllElements('t')
              .where((t) => t.parentElement?.name.local != 'rPh')
              .map((t) => t.innerText)
              .join(),
        );
      }
    }
    final st = _textOpt('xl/styles.xml');
    if (st != null) {
      final doc = XmlDocument.parse(st);
      final customDate = <int>{};
      for (final nf in doc.findAllElements('numFmt')) {
        final code = (nf.getAttribute('formatCode') ?? '')
            .replaceAll(RegExp(r'"[^"]*"|\[[^\]]*\]'), '')
            .toLowerCase();
        if (RegExp(r'[dy]|(^|[^a-z])m{1,4}([^a-z]|$)').hasMatch(code) && !code.contains('0.0')) {
          customDate.add(int.parse(nf.getAttribute('numFmtId')!));
        }
      }
      final xfs = doc.findAllElements('cellXfs').firstOrNull;
      if (xfs != null) {
        var i = 0;
        for (final xf in xfs.findElements('xf')) {
          final id = int.tryParse(xf.getAttribute('numFmtId') ?? '0') ?? 0;
          if ((id >= 14 && id <= 22) || (id >= 45 && id <= 47) || customDate.contains(id)) {
            _dateStyles.add(i);
          }
          i++;
        }
      }
    }
  }

  static int columnIndex(String ref) {
    var n = 0;
    for (final c in ref.codeUnits) {
      if (c >= 65 && c <= 90) {
        n = n * 26 + (c - 64);
      } else if (c >= 97 && c <= 122) {
        n = n * 26 + (c - 96);
      } else {
        break;
      }
    }
    return n - 1;
  }

  /// Rows of a sheet (by name, default first). Values are String, num,
  /// bool, DateTime (date-formatted numbers) or null.
  Iterable<List<Object?>> rows([String? sheetName]) sync* {
    if (sheets.isEmpty) return;
    final sheet = sheetName == null
        ? sheets.first
        : sheets.firstWhere(
            (s) => s.name == sheetName,
            orElse: () =>
                throw AnatechException(AnatechErrorCode.notFound, 'Sheet "$sheetName" not found'),
          );
    final xml = _text(sheet.path);
    List<Object?>? row;
    var rowIndex = -1;
    var col = -1;
    String? type;
    int? style;
    final value = StringBuffer();
    var inValue = false;
    var inInlineT = false;
    for (final ev in parseEvents(xml)) {
      if (ev is XmlStartElementEvent) {
        switch (ev.localName) {
          case 'row':
            final r = ev.attributes.where((a) => a.localName == 'r').firstOrNull;
            final idx = r == null ? rowIndex + 1 : int.parse(r.value) - 1;
            // Emit empty rows for gaps so row numbers stay meaningful.
            while (rowIndex + 1 < idx) {
              rowIndex++;
              yield <Object?>[];
            }
            rowIndex = idx;
            row = [];
            col = -1;
            if (ev.isSelfClosing) {
              yield row;
              row = null;
            }
          case 'c':
            final r = ev.attributes.where((a) => a.localName == 'r').firstOrNull;
            col = r == null ? col + 1 : columnIndex(r.value);
            type = ev.attributes.where((a) => a.localName == 't').firstOrNull?.value;
            style = int.tryParse(
              ev.attributes.where((a) => a.localName == 's').firstOrNull?.value ?? '',
            );
            value.clear();
            if (ev.isSelfClosing) _put(row!, col, null);
          case 'v':
            inValue = true;
          case 't':
            if (type == 'inlineStr') inInlineT = true;
        }
      } else if (ev is XmlTextEvent || ev is XmlCDATAEvent) {
        final text = ev is XmlTextEvent ? ev.value : (ev as XmlCDATAEvent).value;
        if (inValue || inInlineT) value.write(text);
      } else if (ev is XmlEndElementEvent) {
        switch (ev.localName) {
          case 'v':
            inValue = false;
          case 't':
            inInlineT = false;
          case 'c':
            _put(row!, col, _convert(value.toString(), type, style));
          case 'row':
            yield row!;
            row = null;
        }
      }
    }
  }

  void _put(List<Object?> row, int col, Object? v) {
    while (row.length < col) {
      row.add(null);
    }
    if (row.length == col) {
      row.add(v);
    } else {
      row[col] = v;
    }
  }

  Object? _convert(String raw, String? type, int? style) {
    switch (type) {
      case 's':
        final i = int.tryParse(raw);
        return i == null || i >= _shared.length ? null : _shared[i];
      case 'inlineStr':
      case 'str':
        return raw;
      case 'b':
        return raw == '1';
      case 'e':
        return null;
      case 'd':
        return DateTime.tryParse(raw);
    }
    if (raw.isEmpty) return null;
    final n = num.tryParse(raw);
    if (n == null) return raw;
    if (style != null && _dateStyles.contains(style)) return excelSerialToDate(n);
    return n is double && n == n.truncateToDouble() && n.abs() < 9007199254740992 ? n.toInt() : n;
  }
}

/// Streaming XLSX writer: each sheet is written to a temp file, so large
/// exports do not need to fit in memory.
class XlsxWriter {
  XlsxWriter(this.path) : _tmp = Directory.systemTemp.createTempSync('anatech_xlsx_');

  final String path;
  final Directory _tmp;
  final List<String> _sheetNames = [];
  RandomAccessFile? _sink;
  final StringBuffer _buf = StringBuffer();
  int _row = 0;

  void _write(String s) {
    _buf.write(s);
    if (_buf.length > (1 << 20)) _flush();
  }

  void _flush() {
    if (_buf.isEmpty) return;
    _sink!.writeFromSync(utf8.encode(_buf.toString()));
    _buf.clear();
  }

  static final _invalidXml = RegExp('[\\x00-\\x08\\x0B\\x0C\\x0E-\\x1F\\uFFFE\\uFFFF]');

  static final _needsEscape = RegExp('[&<>"\\x00-\\x08\\x0B\\x0C\\x0E-\\x1F\\uFFFE\\uFFFF]');

  static String esc(String s) => !_needsEscape.hasMatch(s)
      ? s
      : s
            .replaceAll(_invalidXml, '')
            .replaceAll('&', '&amp;')
            .replaceAll('<', '&lt;')
            .replaceAll('>', '&gt;')
            .replaceAll('"', '&quot;');

  static String sanitizeSheetName(String name, Iterable<String> taken) {
    var n = name.replaceAll(RegExp(r'[\[\]:*?/\\]'), '_').trim();
    if (n.isEmpty) n = 'Sheet';
    if (n.length > 31) n = n.substring(0, 31);
    final base = n;
    var i = 2;
    while (taken.any((t) => t.toLowerCase() == n.toLowerCase())) {
      final suffix = ' ($i)';
      n = '${base.substring(0, base.length.clamp(0, 31 - suffix.length))}$suffix';
      i++;
    }
    return n;
  }

  static String columnName(int index) {
    var n = index + 1;
    final b = StringBuffer();
    final chars = <String>[];
    while (n > 0) {
      final r = (n - 1) % 26;
      chars.insert(0, String.fromCharCode(65 + r));
      n = (n - 1) ~/ 26;
    }
    b.writeAll(chars);
    return b.toString();
  }

  void beginSheet(String name) {
    _endSheet();
    final n = sanitizeSheetName(name, _sheetNames);
    _sheetNames.add(n);
    _sink = File(
      p.join(_tmp.path, 'sheet${_sheetNames.length}.xml'),
    ).openSync(mode: FileMode.write);
    _write(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" '
      'activePane="bottomLeft" state="frozen"/></sheetView></sheetViews><sheetData>',
    );
    _row = 0;
  }

  /// Writes a row. Values: String, num, bool, DateTime, or null.
  void addRow(List<Object?> values, {bool header = false}) {
    if (_sink == null) throw StateError('beginSheet first');
    final s = _buf;
    _row++;
    s.write('<row r="$_row">');
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == null) continue;
      final ref = '${columnName(i)}$_row';
      if (header) {
        s.write(
          '<c r="$ref" t="inlineStr" s="3"><is><t xml:space="preserve">${esc('$v')}</t></is></c>',
        );
      } else if (v is bool) {
        s.write('<c r="$ref" t="b"><v>${v ? 1 : 0}</v></c>');
      } else if (v is num) {
        if (v.isFinite) s.write('<c r="$ref"><v>$v</v></c>');
      } else if (v is DateTime) {
        final serial = v.toUtc().difference(DateTime.utc(1899, 12, 30)).inMilliseconds / 86400000;
        final isDate = v.hour == 0 && v.minute == 0 && v.second == 0 && v.millisecond == 0;
        s.write('<c r="$ref" s="${isDate ? 1 : 2}"><v>$serial</v></c>');
      } else {
        s.write('<c r="$ref" t="inlineStr"><is><t xml:space="preserve">${esc('$v')}</t></is></c>');
      }
    }
    s.write('</row>');
    if (s.length > (1 << 20)) _flush();
  }

  void _endSheet() {
    final s = _sink;
    if (s == null) return;
    _write('</sheetData></worksheet>');
    _flush();
    s.closeSync();
    _sink = null;
  }

  Future<void> close() async {
    _endSheet();
    if (_sheetNames.isEmpty) {
      beginSheet('Sheet1');
      _endSheet();
    }
    final enc = ZipStreamWriter(path, zip64: false);
    var ok = false;
    try {
      void addText(String name, String text) => enc.addString(name, text);
      final n = _sheetNames.length;
      addText(
        '[Content_Types].xml',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
            '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
            '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            '<Default Extension="xml" ContentType="application/xml"/>'
            '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
            '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
            '${List.generate(n, (i) => '<Override PartName="/xl/worksheets/sheet${i + 1}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>').join()}'
            '</Types>',
      );
      addText(
        '_rels/.rels',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
            '</Relationships>',
      );
      addText(
        'xl/workbook.xml',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
            '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
            'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>'
            '${List.generate(n, (i) => '<sheet name="${esc(_sheetNames[i])}" sheetId="${i + 1}" r:id="rId${i + 1}"/>').join()}'
            '</sheets></workbook>',
      );
      addText(
        'xl/_rels/workbook.xml.rels',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '${List.generate(n, (i) => '<Relationship Id="rId${i + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet${i + 1}.xml"/>').join()}'
            '<Relationship Id="rId${n + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
            '</Relationships>',
      );
      addText(
        'xl/styles.xml',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
            '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            '<numFmts count="1"><numFmt numFmtId="164" formatCode="yyyy-mm-dd hh:mm:ss"/></numFmts>'
            '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
            '<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>'
            '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
            '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
            '<cellXfs count="4">'
            '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
            '<xf numFmtId="14" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
            '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
            '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
            '</cellXfs></styleSheet>',
      );
      for (var i = 0; i < n; i++) {
        enc.addFile(
          'xl/worksheets/sheet${i + 1}.xml',
          File(p.join(_tmp.path, 'sheet${i + 1}.xml')),
        );
      }
      enc.close();
      ok = true;
    } finally {
      if (!ok) {
        enc.abort();
        final f = File(path);
        if (f.existsSync()) f.deleteSync();
      }
      _tmp.deleteSync(recursive: true);
    }
  }
}
