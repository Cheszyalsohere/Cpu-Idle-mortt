// User traffic pattern (CLAUDE.md 6.1, reworked): users follow the rig, not the jobs.
// Waves plus sudden bursts, rarely quiet. A pure function of the sim clock, so online
// ticks and the offline catch-up see the same traffic. Pure Dart.

import 'dart:math' as math;

import '../balance.dart';

abstract final class Traffic {
  /// Demand multiplier at sim time [t] (seconds) for chip [seed]. Mean ≈ 1.
  static double mult(double t, int seed) {
    final ph = seed * 1.7;
    // Slow swell and a quicker ripple: about 0.72..1.28.
    final wave = 1 +
        Balance.trafficWave * math.sin(2 * math.pi * t / Balance.trafficWavePeriod + ph) +
        Balance.trafficRipple * math.sin(2 * math.pi * t / Balance.trafficRipplePeriod + 2.3 * ph);
    // Each window may carry a burst (hits at once, fades over ~10 s) or, rarely, a lull.
    final w = (t / Balance.trafficWindow).floor();
    final p = (t - w * Balance.trafficWindow) / Balance.trafficWindow; // 0..1 in the window
    final h = _hash(w, seed);
    var extra = 1.0;
    if (h < Balance.trafficBurstChance) {
      final peak = Balance.trafficBurstMin + (Balance.trafficBurstMax - Balance.trafficBurstMin) * _hash(w, seed + 977);
      extra = 1 + (peak - 1) * math.exp(-p * Balance.trafficBurstDecay);
    } else if (h > 1 - Balance.trafficLullChance) {
      extra = Balance.trafficLull;
    }
    return math.max(0.3, wave * extra);
  }

  /// Burst right now? (for the rig: users bar flashes)
  static bool bursting(double t, int seed) {
    final w = (t / Balance.trafficWindow).floor();
    final p = (t - w * Balance.trafficWindow) / Balance.trafficWindow;
    return _hash(w, seed) < Balance.trafficBurstChance && p < 0.35;
  }

  /// Deterministic 0..1 from a window index and a seed.
  static double _hash(int a, int b) {
    var x = (a * 374761393 + b * 668265263) & 0x7fffffff;
    x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff;
    x = x ^ (x >> 16);
    return (x & 0xffffff) / 0x1000000;
  }
}
