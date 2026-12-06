import 'package:material_ui/material_ui.dart';

import '../common.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final sections = [
      (Icons.storage, l.helpWhatTitle, l.helpWhat),
      (Icons.table_chart_outlined, l.helpTablesTitle, l.helpTables),
      (Icons.import_export, l.helpExcelTitle, l.helpExcel),
      (Icons.backup_outlined, l.helpBackupTitle, l.helpBackup),
      (Icons.lock_outline, l.helpSecurityTitle, l.helpSecurity),
      (Icons.sync, l.helpSyncTitle, l.helpSync),
      (Icons.workspace_premium_outlined, l.helpLicenseTitle, l.helpLicense),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.help)),
      body: PageBody(
        children: [
          for (final (icon, title, body) in sections)
            SectionCard(title: title, icon: icon, child: Text(body)),
        ],
      ),
    );
  }
}
