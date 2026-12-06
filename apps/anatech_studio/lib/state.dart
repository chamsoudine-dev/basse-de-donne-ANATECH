import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;

/// Ed25519 public key (base64) of the license issuer, injected at build time:
/// `flutter build ... --dart-define=ANATECH_LICENSE_PUBLIC_KEY=<base64>`.
/// It is a public key (not a secret). Without it, licenses cannot be
/// verified and the Community edition applies.
const _licenseKeyB64 = String.fromEnvironment('ANATECH_LICENSE_PUBLIC_KEY');

enum NoticeLevel { info, success, warning, error }

/// A notification. [code] is localized by the UI: `text` (detail already
/// localized), `autoBackup` (detail = pack path), `autoBackupFailed`
/// (detail = error).
class StudioNotice {
  StudioNotice(this.level, this.code, this.detail) : time = DateTime.now();
  final NoticeLevel level;
  final String code;
  final String detail;
  final DateTime time;
}

/// Persistent Studio preferences (no secret is stored here).
class StudioSettings {
  StudioSettings({this.locale, this.databasesDirectory, this.themeMode = ThemeMode.system});
  String? locale;
  String? databasesDirectory;
  ThemeMode themeMode;

  Map<String, Object?> toJson() => {
    'locale': locale,
    'databasesDirectory': databasesDirectory,
    'theme': themeMode.name,
  };

  factory StudioSettings.fromJson(Map<String, Object?> j) => StudioSettings(
    locale: j['locale'] as String?,
    databasesDirectory: j['databasesDirectory'] as String?,
    themeMode: ThemeMode.values.where((t) => t.name == j['theme']).firstOrNull ?? ThemeMode.system,
  );
}

/// Encryption keys the user chose to remember on this device. They live in
/// the OS secure storage (Android Keystore-backed EncryptedSharedPreferences
/// / Windows Credential Manager / libsecret), never in files or source.
class KeyVault {
  KeyVault([FlutterSecureStorage? storage]) : _s = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;

  String _k(String containerId) => 'anatech.key.$containerId';

  Future<String?> read(String containerId) async {
    try {
      return await _s.read(key: _k(containerId));
    } catch (_) {
      return null; // Secure storage unavailable: the user types the key.
    }
  }

