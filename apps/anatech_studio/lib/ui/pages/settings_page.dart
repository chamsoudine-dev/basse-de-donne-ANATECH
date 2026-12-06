import 'package:material_ui/material_ui.dart';

import '../../state.dart';
import '../common.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.state});
  final StudioState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final l = context.l;
        return Scaffold(
          appBar: AppBar(title: Text(l.settings)),
          body: PageBody(
            children: [
              SectionCard(
                title: l.language,
                icon: Icons.language,
                child: SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'system', label: Text(l.system)),
                    const ButtonSegment(value: 'fr', label: Text('Français')),
                    const ButtonSegment(value: 'en', label: Text('English')),
                  ],
                  selected: {state.settings.locale ?? 'system'},
                  onSelectionChanged: (s) {
                    state.settings.locale = s.first == 'system' ? null : s.first;
                    state.saveSettings();
                  },
                ),
              ),
              SectionCard(
                title: l.theme,
                icon: Icons.palette_outlined,
                child: SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(value: ThemeMode.system, label: Text(l.system)),
                    ButtonSegment(value: ThemeMode.light, label: Text(l.light)),
                    ButtonSegment(value: ThemeMode.dark, label: Text(l.dark)),
                  ],
                  selected: {state.settings.themeMode},
                  onSelectionChanged: (s) {
                    state.settings.themeMode = s.first;
                    state.saveSettings();
                  },
                ),
              ),
              SectionCard(
                title: l.databasesFolder,
                icon: Icons.folder_outlined,
                trailing: canPickWritableFolders
                    ? TextButton(
                        onPressed: () async {
                          final d = await pickDirectoryPath();
                          if (d != null) await state.setDatabasesDirectory(d);
                        },
                        child: Text(l.change),
                      )
                    : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(state.databasesDirectory),
                    const SizedBox(height: 4),
                    Text(
                      canPickWritableFolders
                          ? l.databasesFolderHelpDesktop
                          : l.databasesFolderHelpAndroid,
                    ),
                    if (state.settings.databasesDirectory != null)
                      TextButton(
                        onPressed: () => state.setDatabasesDirectory(null),
                        child: Text(l.resetDefault),
                      ),
                  ],
                ),
              ),
              SectionCard(
                title: l.about,
                icon: Icons.info_outline,
                child: SelectableText(
                  'ANATECH Studio — AFRICA DIGITAL FACTORY\n'
                  '${l.deviceId}: ${state.anatech.deviceId}\n'
                  '${l.dataFolder}: ${state.supportDirectory}',
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
