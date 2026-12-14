// Model release (prestige), CLAUDE.md 6.16: Parameters, reset/keep, permanent upgrades. Pure Dart.

import 'unlimited.dart';
import 'dart:math' as math;

import '../balance.dart';
import '../models/chip_state.dart';
import '../models/cluster_state.dart';
import '../models/game_state.dart';
import '../models/prestige.dart';
import '../models/upgrade.dart';
import '../sim/simulator.dart';
import '../sim/status.dart';
import 'actions.dart';
import 'cards.dart';
import 'costs.dart';

abstract final class Prestige {
  static PrestigeSpec spec(PrestigeId id) => Balance.prestige[id.name]!;

  static int level(GameState s, PrestigeId id) => s.prestige.level(id);

  static bool maxed(GameState s, PrestigeId id) {
    final m = spec(id).maxLevel;
    return m != null && level(s, id) >= m;
  }

  static double cost(GameState s, PrestigeId id) =>
      (spec(id).cost0 * math.pow(spec(id).growth, level(s, id))).ceilToDouble();

  static bool canBuy(GameState s, PrestigeId id) => !maxed(s, id) && s.prestige.parameters >= cost(s, id);

  static bool buy(GameState s, PrestigeId id) {
    if (!canBuy(s, id)) return false;
    s.prestige.parameters -= cost(s, id);
    s.prestige.levels[id] = level(s, id) + 1;
    return true;
  }

  // --- effects ---

  static double incomeMult(GameState s) => 1 + Balance.modelScalePerLevel * level(s, PrestigeId.modelScale);

  static double startCash(GameState s) {
    final lv = level(s, PrestigeId.seedFunding);
    return lv <= 0 ? Balance.startCash : Balance.seedFundingBase * math.pow(10, lv - 1).toDouble() * 10;
  }

  static double buildTimeMult(GameState s) =>
      (1 - Balance.fastFabPerLevel * level(s, PrestigeId.fastFab)).clamp(0.5, 1.0);

  static double jobSpeedMult(GameState s) => 1 + Balance.jobBoostPerLevel * level(s, PrestigeId.jobBoost);

  static double offlineCapSeconds(GameState s) => math.min(
        s.research.offlineCapSeconds + Balance.longContextSeconds * level(s, PrestigeId.longContext),
        Balance.offlineMaxCapSeconds,
      );

  static int startClusters(GameState s) => level(s, PrestigeId.headStart) > 0 ? Balance.headStartClusters : 1;

  static bool autoUnlocked(GameState s) => level(s, PrestigeId.autoTuner) > 0;

  /// A new chip as it starts (6.5), with headStart applied.
  static ChipState freshChip(GameState s, NodeType n, {bool unlocked = false}) => ChipState(
        node: n,
        unlocked: unlocked,
        clusters: [for (var i = 0; i < startClusters(s); i++) ClusterState()],
      );

  // --- release ---

  static double releaseMin(GameState s) =>
      Balance.releaseMinBase * math.pow(Balance.releaseMinGrowth, s.prestige.modelVersion - 1);

  /// 3nm has been built in this run.
  static bool reached3nm(GameState s) => s.chips.length > 2 && s.chips[2].unlocked;

  static double pGain(GameState s) => math.max(
        0,
        (math.sqrt(s.prestige.runEarned / Balance.pDivisor)).floorToDouble() - s.prestige.pEarnedThisVersion,
      );

  static bool canRelease(GameState s) =>
      reached3nm(s) && s.prestige.runEarned >= releaseMin(s) && pGain(s) >= 1;

  /// Releases the model: grants P and resets the rig. Returns the P gained (0 if not allowed).
  static double release(GameState s) {
    if (!canRelease(s)) return 0;
    final gain = pGain(s);
    final p = s.prestige
      ..parameters += gain
      ..modelVersion += 1
      ..pEarnedThisVersion = 0
      ..runEarned = 0;
    for (var i = 0; i < s.chips.length; i++) {
      s.chips[i] = freshChip(s, s.chips[i].node, unlocked: i == 0);
    }
    s
      ..activeChip = 0
      ..building = null
      ..cash = startCash(s);
    Unlimited.cancel(s);
    // Crew on chips that are locked again goes back to the pool; AUTO refills.
    for (var i = 1; i < s.collection.chipCrew.length; i++) {
      s.collection.chipCrew[i].clear();
    }
    Cards.autoAssign(s);
    assert(p.modelVersion >= 2);
    return gain;
  }

  // --- auto-upgrade (autoTuner) ---

  /// Buys the cheapest affordable fix for each built chip's bottleneck. Returns how many were bought.
  static int autoUpgrade(GameState s, SimSnapshot snap) {
    if (!autoUnlocked(s) || !s.prestige.autoUpgrade) return 0;
    var bought = 0;
    for (var i = 0; i < s.chips.length; i++) {
      final c = s.chips[i];
      final cs = snap.forChip(i);
      if (!c.unlocked || cs == null) continue;
      UpgradeId? best;
      var bestCost = double.infinity;
      final st = Status.of(cs);
      final fx = Status.fixesFor(st, c);
      // On a rack only the tighter of NIC and Switch helps.
      for (final id in st == RigStatus.network ? fx.take(1) : fx) {
        if (!Costs.isAvailable(c, id)) continue;
        final price = Costs.upgradeCost(c, id, s.research);
        if (price <= s.cash && price < bestCost) {
          best = id;
          bestCost = price;
        }
      }
      if (best != null && Actions.buyUpgrade(s, i, best)) bought++;
    }
    return bought;
  }
}
