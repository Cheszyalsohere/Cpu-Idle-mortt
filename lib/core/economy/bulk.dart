import '../models/game_state.dart';
import '../models/upgrade.dart';
import 'actions.dart';
import 'costs.dart';

/// How many levels one tap on a buy button buys.
class BuyMode {
  const BuyMode.count(this.count) : target = null;
  const BuyMode.max() : count = -1, target = null;
  const BuyMode.target(int lv) : target = lv, count = null;

  /// Levels per tap; -1 = as many as the cash allows.
  final int? count;

  /// Raise every upgrade up to this level.
  final int? target;

  bool get isMax => count == -1;

  static const presets = [BuyMode.count(1), BuyMode.count(10), BuyMode.count(25), BuyMode.max()];

  String get label => target != null ? 'LV $target' : (isMax ? 'MAX' : '×$count');

  @override
  bool operator ==(Object other) => other is BuyMode && other.count == count && other.target == target;

  @override
  int get hashCode => Object.hash(count, target);
}

class BulkQuote {
  const BulkQuote(this.levels, this.price);

  /// Levels the tap would buy (0 = nothing to buy, e.g. target reached or maxed).
  final int levels;

  /// Total price of those levels.
  final double price;
}

abstract final class Bulk {
  /// Research level a Lab tap aims for from level [lv] (×n = n levels, MAX = 50).
  static int researchTarget(int lv, int maxLv, BuyMode mode) {
    if (mode.target != null) return mode.target!.clamp(0, maxLv);
    if (mode.isMax) return maxLv;
    return (lv + mode.count!).clamp(0, maxLv);
  }

  /// Safety cap on levels per tap.
  static const maxLevelsPerTap = 1000;

  /// Levels [mode] asks for on this upgrade (before cash).
  static int wanted(GameState s, int chip, UpgradeId id, BuyMode mode) {
    if (mode.target != null) {
      final lv = Costs.level(s.chips[chip], id);
      return (mode.target! - lv).clamp(0, maxLevelsPerTap);
    }
    return mode.isMax ? maxLevelsPerTap : mode.count!;
  }

  /// What one tap would buy. For MAX it is the levels the cash covers (at least 1
  /// so the card can show the next price); for a fixed count or target the full amount.
  static BulkQuote quote(GameState s, int chip, UpgradeId id, BuyMode mode) {
    final want = wanted(s, chip, id, mode);
    if (want == 0) return const BulkQuote(0, 0);
    final copy = s.copy()..cash = double.infinity;
    var total = 0.0;
    var n = 0;
    while (n < want) {
      final c = copy.chips[chip];
      if (!Costs.isAvailable(c, id)) break;
      final p = Costs.upgradeCost(c, id, copy.research);
      if (mode.isMax && n > 0 && total + p > s.cash) break;
      total += p;
      Actions.buyUpgrade(copy, chip, id);
      n++;
    }
    return BulkQuote(n, total);
  }

  /// Buy what [quote] promised, all or nothing. Returns the levels bought.
  static int buy(GameState s, int chip, UpgradeId id, BuyMode mode) {
    final q = quote(s, chip, id, mode);
    if (q.levels == 0 || s.cash < q.price) return 0;
    for (var i = 0; i < q.levels; i++) {
      if (!Actions.buyUpgrade(s, chip, id)) return i;
    }
    return q.levels;
  }
}
