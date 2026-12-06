import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../errors.dart';
import '../util/ids.dart';
import 'sync_engine.dart';

/// Local-network transport for ANATECH SYNC (no Internet, no server).
///
/// Device B starts a [LanSyncServer] and shows its pairing code; device A
/// calls [LanSyncClient.sync] with B's address and that code. Every bundle
/// travels encrypted with the pairing code (SQLCipher vault: AES-256 +
/// HMAC-SHA512, PBKDF2 256k), so eavesdroppers on the LAN learn nothing and
/// cannot forge changes. Pairing codes are single-session secrets.
class LanSyncServer {
  LanSyncServer._(this._server, this.engine, this.pairingCode);

  final HttpServer _server;
  final SyncEngine engine;
  final String pairingCode;
  int _failures = 0;
  static const maxFailures = 5;
  final _events = StreamController<SyncReport>.broadcast();

  int get port => _server.port;
  InternetAddress get address => _server.address;

  /// Reports of each synchronisation served.
  Stream<SyncReport> get reports => _events.stream;

  /// Random human-typable code (10 chars of Crockford base32 = 50 bits).
  static String newPairingCode() {
    const alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
    final r = Random.secure();
    return List.generate(10, (_) => alphabet[r.nextInt(32)]).join();
  }

  static Future<LanSyncServer> start(
    SyncEngine engine, {
    int port = 47700,
    String? pairingCode,
    InternetAddress? address,
  }) async {
    if (!engine.enabled) {
      throw AnatechException(AnatechErrorCode.invalidState, 'Enable synchronisation first');
    }
    final server = await HttpServer.bind(address ?? InternetAddress.anyIPv4, port);
    final s = LanSyncServer._(server, engine, pairingCode ?? newPairingCode());
    server.listen(s._handle);
    return s;
  }

  Future<void> stop() async {
    await _server.close(force: true);
    await _events.close();
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    try {
      if (req.method == 'GET' && req.uri.path == '/anatech/v1/hello') {
        res.headers.contentType = ContentType.json;
        res.write(
          jsonEncode({
            'product': 'ANATECH',
            'protocol': 1,
            'device': engine.deviceId,
            'name': engine.deviceName,
          }),
        );
      } else if (req.method == 'POST' && req.uri.path == '/anatech/v1/sync') {
        if (_failures >= maxFailures) {
          res.statusCode = HttpStatus.tooManyRequests;
          res.write('Too many failed attempts: restart pairing');
        } else {
          await _sync(req, res);
        }
      } else {
        res.statusCode = HttpStatus.notFound;
      }
    } on Object catch (e) {
      res.statusCode = HttpStatus.internalServerError;
      res.write(e is AnatechException ? e.message : 'Internal error');
    } finally {
      await res.close();
    }
  }

  Future<void> _sync(HttpRequest req, HttpResponse res) async {
    final tmp = Directory(p.join(engine.container.dir('tmp'), 'lan-${newRandomId()}'))
      ..createSync(recursive: true);
    try {
      final inFile = p.join(tmp.path, 'in.afsync');
      final sink = File(inFile).openWrite();
      var size = 0;
      await for (final chunk in req) {
        size += chunk.length;
        if (size > 2 * 1024 * 1024 * 1024) {
          throw AnatechException(AnatechErrorCode.sync, 'Bundle too large');
        }
        sink.add(chunk);
      }
      await sink.close();
      SyncReport report;
      try {
        report = engine.importBundle(inFile, password: pairingCode);
      } on AnatechException catch (e) {
        if (e.code == AnatechErrorCode.wrongKey) {
          _failures++;
          res.statusCode = HttpStatus.forbidden;
          res.write('Wrong pairing code');
          return;
        }
        res.statusCode = HttpStatus.conflict;
        res.write(e.message);
        return;
      }
      final from = req.headers.value('x-anatech-device');
      final out = engine.exportBundle(
        p.join(tmp.path, 'out.afsync'),
        peerId: from,
        password: pairingCode,
      );
      report.sent = engine.buildBundle(from).changes.length;
      res.headers.contentType = ContentType.binary;
      await res.addStream(File(out).openRead());
      _events.add(report);
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }
}

class LanSyncClient {
  static final _http = HttpClient()..connectionTimeout = const Duration(seconds: 10);

  /// Synchronises [engine] with the server at [host]:[port] in both
  /// directions. Returns the report of the changes received.
  static Future<SyncReport> sync(
    SyncEngine engine,
    String host,
    int port,
    String pairingCode,
  ) async {
    final hello = await _get(host, port, '/anatech/v1/hello');
    final serverDevice = hello['device'] as String;
    final tmp = Directory(p.join(engine.container.dir('tmp'), 'lan-${newRandomId()}'))
      ..createSync(recursive: true);
    try {
      final out = engine.exportBundle(
        p.join(tmp.path, 'out.afsync'),
        peerId: serverDevice,
        password: pairingCode,
      );
      final sent = engine.buildBundle(serverDevice).changes.length;
      final req = await _http.post(host, port, '/anatech/v1/sync');
      req.headers.set('x-anatech-device', engine.deviceId);
      req.headers.contentType = ContentType.binary;
      await req.addStream(File(out).openRead());
      final res = await req.close();
      if (res.statusCode != 200) {
        final msg = await utf8.decodeStream(res);
        throw AnatechException(
          res.statusCode == 403 ? AnatechErrorCode.wrongKey : AnatechErrorCode.sync,
          'Sync refused by ${hello['name']}: $msg',
          details: {'status': res.statusCode},
        );
      }
      final inFile = p.join(tmp.path, 'in.afsync');
      final sink = File(inFile).openWrite();
      await res.pipe(sink);
      final report = engine.importBundle(inFile, password: pairingCode);
      report.sent = sent;
      return report;
    } on SocketException catch (e) {
      throw AnatechException(
        AnatechErrorCode.sync,
        'Cannot reach $host:$port (${e.message})',
        cause: e,
      );
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }

  static Future<Map<String, Object?>> _get(String host, int port, String path) async {
    try {
      final req = await _http.get(host, port, path);
      final res = await req.close();
      final body = await utf8.decodeStream(res);
      final j = (jsonDecode(body) as Map).cast<String, Object?>();
      if (j['product'] != 'ANATECH') throw const FormatException();
      return j;
    } on SocketException catch (e) {
      throw AnatechException(
        AnatechErrorCode.sync,
        'Cannot reach $host:$port (${e.message})',
        cause: e,
      );
    } on FormatException {
      throw AnatechException(AnatechErrorCode.sync, '$host:$port is not an ANATECH device');
    }
  }
}
