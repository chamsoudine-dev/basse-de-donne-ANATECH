import 'dart:io';

import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:anatech_studio/main.dart';
import 'package:anatech_studio/state.dart';
import 'package:anatech_studio/ui/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// These tests drive the real ANATECH engine (SQLite files in a temp
/// folder) through the Studio widgets.
void main() {
  late Directory dir;
  late StudioState state;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('anatech_studio_test_');
    state = await StudioState.load(dir.path);
    state.settings.locale = 'en';
  });

  tearDown(() async {
    await state.closeCurrent();
    await state.anatech.closeAll();
    dir.deleteSync(recursive: true);
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StudioApp(state: state));
    await tester.pumpAndSettle();
  }

  testWidgets('home shows logo, actions and empty recent list', (tester) async {
    await pumpApp(tester);
    expect(find.byType(AnatechLogo), findsWidgets);
    expect(find.text('New database'), findsOneWidget);
    expect(find.text('Restore a backup'), findsOneWidget);
    expect(find.textContaining('No recent database'), findsOneWidget);
    expect(find.textContaining('Edition: community'), findsOneWidget);
  });

  testWidgets('create a database from the UI, then add a record', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('home.create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('newdb.name')), 'Boutique Test');
    await tester.tap(find.byKey(const Key('newdb.submit')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(state.current, isNotNull);
    expect(state.current!.name, 'Boutique Test');
    expect(find.textContaining('Boutique Test — Dashboard'), findsOneWidget);

    // Schema through the SDK, data through the UI.
    await state.current!.createTable(
      TableDef(
        'clients',
        columns: const [
          ColumnDef('nom', FieldType.text, required: true),
          ColumnDef('solde', FieldType.decimal, scale: 0),
        ],
      ),
    );
    state.touch();
    await tester.tap(find.text('Data').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('records.add')));
    await tester.pumpAndSettle();
    final fields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    await tester.enterText(fields.at(0), 'Awa');
    await tester.enterText(fields.at(1), '15000');
    await tester.tap(find.byKey(const Key('record.save')));
    await tester.pumpAndSettle();
    expect(await state.current!.count('clients'), 1);
    expect(find.text('Awa'), findsOneWidget);
    expect(find.text('15000'), findsOneWidget);
    await tester.runAsync(state.closeCurrent);
  });

  testWidgets('required value missing shows a localized validation error', (tester) async {
    await pumpApp(tester);
    final db = await state.create('Val');
    await db.createTable(
      TableDef('t', columns: const [ColumnDef('nom', FieldType.text, required: true)]),
    );
    state.touch();
    await tester.pumpAndSettle();
    final ctx = tester.element(find.byType(Scaffold).first);
    final msg = errorText(ctx, AnatechException(AnatechErrorCode.validationFailed, 'x'));
    expect(msg, startsWith('Invalid value.'));
    await expectLater(db.insert('t', {'nom': ''}), throwsA(isA<AnatechException>()));
    await tester.runAsync(state.closeCurrent);
  });

  testWidgets('switching to French translates the home screen', (tester) async {
    state.settings.locale = 'fr';
    await pumpApp(tester);
    expect(find.text('Nouvelle base'), findsOneWidget);
    expect(find.text('Restaurer une sauvegarde'), findsOneWidget);
  });

  test('damaged settings file never blocks startup', () async {
    final d = Directory.systemTemp.createTempSync('anatech_studio_bad_');
    File('${d.path}/studio_settings.json').writeAsStringSync('{not json');
    final s = await StudioState.load(d.path);
    expect(s.settings.locale, isNull);
    await s.anatech.closeAll();
    d.deleteSync(recursive: true);
  });

  test('secure key vault degrades gracefully without a platform channel', () async {
    final v = KeyVault();
    expect(await v.read('x'), isNull);
    expect(await v.write('x', 'k'), isFalse);
  });

  test('formatBytes', () {
    expect(formatBytes(512), '512 B');
    expect(formatBytes(1536), '1.5 KB');
    expect(formatBytes(5 * 1024 * 1024), '5.0 MB');
  });
}
