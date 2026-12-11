// Free shop (CLAUDE.md 8.6): everything is free, unlimited, no cooldown. Pure Dart.

import 'dart:math' as math;

import '../balance.dart';
import '../models/game_state.dart';

abstract final class Shop {
  /// Money pack [i]: total income/s × seconds, with a minimum.
  static double moneyPackValue(int i, double totalIncomePerSec) =>
      math.max(Balance.shopMoneyMin[i], totalIncomePerSec * Balance.shopMoneySeconds[i]);

  static double claimMoney(GameState s, int i, double totalIncomePerSec) {
    final v = moneyPackValue(i, totalIncomePerSec);
    s.cash += v;
    return v;
  }

  static int claimGems(GameState s, int i) {
    final g = Balance.shopGemPacks[i];
    s.gems += g;
    return g;
  }

  /// Fill all three boosts to the 60 minute cap.
  static void fillBoosts(GameState s) {
    for (final t in BoostType.values) {
      s.boostRemaining[t] = Balance.boostMaxSeconds;
    }
  }
}
