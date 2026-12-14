// Headless greedy player used by balance_sim_test.dart (CLAUDE.md 11, M9). Pure Dart.
//
// Each decision it buys the upgrade with the best extra-income-per-dollar on any chip,
// saves for the next socket once jobs are done and the income target is met, picks the
// pay/job-speed side of job choices, keeps research slots busy and spends gems on slots.

import 'dart:math' as math;

import '../balance.dart';
import '../economy/bulk.dart';
import '../economy/actions.dart';
import '../economy/costs.dart';
import '../models/contract.dart';
import '../models/game_state.dart';
import '../models/research.dart';
import '../models/upgrade.dart';
import 'perks.dart';
import 'pipeline.dart';
import 'simulator.dart';

class BotMilestone {
  BotMilestone(this.label, this.seconds, this.cash, this.incomePerMin);
  final String label;
  final double seconds;
  final double cash;
  final double incomePerMin;

  @override
  String toString() {
    final h = seconds / 3600;
    return '${label.padRight(14)} ${h.toStringAsFixed(2).padLeft(7)} h'
        '  income/min ${incomePerMin.toStringAsExponential(2)}';
  }
}

class GreedyBot {
  GreedyBot(this.s);

  final GameState s;
  double t = 0;
  int bought = 0;
  double lastBuyAt = 0;
  double longestStall = 0;
  final milestones = <BotMilestone>[];

  /// Steady-state income/s of one chip at its current levels (queue ignored).
  static double chipIncome(GameState s, int i, JobPerks perks) {
    final c = s.chips[i];
    if (!c.unlocked) return 0;
    final probe = Pipeline.capacity(c, s, throttled: false);
    final cap = Pipeline.capacity(c, s, throttled: probe.temp >= probe.tempLimit);
    final served = math.min(cap.admitted, cap.serviceReq);
    return served * cap.tokPerReq * Simulator.billingPerTok(s, i, perks);
  }

  double incomePerMin() {
    final perks = JobPerks.of(s);
    var sum = 0.0;
    for (var i = 0; i < s.chips.length; i++) {
      sum += chipIncome(s, i, perks);
    }
    return sum * 60;
  }

  void _mark(String label) {
    milestones.add(BotMilestone(label, t, s.cash, incomePerMin()));
  }

  /// Best purchase by income gain per dollar: one upgrade, or a pair where the second
  /// one removes the limit the first would hit (cores + fan, cores + uplink, ...).
  /// Returns the buys in order and their total cost, or null if nothing adds income.
  (List<(int, int, UpgradeId)>, double)? _best(JobPerks perks) {
    (List<(int, int, UpgradeId)>, double)? best;
    var bestScore = 0.0;
    const enablers = [
      UpgradeId.fan,
      UpgradeId.psu,
      UpgradeId.uplink,
      UpgradeId.memory,
      UpgradeId.nic,
      UpgradeId.netSwitch,
      UpgradeId.chiller,
      UpgradeId.solar,
      UpgradeId.battery,
    ];
    for (var i = 0; i < s.chips.length; i++) {
      final c = s.chips[i];
      if (!c.unlocked) continue;
      final base = chipIncome(s, i, perks);
      final singles = <(int, int, UpgradeId, double)>[];
      final keepSel = c.selectedCluster;
      for (final id in UpgradeId.values) {
        final clusterScoped = Upgrades.def(id).scope == UpgradeScope.cluster;
        for (var k = 0; k < (clusterScoped ? c.clusters.length : 1); k++) {
          final cl = clusterScoped ? k : keepSel;
          c.selectedCluster = cl;
          if (!Costs.isAvailable(c, id)) continue;
          singles.add((i, cl, id, Costs.upgradeCost(c, id, s.research)));
        }
      }
      c.selectedCluster = keepSel;
      void consider(List<(int, int, UpgradeId)> buys, double cost) {
        final gain = _incomeAfter(i, buys, perks) - base;
        if (gain <= 0) return;
        final score = gain / cost;
        if (score > bestScore * 1.0000001) {
          bestScore = score;
          best = (buys, cost);
        }
      }
      for (final (ci, cl, id, cost) in singles) {
        consider([(ci, cl, id)], cost);
        // A single fan or PSU level may not lift a throttle or brownout: try a batch.
        if (enablers.contains(id)) {
          for (final n in const [5, 20]) {
            c.selectedCluster = cl;
            final q = Bulk.quote(s, ci, id, BuyMode.count(n));
            c.selectedCluster = keepSel;
            if (q.levels == n) consider([for (var k = 0; k < n; k++) (ci, cl, id)], q.price);
          }
        }
      }
      for (final (ci, cl, id, cost) in singles) {
        for (final (_, cl2, id2, cost2) in singles) {
          if (id2 == id || !enablers.contains(id2)) continue;
          if ((id2 == UpgradeId.memory || id2 == UpgradeId.nic) && cl2 != cl && id != UpgradeId.netSwitch) continue;
          consider([(ci, cl, id), (ci, cl2, id2)], cost + cost2);
        }
      }
    }
    return best;
  }

