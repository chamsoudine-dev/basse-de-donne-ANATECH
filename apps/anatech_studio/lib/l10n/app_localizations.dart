import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[delegate, ...GlobalMaterialLocalizations.delegates];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('fr')];

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @accessControlHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional users and roles for this database. As soon as one user exists, a login is required to open it. Passwords are stored as PBKDF2 hashes only. This protects against casual access, not against someone who copies the file: use encryption for that.'**
  String get accessControlHelp;

  /// No description provided for @actions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get actions;

  /// No description provided for @addColumn.
  ///
  /// In en, this message translates to:
  /// **'Add column'**
  String get addColumn;

  /// No description provided for @addIndex.
  ///
  /// In en, this message translates to:
  /// **'Add index'**
  String get addIndex;

  /// No description provided for @addRecord.
  ///
  /// In en, this message translates to:
  /// **'New record'**
  String get addRecord;

  /// No description provided for @addUser.
  ///
  /// In en, this message translates to:
  /// **'Add user'**
  String get addUser;

  /// No description provided for @allCategories.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get allCategories;

  /// No description provided for @allChanges.
  ///
  /// In en, this message translates to:
  /// **'All changes'**
  String get allChanges;

  /// No description provided for @allTables.
  ///
  /// In en, this message translates to:
  /// **'All tables'**
  String get allTables;

  /// No description provided for @allowedValues.
  ///
  /// In en, this message translates to:
  /// **'Allowed values'**
  String get allowedValues;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @auditChainBroken.
  ///
  /// In en, this message translates to:
  /// **'Audit chain broken at entry #{seq}: the log was altered outside ANATECH'**
  String auditChainBroken(int seq);

  /// No description provided for @auditChainOk.
  ///
  /// In en, this message translates to:
  /// **'Audit chain intact'**
  String get auditChainOk;

  /// No description provided for @auditLog.
  ///
  /// In en, this message translates to:
  /// **'Audit log'**
  String get auditLog;

  /// No description provided for @autoBackup.
  ///
  /// In en, this message translates to:
  /// **'Automatic backups'**
  String get autoBackup;

  /// No description provided for @autoBackupDone.
  ///
  /// In en, this message translates to:
  /// **'Automatic backup created: {path}'**
  String autoBackupDone(String path);

  /// No description provided for @autoBackupEvery.
  ///
  /// In en, this message translates to:
  /// **'Automatic backup every {hours} h'**
  String autoBackupEvery(int hours);

  /// No description provided for @autoBackupFailed.
  ///
  /// In en, this message translates to:
  /// **'Automatic backup failed: {error}'**
  String autoBackupFailed(String error);

  /// No description provided for @autoBackupOff.
  ///
  /// In en, this message translates to:
  /// **'Automatic backups are off'**
  String get autoBackupOff;

  /// No description provided for @backingUp.
  ///
  /// In en, this message translates to:
  /// **'Creating and verifying the backup…'**
  String get backingUp;

  /// No description provided for @backup.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backup;

  /// No description provided for @backupAdvice.
  ///
  /// In en, this message translates to:
  /// **'No backup yet: create one and keep a copy outside this device.'**
  String get backupAdvice;

  /// No description provided for @backupCreated.
  ///
  /// In en, this message translates to:
  /// **'Backup created: {path}'**
  String backupCreated(String path);

  /// No description provided for @backupCreatedTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup created and verified'**
  String get backupCreatedTitle;

  /// No description provided for @backupHelp.
  ///
  /// In en, this message translates to:
  /// **'A consistent snapshot of the database (and its files) is packed into a single .afdbpack file, then re-read and verified.'**
  String get backupHelp;

  /// No description provided for @backupInfo.
  ///
  /// In en, this message translates to:
  /// **'Created {date}\n{tables} tables, {rows} rows, {entries} files in the pack'**
  String backupInfo(String date, int tables, int rows, int entries);

  /// No description provided for @backupInvalid.
  ///
  /// In en, this message translates to:
  /// **'Backup damaged or unreadable'**
  String get backupInvalid;

  /// No description provided for @backupNow.
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get backupNow;

  /// No description provided for @backupPassword.
  ///
  /// In en, this message translates to:
  /// **'Backup password'**
  String get backupPassword;

  /// No description provided for @backupPasswordHelp.
  ///
  /// In en, this message translates to:
  /// **'If set, the backup is encrypted. Without this password it cannot be restored.'**
  String get backupPasswordHelp;

  /// No description provided for @backupPasswordOptional.
  ///
  /// In en, this message translates to:
  /// **'Password (optional)'**
  String get backupPasswordOptional;

  /// No description provided for @backupValid.
  ///
  /// In en, this message translates to:
  /// **'Backup verified'**
  String get backupValid;

  /// No description provided for @blobNotEditable.
  ///
  /// In en, this message translates to:
  /// **'Binary value: not editable here'**
  String get blobNotEditable;

  /// No description provided for @bundlePassword.
  ///
  /// In en, this message translates to:
  /// **'Bundle password'**
  String get bundlePassword;

  /// No description provided for @bundlePasswordHelp.
  ///
  /// In en, this message translates to:
  /// **'Recommended when the file travels by USB key, e-mail or messaging'**
  String get bundlePasswordHelp;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @catAttachments.
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get catAttachments;

  /// No description provided for @catAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get catAudio;

  /// No description provided for @catDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get catDocuments;

  /// No description provided for @catImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get catImages;

  /// No description provided for @catVideo.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get catVideo;

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @changeKey.
  ///
  /// In en, this message translates to:
  /// **'Change key'**
  String get changeKey;

  /// No description provided for @checkIntegrity.
  ///
  /// In en, this message translates to:
  /// **'Check integrity'**
  String get checkIntegrity;

  /// No description provided for @checking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get checking;

  /// No description provided for @chooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get chooseFile;

  /// No description provided for @chooseFileToImport.
  ///
  /// In en, this message translates to:
  /// **'Choose a file (Excel, CSV, JSON)'**
  String get chooseFileToImport;

  /// No description provided for @cleanOrphans.
  ///
  /// In en, this message translates to:
  /// **'Remove orphan files'**
  String get cleanOrphans;

  /// No description provided for @cleaning.
  ///
  /// In en, this message translates to:
  /// **'Cleaning…'**
  String get cleaning;

  /// No description provided for @closeDatabase.
  ///
  /// In en, this message translates to:
  /// **'Close database'**
  String get closeDatabase;

  /// No description provided for @columnName.
  ///
  /// In en, this message translates to:
  /// **'Column name'**
  String get columnName;

  /// No description provided for @columns.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get columns;

  /// No description provided for @columnsCount.
  ///
  /// In en, this message translates to:
  /// **'{n} column(s)'**
  String columnsCount(int n);

  /// No description provided for @commaSeparated.
  ///
  /// In en, this message translates to:
  /// **'Separate values with commas'**
  String get commaSeparated;

  /// No description provided for @compactLog.
  ///
  /// In en, this message translates to:
  /// **'Compact the change log'**
  String get compactLog;

  /// No description provided for @compactLogHelp.
  ///
  /// In en, this message translates to:
  /// **'Removes the content of changes already received by every known device. Identifiers are kept so nothing can be applied twice.'**
  String get compactLogHelp;

  /// No description provided for @compacted.
  ///
  /// In en, this message translates to:
  /// **'{n} change(s) compacted'**
  String compacted(int n);

  /// No description provided for @computing.
  ///
  /// In en, this message translates to:
  /// **'Computing…'**
  String get computing;

  /// No description provided for @configure.
  ///
  /// In en, this message translates to:
  /// **'Configure'**
  String get configure;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @confirmKey.
  ///
  /// In en, this message translates to:
  /// **'Confirm the key'**
  String get confirmKey;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPassword;

  /// No description provided for @conflictPolicy.
  ///
  /// In en, this message translates to:
  /// **'Sync conflict policy'**
  String get conflictPolicy;

  /// No description provided for @conflicts.
  ///
  /// In en, this message translates to:
  /// **'Conflicts ({n})'**
  String conflicts(int n);

  /// No description provided for @conflictsHelp.
  ///
  /// In en, this message translates to:
  /// **'When two devices changed the same value differently, nothing is overwritten silently: choose the right value here.'**
  String get conflictsHelp;

  /// No description provided for @container.
  ///
  /// In en, this message translates to:
  /// **'Container'**
  String get container;

  /// No description provided for @copyBackupAdvice.
  ///
  /// In en, this message translates to:
  /// **'The backup is stored inside the database folder. Save a copy elsewhere (USB key, computer, cloud folder) so it survives the loss of this device.'**
  String get copyBackupAdvice;

  /// No description provided for @corruptedFiles.
  ///
  /// In en, this message translates to:
  /// **'{n} damaged file(s)'**
  String corruptedFiles(int n);

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @createBackup.
  ///
  /// In en, this message translates to:
  /// **'Create backup'**
  String get createBackup;

  /// No description provided for @createdAt.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get createdAt;

  /// No description provided for @creating.
  ///
  /// In en, this message translates to:
  /// **'Creating…'**
  String get creating;

  /// No description provided for @currentKey.
  ///
  /// In en, this message translates to:
  /// **'Current key'**
  String get currentKey;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @dataFolder.
  ///
  /// In en, this message translates to:
  /// **'Application data'**
  String get dataFolder;

  /// No description provided for @dataNeverLocked.
  ///
  /// In en, this message translates to:
  /// **'Whatever the license state (none, expired, removed), your data stays readable, exportable and recoverable.'**
  String get dataNeverLocked;

  /// No description provided for @databaseClosed.
  ///
  /// In en, this message translates to:
  /// **'The database is closed.'**
  String get databaseClosed;

  /// No description provided for @databaseName.
  ///
  /// In en, this message translates to:
  /// **'Database name'**
  String get databaseName;

  /// No description provided for @databasesFolder.
  ///
  /// In en, this message translates to:
  /// **'Databases folder'**
  String get databasesFolder;

  /// No description provided for @databasesFolderHelpAndroid.
  ///
  /// In en, this message translates to:
  /// **'On Android, databases live in the app\'s private storage. They are removed if the app is uninstalled: keep backups (Save a copy) outside the app.'**
  String get databasesFolderHelpAndroid;

  /// No description provided for @databasesFolderHelpDesktop.
  ///
  /// In en, this message translates to:
  /// **'New databases are created here. Uninstalling Studio never deletes this folder.'**
  String get databasesFolderHelpDesktop;

  /// No description provided for @decimalHelp.
  ///
  /// In en, this message translates to:
  /// **'Exact decimal, {scale} digit(s) after the point'**
  String decimalHelp(int scale);

  /// No description provided for @decimals.
  ///
  /// In en, this message translates to:
  /// **'Decimals'**
  String get decimals;

  /// No description provided for @defaultValue.
  ///
  /// In en, this message translates to:
  /// **'Default value'**
  String get defaultValue;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteFile.
  ///
  /// In en, this message translates to:
  /// **'Delete file'**
  String get deleteFile;

  /// No description provided for @deleteFileWarning.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? This cannot be undone (except from a backup).'**
  String deleteFileWarning(String name);

  /// No description provided for @deleteRecord.
  ///
  /// In en, this message translates to:
  /// **'Delete record'**
  String get deleteRecord;

  /// No description provided for @deleteRecordWarning.
  ///
  /// In en, this message translates to:
  /// **'Delete this record? Linked records are handled according to each relation\'s rule.'**
  String get deleteRecordWarning;

  /// No description provided for @deviceId.
  ///
  /// In en, this message translates to:
  /// **'Device ID'**
  String get deviceId;

  /// No description provided for @devices.
  ///
  /// In en, this message translates to:
  /// **'Known devices'**
  String get devices;

  /// No description provided for @disable.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get disable;

  /// No description provided for @disabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get disabled;

  /// No description provided for @dropColumn.
  ///
  /// In en, this message translates to:
  /// **'Delete column'**
  String get dropColumn;

  /// No description provided for @dropColumnWarning.
  ///
  /// In en, this message translates to:
  /// **'All values of \"{name}\" will be lost. Type the column name to confirm.'**
  String dropColumnWarning(String name);

  /// No description provided for @dropTable.
  ///
  /// In en, this message translates to:
  /// **'Delete table'**
  String get dropTable;

  /// No description provided for @dropTableWarning.
  ///
  /// In en, this message translates to:
  /// **'Table \"{name}\" and its {rows} row(s) will be deleted. Type the table name to confirm.'**
  String dropTableWarning(String name, int rows);

  /// No description provided for @dupFail.
  ///
  /// In en, this message translates to:
  /// **'Stop the import'**
  String get dupFail;

  /// No description provided for @dupInsertAll.
  ///
  /// In en, this message translates to:
  /// **'Insert anyway (no detection)'**
  String get dupInsertAll;

  /// No description provided for @dupSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip duplicates'**
  String get dupSkip;

  /// No description provided for @dupUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update existing records'**
  String get dupUpdate;

  /// No description provided for @duplicates.
  ///
  /// In en, this message translates to:
  /// **'Duplicates'**
  String get duplicates;

  /// No description provided for @duplicatesAndErrors.
  ///
  /// In en, this message translates to:
  /// **'Duplicates and errors'**
  String get duplicatesAndErrors;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @editColumn.
  ///
  /// In en, this message translates to:
  /// **'Edit column'**
  String get editColumn;

  /// No description provided for @editRecord.
  ///
  /// In en, this message translates to:
  /// **'Edit record'**
  String get editRecord;

  /// No description provided for @editionName.
  ///
  /// In en, this message translates to:
  /// **'Edition: {edition}'**
  String editionName(String edition);

  /// No description provided for @enable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get enable;

  /// No description provided for @enableEncryption.
  ///
  /// In en, this message translates to:
  /// **'Encrypt'**
  String get enableEncryption;

  /// No description provided for @enabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabled;

  /// No description provided for @encryptDatabase.
  ///
  /// In en, this message translates to:
  /// **'Encrypt the database'**
  String get encryptDatabase;

  /// No description provided for @encryptHint.
  ///
  /// In en, this message translates to:
  /// **'AES-256 (SQLCipher format). Files attached to records are not encrypted in v1.'**
  String get encryptHint;

  /// No description provided for @encryptedDatabase.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" is encrypted'**
  String encryptedDatabase(String name);

  /// No description provided for @encryptedInfo.
  ///
  /// In en, this message translates to:
  /// **'The database file is encrypted (AES-256). Attached media files are not encrypted in this version.'**
  String get encryptedInfo;

  /// No description provided for @encryption.
  ///
  /// In en, this message translates to:
  /// **'Encryption'**
  String get encryption;

  /// No description provided for @encryptionKey.
  ///
  /// In en, this message translates to:
  /// **'Encryption key'**
  String get encryptionKey;

  /// No description provided for @encryptionUpdated.
  ///
  /// In en, this message translates to:
  /// **'Encryption updated'**
  String get encryptionUpdated;

  /// No description provided for @errAbortAll.
  ///
  /// In en, this message translates to:
  /// **'Import nothing if any row is invalid'**
  String get errAbortAll;

  /// No description provided for @errAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'This already exists.'**
  String get errAlreadyExists;

  /// No description provided for @errConfirmation.
  ///
  /// In en, this message translates to:
  /// **'This action needs an explicit confirmation.'**
  String get errConfirmation;

  /// No description provided for @errConstraint.
  ///
  /// In en, this message translates to:
  /// **'A rule of the database refused the change (unique value, relation…).'**
  String get errConstraint;

  /// No description provided for @errCorrupted.
  ///
  /// In en, this message translates to:
  /// **'The data seems damaged. Restore a backup or contact support.'**
  String get errCorrupted;

  /// No description provided for @errFormat.
  ///
  /// In en, this message translates to:
  /// **'The file format is not recognized.'**
  String get errFormat;

  /// No description provided for @errGeneric.
  ///
  /// In en, this message translates to:
  /// **'The operation failed.'**
  String get errGeneric;

  /// No description provided for @errIo.
  ///
  /// In en, this message translates to:
  /// **'Storage error (disk full, removed media, permissions…).'**
  String get errIo;

  /// No description provided for @errLicense.
  ///
  /// In en, this message translates to:
  /// **'This feature requires a license. Your data stays available.'**
  String get errLicense;

  /// No description provided for @errLocked.
  ///
  /// In en, this message translates to:
  /// **'The database is in use by another program or window.'**
  String get errLocked;

  /// No description provided for @errNotFound.
  ///
  /// In en, this message translates to:
  /// **'Not found.'**
  String get errNotFound;

  /// No description provided for @errPermission.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission for this action.'**
  String get errPermission;

  /// No description provided for @errSkipInvalid.
  ///
  /// In en, this message translates to:
  /// **'Import valid rows, report invalid ones'**
  String get errSkipInvalid;

  /// No description provided for @errSync.
  ///
  /// In en, this message translates to:
  /// **'Synchronization refused.'**
  String get errSync;

  /// No description provided for @errUnexpected.
  ///
  /// In en, this message translates to:
  /// **'Unexpected error: {error}'**
  String errUnexpected(String error);

  /// No description provided for @errUnsupportedVersion.
  ///
  /// In en, this message translates to:
  /// **'Made by a newer version of ANATECH: update the application.'**
  String get errUnsupportedVersion;

  /// No description provided for @errValidation.
  ///
  /// In en, this message translates to:
  /// **'Invalid value.'**
  String get errValidation;

  /// No description provided for @errVersionConflict.
  ///
  /// In en, this message translates to:
  /// **'This record was changed meanwhile. Reload and try again.'**
  String get errVersionConflict;

  /// No description provided for @errWrongKey.
  ///
  /// In en, this message translates to:
  /// **'Wrong encryption key.'**
  String get errWrongKey;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @everyHours.
  ///
  /// In en, this message translates to:
  /// **'Every {hours} h'**
  String everyHours(int hours);

  /// No description provided for @existingTable.
  ///
  /// In en, this message translates to:
  /// **'Existing table'**
  String get existingTable;

  /// No description provided for @expires.
  ///
  /// In en, this message translates to:
  /// **'Expires'**
  String get expires;

  /// No description provided for @explorer.
  ///
  /// In en, this message translates to:
  /// **'Structure'**
  String get explorer;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @exportAllExcel.
  ///
  /// In en, this message translates to:
  /// **'Whole database to Excel'**
  String get exportAllExcel;

  /// No description provided for @exportAllJson.
  ///
  /// In en, this message translates to:
  /// **'Whole database to JSON'**
  String get exportAllJson;

  /// No description provided for @exportChanges.
  ///
  /// In en, this message translates to:
  /// **'Export changes'**
  String get exportChanges;

  /// No description provided for @exportDatabase.
  ///
  /// In en, this message translates to:
  /// **'Export the whole database'**
  String get exportDatabase;

  /// No description provided for @exportDatabaseHelp.
  ///
  /// In en, this message translates to:
  /// **'Excel: one sheet per table plus a _schema sheet. JSON: complete, re-importable export. Neither replaces a backup (.afdbpack).'**
  String get exportDatabaseHelp;

  /// No description provided for @exportTable.
  ///
  /// In en, this message translates to:
  /// **'Export a table'**
  String get exportTable;

  /// No description provided for @exportTableMedia.
  ///
  /// In en, this message translates to:
  /// **'Export its files'**
  String get exportTableMedia;

  /// No description provided for @exportedTo.
  ///
  /// In en, this message translates to:
  /// **'Exported to {path}'**
  String exportedTo(String path);

  /// No description provided for @exporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting…'**
  String get exporting;

  /// No description provided for @featAudit.
  ///
  /// In en, this message translates to:
  /// **'Audit log export'**
  String get featAudit;

  /// No description provided for @featAutoBackup.
  ///
  /// In en, this message translates to:
  /// **'Automatic backups'**
  String get featAutoBackup;

  /// No description provided for @featLanSync.
  ///
  /// In en, this message translates to:
  /// **'Local network sync'**
  String get featLanSync;

  /// No description provided for @featMultiDevice.
  ///
  /// In en, this message translates to:
  /// **'Sync with several devices'**
  String get featMultiDevice;

  /// No description provided for @featSdk.
  ///
  /// In en, this message translates to:
  /// **'SDK redistribution in your apps'**
  String get featSdk;

  /// No description provided for @featUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited open databases'**
  String get featUnlimited;

  /// No description provided for @featureNeedsLicense.
  ///
  /// In en, this message translates to:
  /// **'Available with a Developer or Business license.'**
  String get featureNeedsLicense;

  /// No description provided for @features.
  ///
  /// In en, this message translates to:
  /// **'Features:'**
  String get features;

  /// No description provided for @fileImported.
  ///
  /// In en, this message translates to:
  /// **'File added: {name}'**
  String fileImported(String name);

  /// No description provided for @fileInUse.
  ///
  /// In en, this message translates to:
  /// **'This file is used by {uses} record(s). Delete it anyway? The references will be cleared.'**
  String fileInUse(int uses);

  /// No description provided for @fileMissing.
  ///
  /// In en, this message translates to:
  /// **'file missing'**
  String get fileMissing;

  /// No description provided for @files.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get files;

  /// No description provided for @filesOk.
  ///
  /// In en, this message translates to:
  /// **'All files are intact'**
  String get filesOk;

  /// No description provided for @filesProblems.
  ///
  /// In en, this message translates to:
  /// **'Problems found'**
  String get filesProblems;

  /// No description provided for @first500.
  ///
  /// In en, this message translates to:
  /// **'First 500 records only'**
  String get first500;

  /// No description provided for @firstColumn.
  ///
  /// In en, this message translates to:
  /// **'First column'**
  String get firstColumn;

  /// No description provided for @firstUserWarning.
  ///
  /// In en, this message translates to:
  /// **'The first user is an administrator. After this, a login is required to open the database. Do not lose this password.'**
  String get firstUserWarning;

  /// No description provided for @forDevice.
  ///
  /// In en, this message translates to:
  /// **'For device'**
  String get forDevice;

  /// No description provided for @forget.
  ///
  /// In en, this message translates to:
  /// **'Remove from list'**
  String get forget;

  /// No description provided for @formatVersion.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get formatVersion;

  /// No description provided for @freed.
  ///
  /// In en, this message translates to:
  /// **'{size} freed'**
  String freed(String size);

  /// No description provided for @help.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get help;

  /// No description provided for @helpBackup.
  ///
  /// In en, this message translates to:
  /// **'Use Backup > Back up now. A backup is one .afdbpack file containing a consistent copy of the database and its files; it is verified right after creation. Keep copies outside the device. Restoring always creates a new database first: your current one is never overwritten silently.'**
  String get helpBackup;

  /// No description provided for @helpBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Backups'**
  String get helpBackupTitle;

  /// No description provided for @helpExcel.
  ///
  /// In en, this message translates to:
  /// **'Excel, CSV and JSON are exchange formats: import a file (preview, choose the sheet, map the columns, choose how to handle duplicates, simulate first) and export tables or the whole database. The data itself always lives in the ANATECH database.'**
  String get helpExcel;

  /// No description provided for @helpExcelTitle.
  ///
  /// In en, this message translates to:
  /// **'Excel and CSV'**
  String get helpExcelTitle;

  /// No description provided for @helpLicense.
  ///
  /// In en, this message translates to:
  /// **'Community edition is free. Developer and Business licenses unlock extra features. A license is verified offline. When a license expires, only premium features stop; reading, exporting, backing up and restoring your data always remain possible.'**
  String get helpLicense;

  /// No description provided for @helpLicenseTitle.
  ///
  /// In en, this message translates to:
  /// **'Licenses'**
  String get helpLicenseTitle;

  /// No description provided for @helpSecurity.
  ///
  /// In en, this message translates to:
  /// **'Encrypt sensitive databases (AES-256). Keep the key safe: without it the data cannot be recovered, by anyone. You may let Studio remember the key in the system\'s secure storage on this device. Add users and roles to control who can do what.'**
  String get helpSecurity;

  /// No description provided for @helpSecurityTitle.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get helpSecurityTitle;

  /// No description provided for @helpSync.
  ///
  /// In en, this message translates to:
  /// **'Sync is optional. Enable change tracking on each device, then exchange .afsync files (USB key, shared folder, messaging) or sync on the local network with a pairing code. Stock-type numbers can merge additively; conflicts on sensitive values wait for your decision.'**
  String get helpSync;

  /// No description provided for @helpSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Synchronization'**
  String get helpSyncTitle;

  /// No description provided for @helpTables.
  ///
  /// In en, this message translates to:
  /// **'In Structure, create tables and columns. Types: text, integer, exact decimal (money), yes/no, date, time, date-time, JSON, file, reference to another table. A reference creates a relation; choose what happens on deletion (block, cascade, clear).'**
  String get helpTables;

  /// No description provided for @helpTablesTitle.
  ///
  /// In en, this message translates to:
  /// **'Tables and relations'**
  String get helpTablesTitle;

  /// No description provided for @helpWhat.
  ///
  /// In en, this message translates to:
  /// **'ANATECH DATABASE stores your data on your device, in a portable .afdb folder (database, files, backups). It works without Internet and without any cloud account.'**
  String get helpWhat;

  /// No description provided for @helpWhatTitle.
  ///
  /// In en, this message translates to:
  /// **'What is ANATECH?'**
  String get helpWhatTitle;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @identifierRules.
  ///
  /// In en, this message translates to:
  /// **'Letters, digits and _; must start with a letter'**
  String get identifierRules;

  /// No description provided for @ignore.
  ///
  /// In en, this message translates to:
  /// **'Ignore'**
  String get ignore;

  /// No description provided for @import.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get import;

  /// No description provided for @importChanges.
  ///
  /// In en, this message translates to:
  /// **'Import changes'**
  String get importChanges;

  /// No description provided for @importData.
  ///
  /// In en, this message translates to:
  /// **'Import data'**
  String get importData;

  /// No description provided for @importExport.
  ///
  /// In en, this message translates to:
  /// **'Import / Export'**
  String get importExport;

  /// No description provided for @importFile.
  ///
  /// In en, this message translates to:
  /// **'Add a file'**
  String get importFile;

  /// No description provided for @importFrom.
  ///
  /// In en, this message translates to:
  /// **'Import {file}'**
  String importFrom(String file);

  /// No description provided for @importHelp.
  ///
  /// In en, this message translates to:
  /// **'Excel (.xlsx), CSV or JSON. You will see a preview, map the columns, and can simulate the import before running it.'**
  String get importHelp;

  /// No description provided for @importReport.
  ///
  /// In en, this message translates to:
  /// **'Import report'**
  String get importReport;

  /// No description provided for @importSummary.
  ///
  /// In en, this message translates to:
  /// **'{total} row(s) read\n{inserted} inserted · {updated} updated · {skipped} duplicate(s) skipped · {invalid} invalid'**
  String importSummary(int total, int inserted, int updated, int skipped, int invalid);

  /// No description provided for @importTransactional.
  ///
  /// In en, this message translates to:
  /// **'The import is all-or-nothing: if it fails or is interrupted, the database is left unchanged.'**
  String get importTransactional;

  /// No description provided for @importing.
  ///
  /// In en, this message translates to:
  /// **'Importing…'**
  String get importing;

  /// No description provided for @importingFile.
  ///
  /// In en, this message translates to:
  /// **'Copying and checking the file…'**
  String get importingFile;

  /// No description provided for @includeMedia.
  ///
  /// In en, this message translates to:
  /// **'Include files (images, documents…)'**
  String get includeMedia;

  /// No description provided for @indexName.
  ///
  /// In en, this message translates to:
  /// **'Index name'**
  String get indexName;

  /// No description provided for @indexes.
  ///
  /// In en, this message translates to:
  /// **'Indexes'**
  String get indexes;

  /// No description provided for @insideContainerWarning.
  ///
  /// In en, this message translates to:
  /// **'Inside the database folder: also save a copy elsewhere'**
  String get insideContainerWarning;

  /// No description provided for @installLicense.
  ///
  /// In en, this message translates to:
  /// **'Install a license file'**
  String get installLicense;

  /// No description provided for @integrity.
  ///
  /// In en, this message translates to:
  /// **'Integrity'**
  String get integrity;

  /// No description provided for @integrityOk.
  ///
  /// In en, this message translates to:
  /// **'No problem found'**
  String get integrityOk;

  /// No description provided for @integrityProblems.
  ///
  /// In en, this message translates to:
  /// **'Problems found'**
  String get integrityProblems;

  /// No description provided for @interval.
  ///
  /// In en, this message translates to:
  /// **'Interval'**
  String get interval;

  /// No description provided for @invalidJson.
  ///
  /// In en, this message translates to:
  /// **'Invalid JSON'**
  String get invalidJson;

  /// No description provided for @invalidNumber.
  ///
  /// In en, this message translates to:
  /// **'invalid number'**
  String get invalidNumber;

  /// No description provided for @invalidValue.
  ///
  /// In en, this message translates to:
  /// **'Invalid value'**
  String get invalidValue;

  /// No description provided for @ipAddress.
  ///
  /// In en, this message translates to:
  /// **'IP address'**
  String get ipAddress;

  /// No description provided for @keepLast.
  ///
  /// In en, this message translates to:
  /// **'Keep the last'**
  String get keepLast;

  /// No description provided for @keepLocal.
  ///
  /// In en, this message translates to:
  /// **'Keep mine'**
  String get keepLocal;

  /// No description provided for @keyChangeWarning.
  ///
  /// In en, this message translates to:
  /// **'The database is rewritten and checked before replacing the old file. Make a backup first. A lost key cannot be recovered.'**
  String get keyChangeWarning;

  /// No description provided for @keyColumnsHelp.
  ///
  /// In en, this message translates to:
  /// **'Columns that identify a duplicate:'**
  String get keyColumnsHelp;

  /// No description provided for @keyLossWarning.
  ///
  /// In en, this message translates to:
  /// **'If you lose this key, nobody (not even AFRICA DIGITAL FACTORY) can recover the data.'**
  String get keyLossWarning;

  /// No description provided for @keyTooShort.
  ///
  /// In en, this message translates to:
  /// **'The key must contain at least 8 characters'**
  String get keyTooShort;

  /// No description provided for @keysDiffer.
  ///
  /// In en, this message translates to:
  /// **'The two keys differ'**
  String get keysDiffer;

  /// No description provided for @lanListening.
  ///
  /// In en, this message translates to:
  /// **'Waiting for a device on port {port}'**
  String lanListening(int port);

  /// No description provided for @lanWarning.
  ///
  /// In en, this message translates to:
  /// **'Give the code only to the person in front of you. Exchanges are encrypted with this code. Stop when finished.'**
  String get lanWarning;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @lastBackup.
  ///
  /// In en, this message translates to:
  /// **'Last backup: {date}'**
  String lastBackup(String date);

  /// No description provided for @lastOpened.
  ///
  /// In en, this message translates to:
  /// **'Opened {date}'**
  String lastOpened(String date);

  /// No description provided for @lastSync.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {date}'**
  String lastSync(String date);

  /// No description provided for @license.
  ///
  /// In en, this message translates to:
  /// **'License'**
  String get license;

  /// No description provided for @licenseId.
  ///
  /// In en, this message translates to:
  /// **'License number'**
  String get licenseId;

  /// No description provided for @licenseInstalled.
  ///
  /// In en, this message translates to:
  /// **'License installed: {edition}'**
  String licenseInstalled(String edition);

  /// No description provided for @licensee.
  ///
  /// In en, this message translates to:
  /// **'Licensee'**
  String get licensee;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @lineN.
  ///
  /// In en, this message translates to:
  /// **'Line {line}'**
  String lineN(int line);

  /// No description provided for @localValue.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get localValue;

  /// No description provided for @location.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get location;

  /// No description provided for @loggedInAs.
  ///
  /// In en, this message translates to:
  /// **'Logged in as {user} ({role})'**
  String loggedInAs(String user, String role);

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get login;

  /// No description provided for @loginTo.
  ///
  /// In en, this message translates to:
  /// **'Log in to {name}'**
  String loginTo(String name);

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logout;

  /// No description provided for @manageLicense.
  ///
  /// In en, this message translates to:
  /// **'Manage the license'**
  String get manageLicense;

  /// No description provided for @manyToMany.
  ///
  /// In en, this message translates to:
  /// **'Many-to-many link'**
  String get manyToMany;

  /// No description provided for @mapping.
  ///
  /// In en, this message translates to:
  /// **'Column mapping'**
  String get mapping;

  /// No description provided for @maxDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices allowed'**
  String get maxDevices;

  /// No description provided for @mediaExported.
  ///
  /// In en, this message translates to:
  /// **'{n} file(s) exported to {path}'**
  String mediaExported(int n, String path);

  /// No description provided for @mergeAdditive.
  ///
  /// In en, this message translates to:
  /// **'Add up changes (stock, counters)'**
  String get mergeAdditive;

  /// No description provided for @mergeDefault.
  ///
  /// In en, this message translates to:
  /// **'Table policy'**
  String get mergeDefault;

  /// No description provided for @mergeHelp.
  ///
  /// In en, this message translates to:
  /// **'What to do when two devices change this value'**
  String get mergeHelp;

  /// No description provided for @mergeLww.
  ///
  /// In en, this message translates to:
  /// **'Most recent change wins'**
  String get mergeLww;

  /// No description provided for @mergeManual.
  ///
  /// In en, this message translates to:
  /// **'Ask me (conflict)'**
  String get mergeManual;

  /// No description provided for @mergeStrategy.
  ///
  /// In en, this message translates to:
  /// **'Sync merge'**
  String get mergeStrategy;

  /// No description provided for @missingAt.
  ///
  /// In en, this message translates to:
  /// **'Not found at {path}'**
  String missingAt(String path);

  /// No description provided for @missingFiles.
  ///
  /// In en, this message translates to:
  /// **'{n} missing file(s)'**
  String missingFiles(int n);

  /// No description provided for @moreErrors.
  ///
  /// In en, this message translates to:
  /// **'… and {more} more'**
  String moreErrors(int more);

  /// No description provided for @nameRequired.
  ///
  /// In en, this message translates to:
  /// **'A name is required'**
  String get nameRequired;

  /// No description provided for @needTwoTables.
  ///
  /// In en, this message translates to:
  /// **'Create at least two tables first'**
  String get needTwoTables;

  /// No description provided for @never.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get never;

  /// No description provided for @newDatabase.
  ///
  /// In en, this message translates to:
  /// **'New database'**
  String get newDatabase;

  /// No description provided for @newKey.
  ///
  /// In en, this message translates to:
  /// **'New key'**
  String get newKey;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @newTable.
  ///
  /// In en, this message translates to:
  /// **'New table'**
  String get newTable;

  /// No description provided for @noBackupYet.
  ///
  /// In en, this message translates to:
  /// **'No backup yet'**
  String get noBackupYet;

  /// No description provided for @noFile.
  ///
  /// In en, this message translates to:
  /// **'No file'**
  String get noFile;

  /// No description provided for @noFiles.
  ///
  /// In en, this message translates to:
  /// **'No file yet'**
  String get noFiles;

  /// No description provided for @noIndexes.
  ///
  /// In en, this message translates to:
  /// **'No custom index'**
  String get noIndexes;

  /// No description provided for @noNotifications.
  ///
  /// In en, this message translates to:
  /// **'No notification'**
  String get noNotifications;

  /// No description provided for @noPeers.
  ///
  /// In en, this message translates to:
  /// **'No device synchronized yet'**
  String get noPeers;

  /// No description provided for @noRecent.
  ///
  /// In en, this message translates to:
  /// **'No recent database. Create one to start.'**
  String get noRecent;

  /// No description provided for @noTables.
  ///
  /// In en, this message translates to:
  /// **'No table yet'**
  String get noTables;

  /// No description provided for @noUsers.
  ///
  /// In en, this message translates to:
  /// **'No user: anyone who can open this database has full access.'**
  String get noUsers;

  /// No description provided for @noVerificationKey.
  ///
  /// In en, this message translates to:
  /// **'This build contains no license verification key, so licenses cannot be installed. Community edition applies.'**
  String get noVerificationKey;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @notAContainer.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder whose name ends with .afdb'**
  String get notAContainer;

  /// No description provided for @notEncryptedInfo.
  ///
  /// In en, this message translates to:
  /// **'The database is not encrypted: anyone who copies the folder can read it.'**
  String get notEncryptedInfo;

  /// No description provided for @notLoggedIn.
  ///
  /// In en, this message translates to:
  /// **'Not logged in'**
  String get notLoggedIn;

  /// No description provided for @notVerified.
  ///
  /// In en, this message translates to:
  /// **'not verified'**
  String get notVerified;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @onDelete.
  ///
  /// In en, this message translates to:
  /// **'When the referenced record is deleted'**
  String get onDelete;

  /// No description provided for @onDeleteCascade.
  ///
  /// In en, this message translates to:
  /// **'Delete these records too'**
  String get onDeleteCascade;

  /// No description provided for @onDeleteRestrict.
  ///
  /// In en, this message translates to:
  /// **'Block the deletion'**
  String get onDeleteRestrict;

  /// No description provided for @onDeleteSetNull.
  ///
  /// In en, this message translates to:
  /// **'Clear the reference'**
  String get onDeleteSetNull;

  /// No description provided for @onInvalidRows.
  ///
  /// In en, this message translates to:
  /// **'Invalid rows'**
  String get onInvalidRows;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @openAndroidHint.
  ///
  /// In en, this message translates to:
  /// **'On Android, databases are listed below. To bring one from elsewhere, restore its backup (.afdbpack).'**
  String get openAndroidHint;

  /// No description provided for @openConflicts.
  ///
  /// In en, this message translates to:
  /// **'{n} conflict(s) waiting for a decision'**
  String openConflicts(int n);

  /// No description provided for @openDatabase.
  ///
  /// In en, this message translates to:
  /// **'Open…'**
  String get openDatabase;

  /// No description provided for @opening.
  ///
  /// In en, this message translates to:
  /// **'Opening…'**
  String get opening;

  /// No description provided for @orphanBlobs.
  ///
  /// In en, this message translates to:
  /// **'{n} orphan file(s)'**
  String orphanBlobs(int n);

  /// No description provided for @otherDatabases.
  ///
  /// In en, this message translates to:
  /// **'Other databases in the folder'**
  String get otherDatabases;

  /// No description provided for @otherValue.
  ///
  /// In en, this message translates to:
  /// **'Other value'**
  String get otherValue;

  /// No description provided for @pageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {page} / {pages}'**
  String pageOf(int page, int pages);

  /// No description provided for @pairingCode.
  ///
  /// In en, this message translates to:
  /// **'Pairing code'**
  String get pairingCode;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get passwordTooShort;

  /// No description provided for @passwordsDiffer.
  ///
  /// In en, this message translates to:
  /// **'The passwords differ'**
  String get passwordsDiffer;

  /// No description provided for @peersCount.
  ///
  /// In en, this message translates to:
  /// **'{n} known device(s)'**
  String peersCount(int n);

  /// No description provided for @policyFieldMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge field by field (recommended)'**
  String get policyFieldMerge;

  /// No description provided for @policyLww.
  ///
  /// In en, this message translates to:
  /// **'Most recent change wins'**
  String get policyLww;

  /// No description provided for @policyManual.
  ///
  /// In en, this message translates to:
  /// **'Always ask (money, contracts)'**
  String get policyManual;

  /// No description provided for @port.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get port;

  /// No description provided for @preview.
  ///
  /// In en, this message translates to:
  /// **'Preview ({n} rows read)'**
  String preview(int n);

  /// No description provided for @reading.
  ///
  /// In en, this message translates to:
  /// **'Reading the file…'**
  String get reading;

  /// No description provided for @receiveOnLan.
  ///
  /// In en, this message translates to:
  /// **'Wait for a device'**
  String get receiveOnLan;

  /// No description provided for @recentDatabases.
  ///
  /// In en, this message translates to:
  /// **'Recent databases'**
  String get recentDatabases;

  /// No description provided for @records.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get records;

  /// No description provided for @recordsTotal.
  ///
  /// In en, this message translates to:
  /// **'{n} record(s)'**
  String recordsTotal(int n);

  /// No description provided for @reencrypting.
  ///
  /// In en, this message translates to:
  /// **'Rewriting the database…'**
  String get reencrypting;

  /// No description provided for @referencesTable.
  ///
  /// In en, this message translates to:
  /// **'References table'**
  String get referencesTable;

  /// No description provided for @rememberKey.
  ///
  /// In en, this message translates to:
  /// **'Remember the key on this device'**
  String get rememberKey;

  /// No description provided for @rememberKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Stored in the system secure storage, never in a file'**
  String get rememberKeyHint;

  /// No description provided for @remoteValue.
  ///
  /// In en, this message translates to:
  /// **'Other device'**
  String get remoteValue;

  /// No description provided for @removeEncryption.
  ///
  /// In en, this message translates to:
  /// **'Remove encryption'**
  String get removeEncryption;

  /// No description provided for @removeLicense.
  ///
  /// In en, this message translates to:
  /// **'Remove the license'**
  String get removeLicense;

  /// No description provided for @removeLicenseHelp.
  ///
  /// In en, this message translates to:
  /// **'Premium features stop. Your data is not touched.'**
  String get removeLicenseHelp;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @renameTable.
  ///
  /// In en, this message translates to:
  /// **'Rename table'**
  String get renameTable;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @resetDefault.
  ///
  /// In en, this message translates to:
  /// **'Back to default'**
  String get resetDefault;

  /// No description provided for @resolve.
  ///
  /// In en, this message translates to:
  /// **'Resolve'**
  String get resolve;

  /// No description provided for @resolveConflict.
  ///
  /// In en, this message translates to:
  /// **'Resolve the conflict'**
  String get resolveConflict;

  /// No description provided for @restoreAs.
  ///
  /// In en, this message translates to:
  /// **'Restore as a new database'**
  String get restoreAs;

  /// No description provided for @restoreAsNew.
  ///
  /// In en, this message translates to:
  /// **'Restore as new database'**
  String get restoreAsNew;

  /// No description provided for @restoreBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore a backup'**
  String get restoreBackup;

  /// No description provided for @restoredTo.
  ///
  /// In en, this message translates to:
  /// **'Restored to {path}'**
  String restoredTo(String path);

  /// No description provided for @restoring.
  ///
  /// In en, this message translates to:
  /// **'Verifying and restoring…'**
  String get restoring;

  /// No description provided for @role.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get role;

  /// No description provided for @rows.
  ///
  /// In en, this message translates to:
  /// **'Rows'**
  String get rows;

  /// No description provided for @rowsCount.
  ///
  /// In en, this message translates to:
  /// **'{n} row(s)'**
  String rowsCount(int n);

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saveCopy.
  ///
  /// In en, this message translates to:
  /// **'Save a copy…'**
  String get saveCopy;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// No description provided for @selectTable.
  ///
  /// In en, this message translates to:
  /// **'Select a table'**
  String get selectTable;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @sheet.
  ///
  /// In en, this message translates to:
  /// **'Sheet'**
  String get sheet;

  /// No description provided for @simulate.
  ///
  /// In en, this message translates to:
  /// **'Simulate'**
  String get simulate;

  /// No description provided for @simulating.
  ///
  /// In en, this message translates to:
  /// **'Simulating (nothing is saved)…'**
  String get simulating;

  /// No description provided for @size.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get size;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @storedBytes.
  ///
  /// In en, this message translates to:
  /// **'{size} stored'**
  String storedBytes(String size);

  /// No description provided for @sync.
  ///
  /// In en, this message translates to:
  /// **'Synchronization'**
  String get sync;

  /// No description provided for @syncByFile.
  ///
  /// In en, this message translates to:
  /// **'By file (USB key, shared folder, messaging)'**
  String get syncByFile;

  /// No description provided for @syncDisabled.
  ///
  /// In en, this message translates to:
  /// **'Change tracking is off'**
  String get syncDisabled;

  /// No description provided for @syncEnabled.
  ///
  /// In en, this message translates to:
  /// **'Change tracking is on'**
  String get syncEnabled;

  /// No description provided for @syncHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional. Works without Internet. Each change has a unique identifier: importing the same file twice changes nothing.'**
  String get syncHelp;

  /// No description provided for @syncLan.
  ///
  /// In en, this message translates to:
  /// **'Local network (Wi-Fi)'**
  String get syncLan;

  /// No description provided for @syncReport.
  ///
  /// In en, this message translates to:
  /// **'Synchronization report'**
  String get syncReport;

  /// No description provided for @syncSummary.
  ///
  /// In en, this message translates to:
  /// **'{received} received · {applied} applied · {known} already known\n{conflicts} conflict(s) · {files} file(s) received · {sent} sent'**
  String syncSummary(int received, int applied, int known, int conflicts, int files, int sent);

  /// No description provided for @syncWithDevice.
  ///
  /// In en, this message translates to:
  /// **'Sync with a device'**
  String get syncWithDevice;

  /// No description provided for @syncing.
  ///
  /// In en, this message translates to:
  /// **'Synchronizing…'**
  String get syncing;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @tableName.
  ///
  /// In en, this message translates to:
  /// **'Table name'**
  String get tableName;

  /// No description provided for @tables.
  ///
  /// In en, this message translates to:
  /// **'Tables'**
  String get tables;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Your data, on your devices, under your control.'**
  String get tagline;

  /// No description provided for @takeRemote.
  ///
  /// In en, this message translates to:
  /// **'Take theirs'**
  String get takeRemote;

  /// No description provided for @targetTable.
  ///
  /// In en, this message translates to:
  /// **'Target table'**
  String get targetTable;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @thisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get thisDevice;

  /// No description provided for @trackChanges.
  ///
  /// In en, this message translates to:
  /// **'Track changes for synchronization'**
  String get trackChanges;

  /// No description provided for @trackChangesHelp.
  ///
  /// In en, this message translates to:
  /// **'Must be on before the changes you want to share'**
  String get trackChangesHelp;

  /// No description provided for @type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get type;

  /// No description provided for @typeBlob.
  ///
  /// In en, this message translates to:
  /// **'Binary'**
  String get typeBlob;

  /// No description provided for @typeBoolean.
  ///
  /// In en, this message translates to:
  /// **'Yes / No'**
  String get typeBoolean;

  /// No description provided for @typeDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get typeDate;

  /// No description provided for @typeDatetime.
  ///
  /// In en, this message translates to:
  /// **'Date and time'**
  String get typeDatetime;

  /// No description provided for @typeDecimal.
  ///
  /// In en, this message translates to:
  /// **'Exact decimal'**
  String get typeDecimal;

  /// No description provided for @typeFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get typeFile;

  /// No description provided for @typeInteger.
  ///
  /// In en, this message translates to:
  /// **'Integer'**
  String get typeInteger;

  /// No description provided for @typeJson.
  ///
  /// In en, this message translates to:
  /// **'JSON'**
  String get typeJson;

  /// No description provided for @typeReference.
  ///
  /// In en, this message translates to:
  /// **'Reference / identifier'**
  String get typeReference;

  /// No description provided for @typeText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get typeText;

  /// No description provided for @typeTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get typeTime;

  /// No description provided for @unique.
  ///
  /// In en, this message translates to:
  /// **'Unique'**
  String get unique;

  /// No description provided for @usedBy.
  ///
  /// In en, this message translates to:
  /// **'used by {uses}'**
  String usedBy(int uses);

  /// No description provided for @usedSpace.
  ///
  /// In en, this message translates to:
  /// **'Space used: {size}'**
  String usedSpace(String size);

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'User name'**
  String get username;

  /// No description provided for @usersAndRoles.
  ///
  /// In en, this message translates to:
  /// **'Users and roles'**
  String get usersAndRoles;

  /// No description provided for @verified.
  ///
  /// In en, this message translates to:
  /// **'verified'**
  String get verified;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verify;

  /// No description provided for @verifyFiles.
  ///
  /// In en, this message translates to:
  /// **'Verify files'**
  String get verifyFiles;

  /// No description provided for @verifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying…'**
  String get verifying;

  /// No description provided for @viewData.
  ///
  /// In en, this message translates to:
  /// **'View data'**
  String get viewData;

  /// No description provided for @withoutMedia.
  ///
  /// In en, this message translates to:
  /// **'without files'**
  String get withoutMedia;

  /// No description provided for @thirdPartyLicenses.
  ///
  /// In en, this message translates to:
  /// **'Third-party licenses'**
  String get thirdPartyLicenses;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
