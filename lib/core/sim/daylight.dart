// Data Hall clock helpers (CLAUDE.md 6.18): sun and outside temperature by local hour. Pure Dart.

import 'dart:math' as math;

abstract final class Daylight {
  /// Local hour of day (0..24, fractional) for a sim clock in ms since epoch.
  static double hour(double ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms.floor());
    return d.hour + d.minute / 60 + d.second / 3600;
  }

  /// Solar output factor 0..1: sin(π·(h−6)/12), zero outside 06:00–18:00.
  static double sun(double h) => math.max(0, math.sin(math.pi * (h - 6) / 12));

  /// Outside air °C: 26 + 8·sin(π·(h−9)/12), hottest mid-afternoon.
  static double outsideTemp(double h) => 26 + 8 * math.sin(math.pi * (h - 9) / 12);
}