  /// Chip [i] income after buying [buys] on a copy of the state.
  double _incomeAfter(int i, List<(int, int, UpgradeId)> buys, JobPerks perks) {
    final copy = s.copy()..cash = double.infinity;
    for (final (chip, cl, id) in buys) {
      Actions.selectCluster(copy, chip, cl);
      Actions.buyUpgrade(copy, chip, id);
    }
    return chipIncome(copy, i, perks);
  }

  bool _savingForSocket(double incomeMin) {
    final next = Actions.nextChip(s);
    if (next == null || next == 0) return false;
    final prev = s.chips[next - 1];
    return prev.jobsDone && incomeMin >= s.chips[next].spec.unlockIncomePerMin;
  }

  void _decide() {
    final incomeMin = incomePerMin();

    // Jobs: prefer pay, then job speed, else the left option.
    for (var i = 0; i < s.chips.length; i++) {
      final c = s.chips[i];
      if (!c.unlocked || c.jobsDone) continue;
      final step = Jobs.path(c.node)[c.contractIndex];
      if (step.isChoice && c.jobChoices[c.contractIndex] == null) {
        int pick = 0;
        for (final pref in [PerkType.pay, PerkType.jobSpeed, PerkType.buildTime]) {
          final j = step.options.indexWhere((o) => o.perk == pref);
          if (j >= 0) {
            pick = j;
            break;
          }
        }
        Actions.chooseJob(s, i, c.contractIndex, pick);
      }
    }

    // Build the next chip as soon as allowed.
    if (Actions.startBuild(s, incomeMin)) _mark('build ${s.chips[s.building!.chip].node.label}');

    // Gems → research slots; research → cheapest useful one.
    while (Actions.unlockResearchSlot(s)) {}
    const useful = [
      ResearchId.tokenPricing,
      ResearchId.promptCache,
      ResearchId.jobPipeline,
      ResearchId.kernelFusion,
      ResearchId.quantization,
      ResearchId.computeDiscount,
      ResearchId.admissionControl,
      ResearchId.ingressDiscount,
      ResearchId.heatsinkDesign,
      ResearchId.undervolting,
      ResearchId.thermalDiscount,
      ResearchId.researchSpeed,
    ];
    final saving = _savingForSocket(incomeMin);
    while (s.research.active.length < s.research.slots) {
      final options = [
        for (final id in useful)
          if (!s.research.active.any((a) => a.id == id) && s.research.level(id) < Balance.researchMaxLevel) id,
      ]..sort((a, b) => Costs.researchCost(s.research, a).compareTo(Costs.researchCost(s.research, b)));
      if (options.isEmpty) break;
      final price = Costs.researchCost(s.research, options.first);
      // Research only with spare money: at most 25% of cash.
      if (saving || price > s.cash * 0.25 || !Actions.startResearch(s, options.first)) break;
    }

    // Upgrades.
    if (saving) return;
    for (var n = 0; n < 50; n++) {
      final b = _best(JobPerks.of(s));
      if (b == null) return;
      final (buys, cost) = b;
      if (s.cash < cost) return;
      for (final (chip, cluster, id) in buys) {
        Actions.selectCluster(s, chip, cluster);
        if (!Actions.buyUpgrade(s, chip, id)) return;
        bought++;
      }
      longestStall = math.max(longestStall, t - lastBuyAt);
      lastBuyAt = t;
    }
  }

  /// Run until [untilSeconds] or until [stopAtChip] is built. [active] says whether the
  /// player is looking at time t (decisions only happen then; the sim always runs).
  void run({
    required double untilSeconds,
    int? stopAtChip,
    bool Function(GameState s)? stopWhen,
    bool Function(double t)? active,
    double decideEvery = 5,
    double dt = 1,
  }) {
    var nextDecision = 0.0;
    final built = [for (final c in s.chips) c.unlocked];
    final jobsMarked = [for (final c in s.chips) c.jobsDone];
    while (t < untilSeconds) {
      final isActive = active?.call(t) ?? true;
      if (isActive && t >= nextDecision) {
        _decide();
        nextDecision = t + decideEvery;
      }
      if (stopWhen != null && stopWhen(s)) return;
      final step = isActive ? dt : 60.0;
      Simulator.step(s, step);
      t += step;
      for (var i = 0; i < s.chips.length; i++) {
        if (!built[i] && s.chips[i].unlocked) {
          built[i] = true;
          _mark('${s.chips[i].node.label} ready');
          if (stopAtChip == i) return;
        }
        if (!jobsMarked[i] && s.chips[i].jobsDone) {
          jobsMarked[i] = true;
          _mark('${s.chips[i].node.label} jobs');
        }
      }
    }
  }
}
