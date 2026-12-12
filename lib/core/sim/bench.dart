// Bench score (CLAUDE.md 6.13): best tokens served in one online minute. Pure Dart.

import 'dart:math' as math;

import '../balance.dart';
import '../economy/cards.dart';
import '../economy/prestige.dart';
import '../models/game_state.dart';
import '../models/research.dart';
import 'simulator.dart';

abstract final class Bench {
  static double labPricingMult(GameState s) => 1 + s.research.effect(ResearchId.tokenPricing);

  static double mult(GameState s) => labPricingMult(s) * Cards.modelCardMult(s) * Cards.collectionMult(s) * Prestige.incomeMult(s);

  static double value(GameState s) => score(s.bestMinuteTok, s);

  static double score(double minuteTok, GameState s) =>
      Balance.benchScale * math.sqrt(math.max(0, minuteTok) * mult(s));
}

/// Counts tokens of the current online minute. Not saved: Bench only counts minutes
/// the app was open.
class BenchTracker {
  double tok = 0;
  double seconds = 0;
  final _perChip = <int, double>{};

  /// Adds one tick; at the end of each minute updates the record. Returns true on a new record.
  bool add(GameState s, SimSnapshot snap, double dt, int nowMs) {
    for (final c in snap.chips) {
      final t = c.servedTok * dt;
      tok += t;
      _perChip[c.chip] = (_perChip[c.chip] ?? 0) + t;
    }
    seconds += dt;
    if (seconds < Balance.benchWindowSeconds) return false;
    var record = false;
    if (tok > s.bestMinuteTok) {
      s.bestMinuteTok = tok;
      s.bestMinuteAtMs = nowMs;
      s.bestMinuteChip =
          _perChip.entries.fold<MapEntry<int, double>?>(null, (a, e) => a == null || e.value > a.value ? e : a)?.key ??
          0;
      record = true;
    }
    reset();
    return record;
  }

  void reset() {
    tok = 0;
    seconds = 0;
    _perChip.clear();
  }
}
