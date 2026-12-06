// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get about => 'About';

  @override
  String get accessControlHelp =>
      'Optional users and roles for this database. As soon as one user exists, a login is required to open it. Passwords are stored as PBKDF2 hashes only. This protects against casual access, not against someone who copies the file: use encryption for that.';

  @override
  String get actions => 'Actions';

  @override
  String get addColumn => 'Add column';

  @override
  String get addIndex => 'Add index';

  @override
  String get addRecord => 'New record';

  @override
  String get addUser => 'Add user';

  @override
  String get allCategories => 'All categories';

  @override
  String get allChanges => 'All changes';

  @override
  String get allTables => 'All tables';

  @override
  String get allowedValues => 'Allowed values';

  @override
  String get apply => 'Apply';

  @override
  String auditChainBroken(int seq) {
    return 'Audit chain broken at entry #$seq: the log was altered outside ANATECH';
  }

  @override
  String get auditChainOk => 'Audit chain intact';

  @override
  String get auditLog => 'Audit log';

  @override
  String get autoBackup => 'Automatic backups';

  @override
  String autoBackupDone(String path) {
    return 'Automatic backup created: $path';
  }

  @override
  String autoBackupEvery(int hours) {
    return 'Automatic backup every $hours h';
  }

  @override
  String autoBackupFailed(String error) {
    return 'Automatic backup failed: $error';
  }

  @override
  String get autoBackupOff => 'Automatic backups are off';

  @override
  String get backingUp => 'Creating and verifying the backup…';

  @override
  String get backup => 'Backup';

  @override
  String get backupAdvice => 'No backup yet: create one and keep a copy outside this device.';

  @override
  String backupCreated(String path) {
    return 'Backup created: $path';
  }

  @override
  String get backupCreatedTitle => 'Backup created and verified';

  @override
  String get backupHelp =>
      'A consistent snapshot of the database (and its files) is packed into a single .afdbpack file, then re-read and verified.';

  @override
  String backupInfo(String date, int tables, int rows, int entries) {
    return 'Created $date\n$tables tables, $rows rows, $entries files in the pack';
  }

  @override
  String get backupInvalid => 'Backup damaged or unreadable';

  @override
  String get backupNow => 'Back up now';

  @override
  String get backupPassword => 'Backup password';

  @override
  String get backupPasswordHelp =>
      'If set, the backup is encrypted. Without this password it cannot be restored.';

  @override
  String get backupPasswordOptional => 'Password (optional)';

  @override
  String get backupValid => 'Backup verified';

  @override
  String get blobNotEditable => 'Binary value: not editable here';

  @override
  String get bundlePassword => 'Bundle password';

  @override
  String get bundlePasswordHelp =>
      'Recommended when the file travels by USB key, e-mail or messaging';

  @override
  String get cancel => 'Cancel';

  @override
  String get catAttachments => 'Attachments';

  @override
  String get catAudio => 'Audio';

  @override
  String get catDocuments => 'Documents';

  @override
  String get catImages => 'Images';

  @override
  String get catVideo => 'Videos';

  @override
  String get change => 'Change';

  @override
  String get changeKey => 'Change key';

  @override
  String get checkIntegrity => 'Check integrity';

  @override
  String get checking => 'Checking…';

  @override
  String get chooseFile => 'Choose a file';

  @override
  String get chooseFileToImport => 'Choose a file (Excel, CSV, JSON)';

  @override
  String get cleanOrphans => 'Remove orphan files';

  @override
  String get cleaning => 'Cleaning…';

  @override
  String get closeDatabase => 'Close database';

  @override
  String get columnName => 'Column name';

  @override
  String get columns => 'Columns';

  @override
  String columnsCount(int n) {
    return '$n column(s)';
  }

  @override
  String get commaSeparated => 'Separate values with commas';

  @override
  String get compactLog => 'Compact the change log';

  @override
  String get compactLogHelp =>
      'Removes the content of changes already received by every known device. Identifiers are kept so nothing can be applied twice.';

  @override
  String compacted(int n) {
    return '$n change(s) compacted';
  }

  @override
  String get computing => 'Computing…';

  @override
  String get configure => 'Configure';

  @override
  String get confirm => 'Confirm';

  @override
  String get confirmKey => 'Confirm the key';

  @override
  String get confirmPassword => 'Confirm password';

  @override
  String get conflictPolicy => 'Sync conflict policy';

  @override
  String conflicts(int n) {
    return 'Conflicts ($n)';
  }

  @override
  String get conflictsHelp =>
      'When two devices changed the same value differently, nothing is overwritten silently: choose the right value here.';

  @override
  String get container => 'Container';

  @override
  String get copyBackupAdvice =>
      'The backup is stored inside the database folder. Save a copy elsewhere (USB key, computer, cloud folder) so it survives the loss of this device.';

  @override
  String corruptedFiles(int n) {
    return '$n damaged file(s)';
  }

  @override
  String get create => 'Create';

  @override
  String get createBackup => 'Create backup';

  @override
  String get createdAt => 'Created';

  @override
  String get creating => 'Creating…';

  @override
  String get currentKey => 'Current key';

  @override
  String get dark => 'Dark';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get dataFolder => 'Application data';

  @override
  String get dataNeverLocked =>
      'Whatever the license state (none, expired, removed), your data stays readable, exportable and recoverable.';

  @override
  String get databaseClosed => 'The database is closed.';

  @override
  String get databaseName => 'Database name';

  @override
  String get databasesFolder => 'Databases folder';

  @override
  String get databasesFolderHelpAndroid =>
      'On Android, databases live in the app\'s private storage. They are removed if the app is uninstalled: keep backups (Save a copy) outside the app.';

  @override
  String get databasesFolderHelpDesktop =>
      'New databases are created here. Uninstalling Studio never deletes this folder.';

  @override
  String decimalHelp(int scale) {
    return 'Exact decimal, $scale digit(s) after the point';
  }

  @override
  String get decimals => 'Decimals';

  @override
  String get defaultValue => 'Default value';

  @override
  String get delete => 'Delete';

  @override
  String get deleteFile => 'Delete file';

  @override
  String deleteFileWarning(String name) {
    return 'Delete \"$name\"? This cannot be undone (except from a backup).';
  }

  @override
  String get deleteRecord => 'Delete record';

  @override
  String get deleteRecordWarning =>
      'Delete this record? Linked records are handled according to each relation\'s rule.';

  @override
  String get deviceId => 'Device ID';

  @override
  String get devices => 'Known devices';

  @override
  String get disable => 'Disable';

  @override
  String get disabled => 'Disabled';

  @override
  String get dropColumn => 'Delete column';

  @override
  String dropColumnWarning(String name) {
    return 'All values of \"$name\" will be lost. Type the column name to confirm.';
  }

  @override
  String get dropTable => 'Delete table';

  @override
  String dropTableWarning(String name, int rows) {
    return 'Table \"$name\" and its $rows row(s) will be deleted. Type the table name to confirm.';
  }

  @override
  String get dupFail => 'Stop the import';

  @override
  String get dupInsertAll => 'Insert anyway (no detection)';

  @override
  String get dupSkip => 'Skip duplicates';

  @override
  String get dupUpdate => 'Update existing records';

  @override
  String get duplicates => 'Duplicates';

  @override
  String get duplicatesAndErrors => 'Duplicates and errors';

  @override
  String get edit => 'Edit';

  @override
  String get editColumn => 'Edit column';

  @override
  String get editRecord => 'Edit record';

  @override
  String editionName(String edition) {
    return 'Edition: $edition';
  }

  @override
  String get enable => 'Enable';

  @override
  String get enableEncryption => 'Encrypt';

  @override
  String get enabled => 'Enabled';

  @override
  String get encryptDatabase => 'Encrypt the database';

  @override
  String get encryptHint =>
      'AES-256 (SQLCipher format). Files attached to records are not encrypted in v1.';

  @override
  String encryptedDatabase(String name) {
    return '\"$name\" is encrypted';
  }

  @override
  String get encryptedInfo =>
      'The database file is encrypted (AES-256). Attached media files are not encrypted in this version.';

  @override
  String get encryption => 'Encryption';

  @override
  String get encryptionKey => 'Encryption key';

  @override
  String get encryptionUpdated => 'Encryption updated';

  @override
  String get errAbortAll => 'Import nothing if any row is invalid';

  @override
  String get errAlreadyExists => 'This already exists.';

  @override
  String get errConfirmation => 'This action needs an explicit confirmation.';

  @override
  String get errConstraint =>
      'A rule of the database refused the change (unique value, relation…).';

  @override
  String get errCorrupted => 'The data seems damaged. Restore a backup or contact support.';

  @override
  String get errFormat => 'The file format is not recognized.';

  @override
  String get errGeneric => 'The operation failed.';

  @override
  String get errIo => 'Storage error (disk full, removed media, permissions…).';

  @override
  String get errLicense => 'This feature requires a license. Your data stays available.';

  @override
  String get errLocked => 'The database is in use by another program or window.';

  @override
  String get errNotFound => 'Not found.';

  @override
  String get errPermission => 'You do not have permission for this action.';

  @override
  String get errSkipInvalid => 'Import valid rows, report invalid ones';

  @override
  String get errSync => 'Synchronization refused.';

  @override
  String errUnexpected(String error) {
    return 'Unexpected error: $error';
  }

  @override
  String get errUnsupportedVersion => 'Made by a newer version of ANATECH: update the application.';

  @override
  String get errValidation => 'Invalid value.';

  @override
  String get errVersionConflict => 'This record was changed meanwhile. Reload and try again.';

  @override
  String get errWrongKey => 'Wrong encryption key.';

  @override
  String get error => 'Error';

  @override
  String everyHours(int hours) {
    return 'Every $hours h';
  }

  @override
  String get existingTable => 'Existing table';

  @override
  String get expires => 'Expires';

  @override
  String get explorer => 'Structure';

  @override
  String get export => 'Export';

  @override
  String get exportAllExcel => 'Whole database to Excel';

  @override
  String get exportAllJson => 'Whole database to JSON';

  @override
  String get exportChanges => 'Export changes';

  @override
  String get exportDatabase => 'Export the whole database';

  @override
  String get exportDatabaseHelp =>
      'Excel: one sheet per table plus a _schema sheet. JSON: complete, re-importable export. Neither replaces a backup (.afdbpack).';

  @override
  String get exportTable => 'Export a table';

  @override
  String get exportTableMedia => 'Export its files';

  @override
  String exportedTo(String path) {
    return 'Exported to $path';
  }

  @override
  String get exporting => 'Exporting…';

  @override
  String get featAudit => 'Audit log export';

  @override
  String get featAutoBackup => 'Automatic backups';

  @override
  String get featLanSync => 'Local network sync';

  @override
  String get featMultiDevice => 'Sync with several devices';

  @override
  String get featSdk => 'SDK redistribution in your apps';

  @override
  String get featUnlimited => 'Unlimited open databases';

  @override
  String get featureNeedsLicense => 'Available with a Developer or Business license.';

  @override
  String get features => 'Features:';

  @override
  String fileImported(String name) {
    return 'File added: $name';
  }

  @override
  String fileInUse(int uses) {
    return 'This file is used by $uses record(s). Delete it anyway? The references will be cleared.';
  }

  @override
  String get fileMissing => 'file missing';

  @override
  String get files => 'Files';

  @override
  String get filesOk => 'All files are intact';

  @override
  String get filesProblems => 'Problems found';

  @override
  String get first500 => 'First 500 records only';

  @override
  String get firstColumn => 'First column';

  @override
  String get firstUserWarning =>
      'The first user is an administrator. After this, a login is required to open the database. Do not lose this password.';

  @override
  String get forDevice => 'For device';

  @override
  String get forget => 'Remove from list';

  @override
  String get formatVersion => 'Format';

  @override
  String freed(String size) {
    return '$size freed';
  }

  @override
  String get help => 'Help';

  @override
  String get helpBackup =>
      'Use Backup > Back up now. A backup is one .afdbpack file containing a consistent copy of the database and its files; it is verified right after creation. Keep copies outside the device. Restoring always creates a new database first: your current one is never overwritten silently.';

  @override
  String get helpBackupTitle => 'Backups';

  @override
  String get helpExcel =>
      'Excel, CSV and JSON are exchange formats: import a file (preview, choose the sheet, map the columns, choose how to handle duplicates, simulate first) and export tables or the whole database. The data itself always lives in the ANATECH database.';

  @override
  String get helpExcelTitle => 'Excel and CSV';

  @override
  String get helpLicense =>
      'Community edition is free. Developer and Business licenses unlock extra features. A license is verified offline. When a license expires, only premium features stop; reading, exporting, backing up and restoring your data always remain possible.';

  @override
  String get helpLicenseTitle => 'Licenses';

  @override
  String get helpSecurity =>
      'Encrypt sensitive databases (AES-256). Keep the key safe: without it the data cannot be recovered, by anyone. You may let Studio remember the key in the system\'s secure storage on this device. Add users and roles to control who can do what.';

  @override
  String get helpSecurityTitle => 'Security';

  @override
  String get helpSync =>
      'Sync is optional. Enable change tracking on each device, then exchange .afsync files (USB key, shared folder, messaging) or sync on the local network with a pairing code. Stock-type numbers can merge additively; conflicts on sensitive values wait for your decision.';

  @override
  String get helpSyncTitle => 'Synchronization';

  @override
  String get helpTables =>
      'In Structure, create tables and columns. Types: text, integer, exact decimal (money), yes/no, date, time, date-time, JSON, file, reference to another table. A reference creates a relation; choose what happens on deletion (block, cascade, clear).';

  @override
  String get helpTablesTitle => 'Tables and relations';

  @override
  String get helpWhat =>
      'ANATECH DATABASE stores your data on your device, in a portable .afdb folder (database, files, backups). It works without Internet and without any cloud account.';

  @override
  String get helpWhatTitle => 'What is ANATECH?';

  @override
  String get history => 'History';

  @override
  String get identifierRules => 'Letters, digits and _; must start with a letter';

  @override
  String get ignore => 'Ignore';

  @override
  String get import => 'Import';

  @override
  String get importChanges => 'Import changes';

  @override
  String get importData => 'Import data';

  @override
  String get importExport => 'Import / Export';

  @override
  String get importFile => 'Add a file';

  @override
  String importFrom(String file) {
    return 'Import $file';
  }

  @override
  String get importHelp =>
      'Excel (.xlsx), CSV or JSON. You will see a preview, map the columns, and can simulate the import before running it.';

  @override
  String get importReport => 'Import report';

  @override
  String importSummary(int total, int inserted, int updated, int skipped, int invalid) {
    return '$total row(s) read\n$inserted inserted · $updated updated · $skipped duplicate(s) skipped · $invalid invalid';
  }

  @override
  String get importTransactional =>
      'The import is all-or-nothing: if it fails or is interrupted, the database is left unchanged.';

  @override
  String get importing => 'Importing…';

  @override
  String get importingFile => 'Copying and checking the file…';

  @override
  String get includeMedia => 'Include files (images, documents…)';

  @override
  String get indexName => 'Index name';

  @override
  String get indexes => 'Indexes';

  @override
  String get insideContainerWarning => 'Inside the database folder: also save a copy elsewhere';

  @override
  String get installLicense => 'Install a license file';

  @override
  String get integrity => 'Integrity';

  @override
  String get integrityOk => 'No problem found';

  @override
  String get integrityProblems => 'Problems found';

  @override
  String get interval => 'Interval';

  @override
  String get invalidJson => 'Invalid JSON';

  @override
  String get invalidNumber => 'invalid number';

  @override
  String get invalidValue => 'Invalid value';

  @override
  String get ipAddress => 'IP address';

  @override
  String get keepLast => 'Keep the last';

  @override
  String get keepLocal => 'Keep mine';

  @override
  String get keyChangeWarning =>
      'The database is rewritten and checked before replacing the old file. Make a backup first. A lost key cannot be recovered.';

  @override
  String get keyColumnsHelp => 'Columns that identify a duplicate:';

  @override
  String get keyLossWarning =>
      'If you lose this key, nobody (not even AFRICA DIGITAL FACTORY) can recover the data.';

  @override
  String get keyTooShort => 'The key must contain at least 8 characters';

  @override
  String get keysDiffer => 'The two keys differ';

  @override
  String lanListening(int port) {
    return 'Waiting for a device on port $port';
  }

  @override
  String get lanWarning =>
      'Give the code only to the person in front of you. Exchanges are encrypted with this code. Stop when finished.';

  @override
  String get language => 'Language';

  @override
  String lastBackup(String date) {
    return 'Last backup: $date';
  }

  @override
  String lastOpened(String date) {
    return 'Opened $date';
  }

  @override
  String lastSync(String date) {
    return 'Last sync: $date';
  }

  @override
  String get license => 'License';

  @override
  String get licenseId => 'License number';

  @override
  String licenseInstalled(String edition) {
    return 'License installed: $edition';
  }

  @override
  String get licensee => 'Licensee';

  @override
  String get light => 'Light';

  @override
  String lineN(int line) {
    return 'Line $line';
  }

  @override
  String get localValue => 'This device';

  @override
  String get location => 'Location';

  @override
  String loggedInAs(String user, String role) {
    return 'Logged in as $user ($role)';
  }

  @override
  String get login => 'Log in';

  @override
  String loginTo(String name) {
    return 'Log in to $name';
  }

  @override
  String get logout => 'Log out';

  @override
  String get manageLicense => 'Manage the license';

  @override
  String get manyToMany => 'Many-to-many link';

  @override
  String get mapping => 'Column mapping';

  @override
  String get maxDevices => 'Devices allowed';

  @override
  String mediaExported(int n, String path) {
    return '$n file(s) exported to $path';
  }

  @override
  String get mergeAdditive => 'Add up changes (stock, counters)';

  @override
  String get mergeDefault => 'Table policy';

  @override
  String get mergeHelp => 'What to do when two devices change this value';

  @override
  String get mergeLww => 'Most recent change wins';

  @override
  String get mergeManual => 'Ask me (conflict)';

  @override
  String get mergeStrategy => 'Sync merge';

  @override
  String missingAt(String path) {
    return 'Not found at $path';
  }

  @override
  String missingFiles(int n) {
    return '$n missing file(s)';
  }

  @override
  String moreErrors(int more) {
    return '… and $more more';
  }

  @override
  String get nameRequired => 'A name is required';

  @override
  String get needTwoTables => 'Create at least two tables first';

  @override
  String get never => 'Never';

  @override
  String get newDatabase => 'New database';

  @override
  String get newKey => 'New key';

  @override
  String get newPassword => 'New password';

  @override
  String get newTable => 'New table';

  @override
  String get noBackupYet => 'No backup yet';

  @override
  String get noFile => 'No file';

  @override
  String get noFiles => 'No file yet';

  @override
  String get noIndexes => 'No custom index';

  @override
  String get noNotifications => 'No notification';

  @override
  String get noPeers => 'No device synchronized yet';

  @override
  String get noRecent => 'No recent database. Create one to start.';

  @override
  String get noTables => 'No table yet';

  @override
  String get noUsers => 'No user: anyone who can open this database has full access.';

  @override
  String get noVerificationKey =>
      'This build contains no license verification key, so licenses cannot be installed. Community edition applies.';

  @override
  String get none => 'None';

  @override
  String get notAContainer => 'Choose a folder whose name ends with .afdb';

  @override
  String get notEncryptedInfo =>
      'The database is not encrypted: anyone who copies the folder can read it.';

  @override
  String get notLoggedIn => 'Not logged in';

  @override
  String get notVerified => 'not verified';

  @override
  String get note => 'Note';

  @override
  String get notifications => 'Notifications';

  @override
  String get ok => 'OK';

  @override
  String get onDelete => 'When the referenced record is deleted';

  @override
  String get onDeleteCascade => 'Delete these records too';

  @override
  String get onDeleteRestrict => 'Block the deletion';

  @override
  String get onDeleteSetNull => 'Clear the reference';

  @override
  String get onInvalidRows => 'Invalid rows';

  @override
  String get open => 'Open';

  @override
  String get openAndroidHint =>
      'On Android, databases are listed below. To bring one from elsewhere, restore its backup (.afdbpack).';

  @override
  String openConflicts(int n) {
    return '$n conflict(s) waiting for a decision';
  }

  @override
  String get openDatabase => 'Open…';

  @override
  String get opening => 'Opening…';

  @override
  String orphanBlobs(int n) {
    return '$n orphan file(s)';
  }

  @override
  String get otherDatabases => 'Other databases in the folder';

  @override
  String get otherValue => 'Other value';

  @override
  String pageOf(int page, int pages) {
    return 'Page $page / $pages';
  }

  @override
  String get pairingCode => 'Pairing code';

  @override
  String get password => 'Password';

  @override
  String get passwordTooShort => 'At least 8 characters';

  @override
  String get passwordsDiffer => 'The passwords differ';

  @override
  String peersCount(int n) {
    return '$n known device(s)';
  }

  @override
  String get policyFieldMerge => 'Merge field by field (recommended)';

  @override
  String get policyLww => 'Most recent change wins';

  @override
  String get policyManual => 'Always ask (money, contracts)';

  @override
  String get port => 'Port';

  @override
  String preview(int n) {
    return 'Preview ($n rows read)';
  }

  @override
  String get reading => 'Reading the file…';

  @override
  String get receiveOnLan => 'Wait for a device';

  @override
  String get recentDatabases => 'Recent databases';

  @override
  String get records => 'Data';

  @override
  String recordsTotal(int n) {
    return '$n record(s)';
  }

  @override
  String get reencrypting => 'Rewriting the database…';

  @override
  String get referencesTable => 'References table';

  @override
  String get rememberKey => 'Remember the key on this device';

  @override
  String get rememberKeyHint => 'Stored in the system secure storage, never in a file';

  @override
  String get remoteValue => 'Other device';

  @override
  String get removeEncryption => 'Remove encryption';

  @override
  String get removeLicense => 'Remove the license';

  @override
  String get removeLicenseHelp => 'Premium features stop. Your data is not touched.';

  @override
  String get rename => 'Rename';

  @override
  String get renameTable => 'Rename table';

  @override
  String get required => 'Required';

  @override
  String get resetDefault => 'Back to default';

  @override
  String get resolve => 'Resolve';

  @override
  String get resolveConflict => 'Resolve the conflict';

  @override
  String get restoreAs => 'Restore as a new database';

  @override
  String get restoreAsNew => 'Restore as new database';

  @override
  String get restoreBackup => 'Restore a backup';

  @override
  String restoredTo(String path) {
    return 'Restored to $path';
  }

  @override
  String get restoring => 'Verifying and restoring…';

  @override
  String get role => 'Role';

  @override
  String get rows => 'Rows';

  @override
  String rowsCount(int n) {
    return '$n row(s)';
  }

  @override
  String get save => 'Save';

  @override
  String get saveCopy => 'Save a copy…';

  @override
  String get saved => 'Saved';

  @override
  String get search => 'Search';

  @override
  String get security => 'Security';

  @override
  String get selectTable => 'Select a table';

  @override
  String get settings => 'Settings';

  @override
  String get sheet => 'Sheet';

  @override
  String get simulate => 'Simulate';

  @override
  String get simulating => 'Simulating (nothing is saved)…';

  @override
  String get size => 'Size';

  @override
  String get status => 'Status';

  @override
  String get stop => 'Stop';

  @override
  String get storage => 'Storage';

  @override
  String storedBytes(String size) {
    return '$size stored';
  }

  @override
  String get sync => 'Synchronization';

  @override
  String get syncByFile => 'By file (USB key, shared folder, messaging)';

  @override
  String get syncDisabled => 'Change tracking is off';

  @override
  String get syncEnabled => 'Change tracking is on';

  @override
  String get syncHelp =>
      'Optional. Works without Internet. Each change has a unique identifier: importing the same file twice changes nothing.';

  @override
  String get syncLan => 'Local network (Wi-Fi)';

  @override
  String get syncReport => 'Synchronization report';

  @override
  String syncSummary(int received, int applied, int known, int conflicts, int files, int sent) {
    return '$received received · $applied applied · $known already known\n$conflicts conflict(s) · $files file(s) received · $sent sent';
  }

  @override
  String get syncWithDevice => 'Sync with a device';

  @override
  String get syncing => 'Synchronizing…';

  @override
  String get system => 'System';

  @override
  String get tableName => 'Table name';

  @override
  String get tables => 'Tables';

  @override
  String get tagline => 'Your data, on your devices, under your control.';

  @override
  String get takeRemote => 'Take theirs';

  @override
  String get targetTable => 'Target table';

  @override
  String get theme => 'Theme';

  @override
  String get thisDevice => 'This device';

  @override
  String get trackChanges => 'Track changes for synchronization';

  @override
  String get trackChangesHelp => 'Must be on before the changes you want to share';

  @override
  String get type => 'Type';

  @override
  String get typeBlob => 'Binary';

  @override
  String get typeBoolean => 'Yes / No';

  @override
  String get typeDate => 'Date';

  @override
  String get typeDatetime => 'Date and time';

  @override
  String get typeDecimal => 'Exact decimal';

  @override
  String get typeFile => 'File';

  @override
  String get typeInteger => 'Integer';

  @override
  String get typeJson => 'JSON';

  @override
  String get typeReference => 'Reference / identifier';

  @override
  String get typeText => 'Text';

  @override
  String get typeTime => 'Time';

  @override
  String get unique => 'Unique';

  @override
  String usedBy(int uses) {
    return 'used by $uses';
  }

  @override
  String usedSpace(String size) {
    return 'Space used: $size';
  }

  @override
  String get username => 'User name';

  @override
  String get usersAndRoles => 'Users and roles';

  @override
  String get verified => 'verified';

  @override
  String get verify => 'Verify';

  @override
  String get verifyFiles => 'Verify files';

  @override
  String get verifying => 'Verifying…';

  @override
  String get viewData => 'View data';

  @override
  String get withoutMedia => 'without files';

  @override
  String get thirdPartyLicenses => 'Third-party licenses';
}
