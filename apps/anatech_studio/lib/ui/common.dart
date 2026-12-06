import 'dart:io';
import 'dart:typed_data';

import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';

extension L10nX on BuildContext {
  AppLocalizations get l => AppLocalizations.of(this);
}

/// User-facing message for an error, localized by error code. The technical
/// message is kept as detail (it never contains secrets).
String errorText(BuildContext context, Object e) {
  final l = context.l;
  if (e is! AnatechException) return l.errUnexpected(e.toString());
  final head = switch (e.code) {
    AnatechErrorCode.wrongKey => l.errWrongKey,
    AnatechErrorCode.locked => l.errLocked,
    AnatechErrorCode.corrupted => l.errCorrupted,
    AnatechErrorCode.permissionDenied => l.errPermission,
    AnatechErrorCode.licenseRequired => l.errLicense,
    AnatechErrorCode.versionConflict => l.errVersionConflict,
    AnatechErrorCode.constraintViolation => l.errConstraint,
    AnatechErrorCode.validationFailed => l.errValidation,
    AnatechErrorCode.unsupportedVersion => l.errUnsupportedVersion,
    AnatechErrorCode.io => l.errIo,
    AnatechErrorCode.formatError => l.errFormat,
    AnatechErrorCode.notFound => l.errNotFound,
    AnatechErrorCode.alreadyExists => l.errAlreadyExists,
    AnatechErrorCode.confirmationRequired => l.errConfirmation,
    AnatechErrorCode.sync => l.errSync,
    _ => l.errGeneric,
  };
  return '$head\n${e.message}';
}

Future<void> showError(BuildContext context, Object e) async {
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.error_outline),
      title: Text(c.l.error),
      content: SingleChildScrollView(child: SelectableText(errorText(c, e))),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(c.l.ok))],
    ),
  );
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Runs [action] with a blocking progress dialog; shows errors. Returns
/// null when the action failed.
Future<T?> runTask<T>(BuildContext context, String label, Future<T> Function() action) async {
  final nav = Navigator.of(context, rootNavigator: true);
  var open = true;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Expanded(child: Text(label)),
          ],
        ),
      ),
    ),
  ).whenComplete(() => open = false);
  // Let the dialog paint before synchronous engine work starts.
  await Future<void>.delayed(const Duration(milliseconds: 50));
  try {
    final r = await action();
    if (open) nav.pop();
    return r;
  } catch (e) {
    if (open) nav.pop();
    if (context.mounted) await showError(context, e);
    return null;
  }
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  String? confirmLabel,
  bool danger = false,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(c.l.cancel)),
        FilledButton(
          style: danger
              ? FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error)
              : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirmLabel ?? c.l.confirm),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Asks for one text value. [obscure] for passwords/keys.
Future<String?> prompt(
  BuildContext context,
  String title, {
  String label = '',
  String initial = '',
  bool obscure = false,
  String? hint,
}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        obscureText: obscure,
        decoration: InputDecoration(labelText: label, hintText: hint),
        onSubmitted: (v) => Navigator.pop(c, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(c.l.cancel)),
        FilledButton(onPressed: () => Navigator.pop(c, ctrl.text), child: Text(c.l.ok)),
      ],
    ),
  );
}

/// Asks to type [expected] to confirm a destructive action.
Future<bool> confirmByTyping(
  BuildContext context,
  String title,
  String message,
  String expected,
) async {
  final v = await prompt(context, title, label: message, hint: expected);
  return v != null && v.trim() == expected;
}

// ------------------------------------------------------------------- files

/// Lets the user choose a file to read. Returns a readable local path.
/// On Android the picker gives a private cached copy, which is what the
/// engine needs (it never writes into the user's original).
Future<String?> pickInputFile({List<String>? extensions}) async {
  final files = await FilePicker.pickFiles(
    type: extensions == null ? FileType.any : FileType.custom,
    allowedExtensions: extensions,
  );
  if (files.isEmpty) return null;
  return files.first.path;
}

/// Lets the user choose a folder. Returns null when cancelled or when the
/// platform only offers a content:// URI (Android SAF tree): callers then
/// write into app storage and offer "Save a copy".
Future<String?> pickDirectoryPath() async {
  final uri = await FilePicker.pickDirectory();
  if (uri == null || uri.scheme != 'file') return null;
  return uri.toFilePath();
}

bool get canPickWritableFolders => !Platform.isAndroid && !Platform.isIOS;

/// Saves a copy of a file the app produced to a place the user chooses
/// (Downloads, USB drive, cloud folder, …). Streams large files.
Future<bool> saveCopyAs(String path) async {
  final name = p.basename(path);
  final Uri? r;
  if (FilePicker.supportsSaveFileFromStream) {
    r = await FilePicker.saveFileFromStream(
      fileName: name,
      data: File(path).openRead().map((c) => c is Uint8List ? c : Uint8List.fromList(c)),
    );
  } else {
    r = await FilePicker.saveFile(fileName: name, bytes: await File(path).readAsBytes());
  }
  return r != null;
}

// -------------------------------------------------------------------- logo

/// ANATECH logo drawn in code (no image asset needed): three stacked
/// database discs forming an "A" silhouette.
class AnatechLogo extends StatelessWidget {
  const AnatechLogo({super.key, this.size = 64});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _LogoPainter(Theme.of(context).colorScheme));
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.cs);
  final ColorScheme cs;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final bg = Paint()..color = cs.primary;
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(w * 0.22)), bg);
    final fg = Paint()
      ..color = cs.onPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.07
      ..strokeCap = StrokeCap.round;
    // "A" made of two strokes and a disc-shaped crossbar.
    final path = Path()
      ..moveTo(w * 0.24, w * 0.80)
      ..lineTo(w * 0.50, w * 0.18)
      ..lineTo(w * 0.76, w * 0.80);
    canvas.drawPath(path, fg);
    final disc = Rect.fromCenter(
      center: Offset(w * 0.5, w * 0.60),
      width: w * 0.46,
      height: w * 0.16,
    );
    canvas.drawOval(disc, Paint()..color = cs.primary);
    canvas.drawOval(disc, fg..strokeWidth = w * 0.05);
    canvas.drawCircle(Offset(w * 0.5, w * 0.18), w * 0.05, Paint()..color = cs.tertiaryContainer);
  }

  @override
  bool shouldRepaint(covariant _LogoPainter old) => old.cs != cs;
}

/// A section card with a title.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.icon,
  });
  final String title;
  final Widget child;
  final Widget? trailing;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[Icon(icon), const SizedBox(width: 8)],
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    ),
  );
}

/// Page scaffold body with padding and scrolling.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    ],
  );
}

String fieldTypeLabel(BuildContext context, FieldType t) {
  final l = context.l;
  return switch (t) {
    FieldType.text => l.typeText,
    FieldType.integer => l.typeInteger,
    FieldType.decimal => l.typeDecimal,
    FieldType.boolean => l.typeBoolean,
    FieldType.date => l.typeDate,
    FieldType.time => l.typeTime,
    FieldType.datetime => l.typeDatetime,
    FieldType.json => l.typeJson,
    FieldType.blob => l.typeBlob,
    FieldType.fileRef => l.typeFile,
    FieldType.uuid => l.typeReference,
  };
}
