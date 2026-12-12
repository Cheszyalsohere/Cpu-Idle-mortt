// Stress Test sandbox (CLAUDE.md 6.17): a separate GameState stepped with the same
// Simulator.step, plus daily picks and rewards. Pure Dart.

import 'dart:math' as math;

import '../balance.dart';
import '../models/game_state.dart';
import '../models/stress.dart';
import '../models/upgrade.dart';
import '../sim/pipeline.dart';
import '../sim/simulator.dart';
import 'actions.dart';
import 'costs.dart';

class StressResult {
  const StressResult({required this.won, required this.stars, required this.budgetLeft, required this.reason});
  final bool won;
  final int stars;

  /// Share of the budget left (0..1).
  final double budgetLeft;
  final String reason;
}

/// One play of a scenario. Call [step] with real seconds.
class StressRun {
  StressRun(this.scenario) : s = GameState.newGame() {
    chip = scenario.node.index;
    for (final c in s.chips) {
      c.unlocked = false;
    }
    s.chips[chip] = scenario.buildChip();
    s.activeChip = chip;
    s.cash = scenario.budget;
    final raw = Pipeline.demand(s.chips[chip]);
    _baseMult = scenario.demand > 0 && raw > 0 ? scenario.demand / raw : 1;
    s.chips[chip].demandMult = _baseMult;
    last = Simulator.step(s, 0.001).forChip(chip);
  }

  final StressScenario scenario;

  /// The sandbox state. Never the player's rig.
  final GameState s;
  late final int chip;
  late final double _baseMult;

  /// Real seconds played.
  double t = 0;
  bool paused = false;
  StressResult? result;
  ChipSnapshot? last;

  double held = 0;
  double clean = 0;
  double demandTotal = 0;
  double rejectedTotal = 0;
  bool everThrottled = false;

  bool get done => result != null;
  double get remaining => math.max(0, scenario.seconds - t);
  double get budgetLeft => (s.cash / scenario.budget).clamp(0.0, 1.0);

  /// Share of all requests rejected so far.
  double get rejectShare => demandTotal <= 0 ? 0 : rejectedTotal / demandTotal;

  /// Current value toward the target (req/s, tok/s, or reject share).
  double get progressValue => switch (scenario.target.kind) {
        StressTargetKind.serveReq => last?.servedReq ?? 0,
        StressTargetKind.serveTok => last?.servedTok ?? 0,
        StressTargetKind.rejectBelow => rejectShare,
      };

  bool isLocked(UpgradeId id) => scenario.locked.contains(id);

  bool canBuy(UpgradeId id) {
    final c = s.chips[chip];
    return !done && !isLocked(id) && Costs.isAvailable(c, id) && Costs.upgradeCost(c, id, s.research) <= s.cash;
  }

  bool buy(UpgradeId id) {
    if (!canBuy(id)) return false;
    final ok = Actions.buyUpgrade(s, chip, id);
    if (ok) last = Simulator.step(s, 0.001).forChip(chip);
    return ok;
  }

  void selectCluster(int i) => Actions.selectCluster(s, chip, i);

  void step(double realDt) {
    if (done || paused || realDt <= 0) return;
    final c = s.chips[chip];
    c.demandMult = _baseMult * (scenario.surge?.multAt(t) ?? 1);
    final cash = s.cash;
    final snap = Simulator.step(s, realDt * Balance.stressSimSpeed).forChip(chip)!;
    s.cash = cash; // income does not refill the budget
    c.contractProgress = 0; // jobs never finish in the sandbox
    last = snap;
    t += realDt;

    final demand = snap.capacity.demand;
    demandTotal += demand * realDt;
    rejectedTotal += snap.rejected * realDt;
    clean = snap.rejected <= demand * Balance.stressCleanShare ? clean + realDt : 0;
    if (snap.throttled) everThrottled = true;

    final target = scenario.target;
    if (target.noThrottle && snap.throttled) {
      _end(false, 'Chip throttle. Target gagal.');
      return;
    }
    final met = switch (target.kind) {
      StressTargetKind.serveReq => snap.servedReq >= target.value - 1e-9,
      StressTargetKind.serveTok => snap.servedTok >= target.value - 1e-9,
      StressTargetKind.rejectBelow => false,
    };
    held = met ? held + realDt : 0;
    if (held >= Balance.stressHoldSeconds - 1e-9) {
      _end(true, 'Target tercapai.');
      return;
    }
    if (t >= scenario.seconds - 1e-9) {
      if (target.kind == StressTargetKind.rejectBelow && rejectShare < target.value) {
        _end(true, 'Lonjakan ketahan.');
      } else {
        _end(false, 'Waktu habis.');
      }
    }
  }

  void _end(bool won, String reason) {
    var stars = 0;
    if (won) {
      stars = 1;
      if (budgetLeft >= Balance.stressBudgetStar - 1e-9) stars++;
      if (stars == 2 && clean >= Balance.stressHoldSeconds - 1e-9) stars++;
    }
    result = StressResult(won: won, stars: stars, budgetLeft: budgetLeft, reason: reason);
  }
}

/// What a finished run paid.
class StressReward {
  const StressReward(this.gems, this.parameters, {this.newBest = false});
  final int gems;
  final double parameters;
  final bool newBest;
}

abstract final class StressRules {
  /// Local date as yyyymmdd.
  static int day(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  /// Today's three scenarios: one per difficulty, picked from a seed of the date.
  static List<StressScenario> daily(List<StressScenario> all, int day) => [
        for (final d in StressDifficulty.values)
          if (all.where((s) => s.difficulty == d).toList() case final pool when pool.isNotEmpty)
            pool[math.Random(day * 7 + d.index).nextInt(pool.length)],
      ];

  /// Scenarios won before that are not in today's set (replay without gems).
  static List<StressScenario> unlocked(GameState s, List<StressScenario> all, List<StressScenario> today) => [
        for (final sc in all)
          if ((s.stress.best[sc.id] ?? 0) > 0 && !today.any((d) => d.id == sc.id)) sc,
      ];

  static int gems(StressDifficulty d) => Balance.stressGems[d.index];

  /// Apply a finished run to the player's state. Gems once per scenario per day (daily set only);
  /// +1 P the first time a hard scenario gets 3 stars.
  static StressReward apply(GameState s, StressScenario sc, StressResult r, {required int day, required bool daily}) {
    if (!r.won) return const StressReward(0, 0);
    final st = s.stress;
    final newBest = r.stars > (st.best[sc.id] ?? 0);
    if (newBest) st.best[sc.id] = r.stars;
    var gems = 0;
    if (daily && st.rewardDay[sc.id] != day) {
      gems = StressRules.gems(sc.difficulty);
      st.rewardDay[sc.id] = day;
      s.gems += gems;
    }
    var p = 0.0;
    if (sc.difficulty == StressDifficulty.hard && r.stars >= 3 && st.pGiven.add(sc.id)) {
      p = Balance.stressHardStarP;
      s.prestige.parameters += p;
    }
    return StressReward(gems, p, newBest: newBest);
  }
}
