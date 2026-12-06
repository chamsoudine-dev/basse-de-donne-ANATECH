import 'dart:math';

import 'package:uuid/uuid.dart';

const _uuid = Uuid();
final _rng = Random.secure();
final _hex = [for (var i = 0; i < 256; i++) i.toRadixString(16).padLeft(2, '0')];

int _lastMs = 0;
int _counter = 0;

/// New time-ordered UUID (RFC 9562 version 7) that is strictly increasing
/// within this isolate, even for ids generated in the same millisecond
/// (12-bit counter in `rand_a`, method 1 of RFC 9562 section 6.2) or after
/// the system clock went backwards. Records created in a row therefore keep
/// their insertion order when sorted by id. The 62 low bits stay random, so
/// ids remain unique across devices without coordination.
String newId() {
  var ms = DateTime.now().millisecondsSinceEpoch;
  if (ms <= _lastMs) {
    ms = _lastMs;
    _counter++;
    if (_counter > 0xFFF) {
      ms = ++_lastMs; // counter exhausted: borrow the next millisecond
      _counter = _rng.nextInt(0x800);
    }
  } else {
    _counter = _rng.nextInt(0x800); // leaves room for >= 2048 ids per ms
  }
  _lastMs = ms;
  final b = List<int>.filled(16, 0);
  for (var i = 0; i < 6; i++) {
    b[i] = (ms >> (8 * (5 - i))) & 0xff;
  }
  b[6] = 0x70 | (_counter >> 8);
  b[7] = _counter & 0xff;
  b[8] = 0x80 | _rng.nextInt(0x40);
  final r1 = _rng.nextInt(1 << 32), r2 = _rng.nextInt(1 << 24);
  for (var i = 0; i < 4; i++) {
    b[9 + i] = (r1 >> (8 * i)) & 0xff;
  }
  for (var i = 0; i < 3; i++) {
    b[13 + i] = (r2 >> (8 * i)) & 0xff;
  }
  final sb = StringBuffer();
  for (var i = 0; i < 16; i++) {
    if (i == 4 || i == 6 || i == 8 || i == 10) sb.write('-');
    sb.write(_hex[b[i]]);
  }
  return sb.toString();
}

/// New random UUID (v4), for secrets-free identifiers (devices, containers).
String newRandomId() => _uuid.v4();