  Future<bool> write(String containerId, String key) async {
    try {
      await _s.write(key: _k(containerId), value: key);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> forget(String containerId) async {
    try {
      await _s.delete(key: _k(containerId));
    } catch (_) {}
  }
}

/// Application state shared by all Studio screens.
class StudioState extends ChangeNotifier {
  StudioState._(this.supportDirectory, this.anatech, this.settings, this.vault);

  final String supportDirectory;
  Anatech anatech;
  final StudioSettings settings;
  final KeyVault vault;
  final List<StudioNotice> notices = [];
  AnatechDb? current;
  Timer? _scheduler;
  StreamSubscription<Set<String>>? _changesSub;

  /// Incremented whenever data changes in the current database, so screens
  /// can reload.
  int revision = 0;

  static Future<StudioState> load(String supportDirectory, {KeyVault? vault}) async {
    final settingsFile = File(p.join(supportDirectory, 'studio_settings.json'));
    StudioSettings settings;
    try {
      settings = settingsFile.existsSync()
          ? StudioSettings.fromJson(
              (jsonDecode(settingsFile.readAsStringSync()) as Map).cast<String, Object?>(),
            )
          : StudioSettings();
    } catch (_) {
      settings = StudioSettings(); // Damaged preferences never block the app.
    }
    final anatech = await Anatech.initialize(_config(supportDirectory, settings));
    return StudioState._(supportDirectory, anatech, settings, vault ?? KeyVault());
  }

  static AnatechConfig _config(String dir, StudioSettings s) => AnatechConfig(
    dataDirectory: p.join(dir, 'anatech'),
    deviceName: Platform.localHostname,
    licensePublicKey: _licenseKeyB64.isEmpty ? null : base64Decode(_licenseKeyB64),
    defaultDatabaseDirectory: s.databasesDirectory,
  );

  bool get licenseVerificationAvailable => _licenseKeyB64.isNotEmpty;

  String get databasesDirectory => settings.databasesDirectory ?? anatech.databasesDirectory;

  /// Folder for exports created by Studio (copies can then be saved elsewhere).
  String get exportsDirectory {
    final d = Directory(p.join(supportDirectory, 'exports'))..createSync(recursive: true);
    return d.path;
  }

  Future<void> saveSettings() async {
    final f = File(p.join(supportDirectory, 'studio_settings.json'));
    await f.writeAsString(jsonEncode(settings.toJson()));
    notifyListeners();
  }

  Future<void> setDatabasesDirectory(String? dir) async {
    settings.databasesDirectory = dir;
    await saveSettings();
  }

  void notify(NoticeLevel level, String message, {String code = 'text'}) {
    notices.insert(0, StudioNotice(level, code, message));
    if (notices.length > 100) notices.removeLast();
    notifyListeners();
  }

  // ---------------------------------------------------------------- databases

  Future<AnatechDb> create(
    String name, {
    String? directory,
    String? encryptionKey,
    bool rememberKey = false,
  }) async {
    final db = await anatech.createDatabase(
      name,
      directory: directory ?? databasesDirectory,
      encryptionKey: encryptionKey,
    );
    if (encryptionKey != null && rememberKey) {
      await vault.write(db.container.manifest.containerId, encryptionKey);
    }
    _setCurrent(db);
    return db;
  }

  Future<AnatechDb> open(String path, {String? encryptionKey, bool rememberKey = false}) async {
    final db = await anatech.openDatabase(path, encryptionKey: encryptionKey);
    if (encryptionKey != null && rememberKey) {
      await vault.write(db.container.manifest.containerId, encryptionKey);
    }
    _setCurrent(db);
    return db;
  }

  /// Key remembered for a container, if the user allowed it.
  Future<String?> rememberedKey(String path) async {
    try {
      final info = await anatech.inspect(path);
      if (!info.manifest.encrypted) return null;
      return await vault.read(info.manifest.containerId);
    } catch (_) {
      return null;
    }
  }

  void replaceCurrent(AnatechDb db) => _setCurrent(db);

  void _setCurrent(AnatechDb db) {
    _changesSub?.cancel();
    current = db;
    revision++;
    _changesSub = db.changes.listen((_) {
      revision++;
      notifyListeners();
    });
    _scheduler?.cancel();
    _scheduler = Timer.periodic(const Duration(minutes: 15), (_) => runScheduledBackup());
    unawaited(runScheduledBackup());
    notifyListeners();
  }

  /// Runs the automatic backup when it is due (licensed feature). Errors are
  /// reported as notifications, never thrown at the UI.
  Future<void> runScheduledBackup() async {
    final db = current;
    if (db == null || db.isClosed) return;
    try {
      final r = await db.runScheduledBackup();
      if (r != null) notify(NoticeLevel.success, r.path, code: 'autoBackup');
    } catch (e) {
      notify(NoticeLevel.error, describeError(e), code: 'autoBackupFailed');
    }
  }

  Future<void> closeCurrent() async {
    _scheduler?.cancel();
    await _changesSub?.cancel();
    _changesSub = null;
    final db = current;
    current = null;
    if (db != null && !db.isClosed) await db.close();
    notifyListeners();
  }

  void touch() {
    revision++;
    notifyListeners();
  }

  @override
  void dispose() {
    _scheduler?.cancel();
    _changesSub?.cancel();
    unawaited(anatech.closeAll());
    super.dispose();
  }
}

/// Plain-text description of an error for logs/notifications.
String describeError(Object e) => e is AnatechException ? e.message : e.toString();

String formatBytes(int b) {
  if (b < 1024) return '$b B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var v = b / 1024;
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(v < 10 ? 1 : 0)} ${units[i]}';
}

@visibleForTesting
StudioSettings settingsFromJsonForTest(Map<String, Object?> j) => StudioSettings.fromJson(j);
