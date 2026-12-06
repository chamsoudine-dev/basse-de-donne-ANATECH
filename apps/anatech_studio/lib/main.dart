import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'l10n/app_localizations.dart';
import 'state.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // App-private support directory: survives updates; on Android it is
  // removed on uninstall, which is why Studio offers backups/exports to
  // user-visible locations (see docs/USER_GUIDE.md).
  final support = await getApplicationSupportDirectory();
  final state = await StudioState.load(support.path);
  runApp(StudioApp(state: state));
}

class StudioApp extends StatelessWidget {
  const StudioApp({super.key, required this.state});
  final StudioState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        const seed = Color(0xFF0B6E4F); // ANATECH green
        return MaterialApp(
          title: 'ANATECH Studio',
          debugShowCheckedModeBanner: false,
          locale: state.settings.locale == null ? null : Locale(state.settings.locale!),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          themeMode: state.settings.themeMode,
          theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true),
          darkTheme: ThemeData(
            colorSchemeSeed: seed,
            brightness: Brightness.dark,
            useMaterial3: true,
          ),
          home: HomePage(state: state),
        );
      },
    );
  }
}
