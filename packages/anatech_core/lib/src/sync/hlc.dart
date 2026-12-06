import '../errors.dart';

/// Hybrid Logical Clock (Kulkarni et al.).
///
/// Produces timestamps that are monotonic per device, close to wall time,
/// and causally consistent across devices once remote timestamps are
/// observed with [receive]. Serialized form sorts lexicographically:
/// `<millis:15 digits>-<counter:5 digits>-<deviceId>`.
class Hlc implements Comparable<Hlc> {
  const Hlc(this.millis, this.counter, this.node);

  final int millis;
  final int counter;
  final String node;

  static const zero = Hlc(0, 0, '');

  /// Maximum tolerated drift of a remote clock ahead of ours.
  static const maxDrift = Duration(hours: 24);

  factory Hlc.parse(String s) {
    final a = s.indexOf('-');
    final b = s.indexOf('-', a + 1);
    if (a < 0 || b < 0) {
      throw AnatechException(AnatechErrorCode.sync, 'Invalid HLC "$s"');
    }
    return Hlc(int.parse(s.substring(0, a)), int.parse(s.substring(a + 1, b)), s.substring(b + 1));
  }

  @override
  String toString() =>
      '${millis.toString().padLeft(15, '0')}-${counter.toString().padLeft(5, '0')}-$node';

  @override
  int compareTo(Hlc other) {
    final o = other;
    if (millis != o.millis) return millis.compareTo(o.millis);
    if (counter != o.counter) return counter.compareTo(o.counter);
    return node.compareTo(o.node);
  }

  @override
  bool operator ==(Object other) => other is Hlc && compareTo(other) == 0;
  @override
  int get hashCode => Object.hash(millis, counter, node);
}

class HlcClock {
  HlcClock(this.node, {int Function()? now, Hlc? last})
    : _now = now ?? (() => DateTime.now().toUtc().millisecondsSinceEpoch),
      _last = last ?? Hlc(0, 0, node);

  final String node;
  final int Function() _now;
  Hlc _last;

  Hlc get last => _last;

  /// Timestamp for a local event.
  Hlc tick() {
    final wall = _now();
    if (wall > _last.millis) {
      _last = Hlc(wall, 0, node);
    } else {
      _last = Hlc(_last.millis, _last.counter + 1, node);
    }
    return _last;
  }

  /// Merges a remote timestamp; returns the new local timestamp.
  Hlc receive(Hlc remote) {
    final wall = _now();
    if (remote.millis - wall > Hlc.maxDrift.inMilliseconds) {
      throw AnatechException(
        AnatechErrorCode.sync,
        'Remote clock is too far in the future (${remote.millis - wall} ms)',
        details: {'remote': remote.toString()},
      );
    }
    final m = [wall, _last.millis, remote.millis].reduce((a, b) => a > b ? a : b);
    int c;
    if (m == _last.millis && m == remote.millis) {
      c = (_last.counter > remote.counter ? _last.counter : remote.counter) + 1;
    } else if (m == _last.millis) {
      c = _last.counter + 1;
    } else if (m == remote.millis) {
      c = remote.counter + 1;
    } else {
      c = 0;
    }
    _last = Hlc(m, c, node);
    return _last;
  }
}
