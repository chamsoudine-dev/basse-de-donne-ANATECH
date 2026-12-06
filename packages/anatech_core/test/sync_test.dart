import 'dart:io';

import 'package:anatech_core/anatech_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'helpers.dart';

/// Two (or three) devices holding copies of the same container.
class Fleet {
  Fleet(this.root);
  final Directory root;
  final Map<String, AfdbContainer> c = {};
  final Map<String, SyncEngine> s = {};

  static Fleet create({
    List<String> devices = const ['A', 'B'],
    void Function(AnatechDatabase db)? seed,
  }) {
    final f = Fleet(tempDir());
    final a = AfdbContainer.create(
      p.join(f.root.path, 'A', 'SHOP'),
      name: 'SHOP',
      deviceId: 'dev-A',
    );
    createShopSchema(a.db);
    SyncEngine(a).enable();
    seed?.call(a.db);
    a.close();
    for (final d in devices.skip(1)) {
      AfdbContainer.copy(a.path, p.join(f.root.path, d, 'SHOP'));
    }
    for (final d in devices) {
      final c = AfdbContainer.open(p.join(f.root.path, d, 'SHOP'), deviceId: 'dev-$d');
      addTearDown(c.close);
      f.c[d] = c;
      f.s[d] = SyncEngine(c, deviceName: 'Device $d');
    }
    return f;
  }

  AnatechDatabase db(String d) => c[d]!.db;

  /// Sends pending changes from [from] to [to] through a .afsync file.
  SyncReport send(String from, String to, {String? password}) {
    final file = s[from]!.exportBundle(
      p.join(root.path, 'bundles'),
      peerId: 'dev-$to',
      password: password,
    );
    return s[to]!.importBundle(file, password: password);
  }

  void exchange(String a, String b) {
    send(a, b);
    send(b, a);
  }
}

