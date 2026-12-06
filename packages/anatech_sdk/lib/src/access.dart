import 'dart:convert';
import 'dart:math';

import 'package:anatech_core/anatech_core.dart';
import 'package:cryptography/cryptography.dart';

/// Operations controlled by [AccessPolicy].
enum Permission { read, insert, update, delete, schema, export, backup, admin }

/// A named set of permissions, globally ("*") or per table.
class Role {
  const Role(this.name, this.grants);
  final String name;

  /// table name or "*" -> permissions.
  final Map<String, Set<Permission>> grants;

  bool allows(String? table, Permission p) {
    final all = grants['*'] ?? const {};
    if (all.contains(Permission.admin) || all.contains(p)) return true;
    if (table == null) return false;
    return grants[table]?.contains(p) ?? false;
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'grants': {
      for (final e in grants.entries) e.key: [for (final p in e.value) p.name],
    },
  };

  factory Role.fromJson(Map<String, Object?> j) => Role(j['name'] as String, {
    for (final e in (j['grants'] as Map).entries)
      e.key as String: {for (final p in (e.value as List)) Permission.values.byName(p as String)},
  });

  static const admin = Role('admin', {
    '*': {Permission.admin},
  });
  static const editor = Role('editor', {
    '*': {
      Permission.read,
      Permission.insert,
      Permission.update,
      Permission.delete,
      Permission.export,
    },
  });
  static const viewer = Role('viewer', {
    '*': {Permission.read},
  });
}

class LocalUser {
  LocalUser(this.username, this.role, this.passwordHash, this.disabled);
  final String username;
  final String role;

  /// `pbkdf2-sha256$<iterations>$<salt b64>$<hash b64>` — never the password.
  final String passwordHash;
  final bool disabled;

  Map<String, Object?> toJson() => {
    'username': username,
    'role': role,
    'hash': passwordHash,
    'disabled': disabled,
  };
  factory LocalUser.fromJson(Map<String, Object?> j) => LocalUser(
    j['username'] as String,
    j['role'] as String,
    j['hash'] as String,
    j['disabled'] as bool? ?? false,
  );
}

/// Password hashing (PBKDF2-HMAC-SHA256, per-user random salt). Parameters
/// are stored with the hash so they can be raised later.
class PasswordHasher {
  static const iterations = 150000;

  static Future<String> hash(String password, {int iter = iterations}) async {
    if (password.length < 8) {
      throw AnatechException(
        AnatechErrorCode.validationFailed,
        'Password must contain at least 8 characters',
      );
    }
    final r = Random.secure();
    final salt = List<int>.generate(16, (_) => r.nextInt(256));
    final key = await Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iter,
      bits: 256,
    ).deriveKeyFromPassword(password: password, nonce: salt);
    final bytes = await key.extractBytes();
    return 'pbkdf2-sha256\$$iter\$${base64Encode(salt)}\$${base64Encode(bytes)}';
  }

  static Future<bool> verify(String password, String stored) async {
    final parts = stored.split(r'$');
    if (parts.length != 4 || parts[0] != 'pbkdf2-sha256') return false;
    final key = await Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: int.parse(parts[1]),
      bits: 256,
    ).deriveKeyFromPassword(password: password, nonce: base64Decode(parts[2]));
    final a = await key.extractBytes();
    final b = base64Decode(parts[3]);
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i]; // constant time
    }
    return diff == 0;
  }
}

/// Users and roles stored inside the container (hashes only).
///
/// This is application-level access control for apps that embed ANATECH:
/// it is NOT a substitute for encryption against someone who has the file
/// (see THREAT_MODEL.md).
class AccessPolicy {
  AccessPolicy(this._db);
  final AnatechDatabase _db;

  bool get enabled => users().isNotEmpty;

  Map<String, Role> roles() {
    final s = _db.getMeta('auth.roles');
    final custom = s == null
        ? <String, Role>{}
        : {
            for (final r in (jsonDecode(s) as List))
              (r as Map)['name'] as String: Role.fromJson(r.cast()),
          };
    return {'admin': Role.admin, 'editor': Role.editor, 'viewer': Role.viewer, ...custom};
  }

  void saveRole(Role role) {
    if (const {'admin', 'editor', 'viewer'}.contains(role.name)) {
      invalidArg('Built-in roles cannot be redefined');
    }
    final all = roles()..[role.name] = role;
    _db.transaction(() {
      _db.setMeta(
        'auth.roles',
        jsonEncode([
          for (final r in all.values)
            if (!const {'admin', 'editor', 'viewer'}.contains(r.name)) r.toJson(),
        ]),
      );
      _db.audit('auth.role', role.name, role.toJson());
    });
  }

  List<LocalUser> users() {
    final s = _db.getMeta('auth.users');
    if (s == null) return [];
    return [for (final u in (jsonDecode(s) as List)) LocalUser.fromJson((u as Map).cast())];
  }

  void _saveUsers(List<LocalUser> list) =>
      _db.setMeta('auth.users', jsonEncode([for (final u in list) u.toJson()]));

  Future<void> addUser(String username, String password, String role) async {
    if (!RegExp(r'^[A-Za-z0-9._@-]{2,64}$').hasMatch(username)) {
      invalidArg('Invalid username');
    }
    if (!roles().containsKey(role)) invalidArg('Unknown role "$role"');
    if (users().any((u) => u.username == username)) {
      throw AnatechException(AnatechErrorCode.alreadyExists, 'User exists');
    }
    final hash = await PasswordHasher.hash(password);
    _db.transaction(() {
      _saveUsers([...users(), LocalUser(username, role, hash, false)]);
      _db.audit('auth.user.add', username, {'role': role});
    });
  }

  Future<void> setPassword(String username, String newPassword) async {
    final hash = await PasswordHasher.hash(newPassword);
    _db.transaction(() {
      _saveUsers([
        for (final u in users())
          u.username == username ? LocalUser(u.username, u.role, hash, u.disabled) : u,
      ]);
      _db.audit('auth.user.password', username, const {});
    });
  }

  void setDisabled(String username, bool disabled) => _db.transaction(() {
    _saveUsers([
      for (final u in users())
        u.username == username ? LocalUser(u.username, u.role, u.passwordHash, disabled) : u,
    ]);
    _db.audit('auth.user.disabled', username, {'disabled': disabled});
  });

  Future<Session> login(String username, String password) async {
    final u = users().where((x) => x.username == username).firstOrNull;
    final ok = u != null && !u.disabled && await PasswordHasher.verify(password, u.passwordHash);
    _db.transaction(() => _db.audit(ok ? 'auth.login' : 'auth.login.failed', username, const {}));
    if (!ok) {
      throw AnatechException(AnatechErrorCode.permissionDenied, 'Invalid credentials');
    }
    return Session(u.username, roles()[u.role] ?? Role.viewer);
  }
}

class Session {
  Session(this.username, this.role);
  final String username;
  final Role role;

  void check(String? table, Permission p) {
    if (!role.allows(table, p)) {
      throw AnatechException(
        AnatechErrorCode.permissionDenied,
        '"$username" (${role.name}) may not ${p.name}${table == null ? '' : ' on $table'}',
        details: {'permission': p.name, 'table': table},
      );
    }
  }
}