void main() {
  test('changes propagate both ways; re-import is idempotent', () {
    final f = Fleet.create();
    final cu = f.db('A').insert('customers', {'name': 'Ali'});
    f.db('B').insert('products', {'sku': 'P1', 'label': 'Riz', 'price': '1000'});
    final bundle = f.s['A']!.exportBundle(p.join(f.root.path, 'x'), peerId: 'dev-B');
    final r1 = f.s['B']!.importBundle(bundle);
    expect(r1.applied, 1);
    final r2 = f.s['B']!.importBundle(bundle);
    expect(r2.applied, 0);
    expect(r2.alreadyKnown, 1);
    f.send('B', 'A');
    expect(f.db('B').get('customers', cu.id)!['name'], 'Ali');
    expect(f.db('A').count('products'), 1);
    // After acks, nothing is resent.
    f.send('A', 'B');
    expect(f.s['A']!.buildBundle('dev-B').changes, isEmpty);
  });

  test('stock (additive): concurrent sale and delivery both count', () {
    late String pid;
    final f = Fleet.create(
      seed: (db) {
        pid = db.insert('products', {
          'sku': 'P',
          'label': 'Ciment',
          'price': '5000',
          'stock': 10,
        }).id;
      },
    );
    f.db('A').update('products', pid, {'stock': 8}); // sold 2 on A
    f.db('B').update('products', pid, {'stock': 15}); // received 5 on B
    f.exchange('A', 'B');
    expect(f.db('A').get('products', pid)!['stock'], 13);
    expect(f.db('B').get('products', pid)!['stock'], 13);
    expect(f.s['A']!.conflicts(), isEmpty, reason: 'additive never conflicts');
  });

  test('different fields of the same record merge automatically', () {
    late String id;
    final f = Fleet.create(
      seed: (db) {
        id = db.insert('customers', {'name': 'Ibrahim', 'phone': '1'}).id;
      },
    );
    f.db('A').update('customers', id, {'phone': '2'});
    f.db('B').update('customers', id, {'vip': true});
    f.exchange('A', 'B');
    for (final d in ['A', 'B']) {
      final r = f.db(d).get('customers', id)!;
      expect([r['phone'], r['vip']], ['2', true], reason: d);
    }
  });

  test('same field (price): conflict kept, never silently overwritten; resolution converges', () {
    late String pid;
    final f = Fleet.create(
      seed: (db) {
        pid = db.insert('products', {'sku': 'P', 'label': 'Huile', 'price': '1000'}).id;
      },
    );
    f.db('A').update('products', pid, {'price': '1100'});
    f.db('B').update('products', pid, {'price': '1250'});
    f.exchange('A', 'B');
    expect(f.db('A').get('products', pid)!['price'], '1100.00', reason: 'local kept');
    expect(f.db('B').get('products', pid)!['price'], '1250.00', reason: 'local kept');
    final ca = f.s['A']!.conflicts().single;
    expect(ca.field, 'price');
    expect(ca.remoteValue, 125000);
    expect(f.s['B']!.conflicts(), hasLength(1));
    // Manager decides on A: take B's price.
    f.s['A']!.resolve(ca.id, Resolution.takeRemote);
    expect(f.db('A').get('products', pid)!['price'], '1250.00');
    f.exchange('A', 'B');
    expect(f.db('B').get('products', pid)!['price'], '1250.00');
    expect(f.s['B']!.conflicts(), isEmpty, reason: 'closed by the resolution');
    expect(f.s['A']!.conflicts(), isEmpty);
  });

  test('custom resolution value propagates', () {
    late String pid;
    final f = Fleet.create(
      seed: (db) {
        pid = db.insert('products', {'sku': 'P', 'label': 'x', 'price': '10'}).id;
      },
    );
    f.db('A').update('products', pid, {'label': 'from A'});
    f.db('B').update('products', pid, {'label': 'from B'});
    f.exchange('A', 'B');
    f.s['B']!.resolve(f.s['B']!.conflicts().single.id, Resolution.custom, customValue: 'agreed');
    f.exchange('B', 'A');
    expect(f.db('A').get('products', pid)!['label'], 'agreed');
    expect(f.s['A']!.conflicts(), isEmpty);
  });

  test('last-writer-wins table policy (labels/notes only)', () {
    late String id;
    final f = Fleet.create(
      seed: (db) {
        db.createTable(
          TableDef(
            'notes',
            conflictPolicy: ConflictPolicy.lastWriterWins,
            columns: const [ColumnDef('text', FieldType.text)],
          ),
        );
        id = db.insert('notes', {'text': 'v0'}).id;
      },
    );
    f.db('A').update('notes', id, {'text': 'A'});
    sleep(const Duration(milliseconds: 5));
    f.db('B').update('notes', id, {'text': 'B newer'});
    f.exchange('A', 'B');
    expect(f.db('A').get('notes', id)!['text'], 'B newer');
    expect(f.db('B').get('notes', id)!['text'], 'B newer');
  });

  test('delete vs concurrent update => conflict, data preserved', () {
    late String id;
    final f = Fleet.create(
      seed: (db) {
        id = db.insert('customers', {'name': 'Kadi'}).id;
      },
    );
    f.db('A').delete('customers', id);
    f.db('B').update('customers', id, {'phone': '99'});
    f.exchange('A', 'B');
    expect(f.db('B').get('customers', id), isNotNull, reason: 'not deleted silently');
    expect(f.s['B']!.conflicts().single.kind, ConflictKind.deleteVsUpdate);
    expect(f.s['A']!.conflicts().single.kind, ConflictKind.updateVsDelete);
  });

  test('delete blocked by a local reference => conflict instead of breakage', () {
    late String cid;
    final f = Fleet.create(
      seed: (db) {
        cid = db.insert('customers', {'name': 'Old'}).id;
      },
    );
    f.db('A').delete('customers', cid);
    f.db('B').insert('orders', {'customer': cid, 'total': '10'});
    f.send('A', 'B');
    expect(f.db('B').get('customers', cid), isNotNull);
    expect(f.s['B']!.conflicts().single.kind, ConflictKind.deleteBlocked);
    expect(f.db('B').checkIntegrity().ok, isTrue);
  });

  test('parent and child created in one bundle apply in order', () {
    final f = Fleet.create();
    final cu = f.db('A').insert('customers', {'name': 'New'});
    final o = f.db('A').insert('orders', {'customer': cu.id});
    f.send('A', 'B');
    expect(f.db('B').get('orders', o.id)!['customer'], cu.id);
  });

  test('three devices: changes relay A -> B -> C without double counting', () {
    late String pid;
    final f = Fleet.create(
      devices: ['A', 'B', 'C'],
      seed: (db) {
        pid = db.insert('products', {'sku': 'P', 'label': 'x', 'price': '1', 'stock': 100}).id;
      },
    );
    f.db('A').update('products', pid, {'stock': 90});
    f.send('A', 'B');
    f.send('B', 'C');
    f.send('A', 'C'); // same change arrives again directly: ignored
    expect(f.db('C').get('products', pid)!['stock'], 90);
    f.db('C').update('products', pid, {'stock': 95});
    f.send('C', 'B');
    f.send('B', 'A');
    expect(f.db('A').get('products', pid)!['stock'], 95);
    // Compaction keeps ids: a late relay is still recognised.
    f.send('A', 'B');
    f.send('A', 'C');
    f.s['A']!.compact();
    final again = f.s['C']!.exportBundle(p.join(f.root.path, 'late'), peerId: 'dev-X');
    f.s['A']!.importBundle(again);
    expect(f.db('A').get('products', pid)!['stock'], 95);
  });

  test('bundles from another database or with unknown schema are refused atomically', () {
    final f = Fleet.create();
    final other = newContainer(name: 'OTHER', device: 'dev-Z');
    createShopSchema(other.db);
    SyncEngine(other).enable();
    other.db.insert('customers', {'name': 'x'});
    final bad = SyncEngine(other).exportBundle(p.join(f.root.path, 'o'), peerId: 'dev-A');
    expect(() => f.s['A']!.importBundle(bad), throwsCode(AnatechErrorCode.sync));

    f.db('B').addColumn('customers', const ColumnDef('email', FieldType.text));
    f.db('B').insert('customers', {'name': 'ok'});
    f.db('B').insert('customers', {'name': 'y', 'email': 'y@x'});
    expect(() => f.send('B', 'A'), throwsCode(AnatechErrorCode.sync));
    expect(f.db('A').count('customers'), 0, reason: 'nothing partially applied');
  });

  test('encrypted bundle and files referenced by fileRef', () async {
    late String docId;
    final f = Fleet.create(
      seed: (db) {
        db.createTable(TableDef('docs', columns: const [ColumnDef('scan', FieldType.fileRef)]));
      },
    );
    final src = File(p.join(f.root.path, 'id.png'))
      ..writeAsBytesSync([0x89, 0x50, 0x4E, 0x47, 9, 9, 9]);
    final mf = await f.c['A']!.files.importFile(src.path);
    docId = f.db('A').insert('docs', {'scan': mf.id}).id;
    final out = f.s['A']!.exportBundle(
      p.join(f.root.path, 'enc'),
      peerId: 'dev-B',
      password: 'pair-123',
    );
    expect(() => f.s['B']!.importBundle(out), throwsCode(AnatechErrorCode.wrongKey));
    final r = f.s['B']!.importBundle(out, password: 'pair-123');
    expect(r.filesReceived, 1);
    final g = f.c['B']!.files.get(mf.id)!;
    expect(File(f.c['B']!.files.absolutePath(g)).readAsBytesSync(), src.readAsBytesSync());
    expect(f.db('B').get('docs', docId)!['scan'], mf.id);
  });

  test('HLC is monotonic and merges remote clocks', () {
    var now = 1000;
    final a = HlcClock('a', now: () => now);
    final t1 = a.tick();
    final t2 = a.tick();
    expect(t2.compareTo(t1), greaterThan(0));
    now = 500; // wall clock went backwards
    expect(a.tick().compareTo(t2), greaterThan(0));
    final b = HlcClock('b', now: () => 10);
    final r = b.receive(Hlc(5000, 3, 'a'));
    expect(r.millis, 5000);
    expect(r.counter, 4);
    expect(
      () => b.receive(Hlc(10 + const Duration(days: 2).inMilliseconds, 0, 'a')),
      throwsCode(AnatechErrorCode.sync),
    );
  });

  test('LAN sync over HTTP, encrypted with pairing code', () async {
    late String pid;
    final f = Fleet.create(
      seed: (db) {
        pid = db.insert('products', {'sku': 'P', 'label': 'x', 'price': '1', 'stock': 10}).id;
      },
    );
    f.db('A').update('products', pid, {'stock': 7});
    f.db('B').update('products', pid, {'stock': 12});
    final server = await LanSyncServer.start(
      f.s['B']!,
      port: 0,
      address: InternetAddress.loopbackIPv4,
    );
    addTearDown(server.stop);
    await expectLater(
      LanSyncClient.sync(f.s['A']!, '127.0.0.1', server.port, 'WRONGCODE0'),
      throwsCode(AnatechErrorCode.wrongKey),
    );
    final r = await LanSyncClient.sync(f.s['A']!, '127.0.0.1', server.port, server.pairingCode);
    expect(r.applied, 1);
    expect(f.db('A').get('products', pid)!['stock'], 9);
    expect(f.db('B').get('products', pid)!['stock'], 9);
  });
}
