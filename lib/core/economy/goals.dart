// Small sequential goals with gem rewards (CLAUDE.md 4 "Goal", 8.1 goal strip). Pure Dart.

import 'dart:math' as math;

import '../balance.dart';
import '../models/game_state.dart';
import '../models/upgrade.dart';
import '../sim/simulator.dart';
import 'format.dart';

enum GoalKind { buyUpgrade, buyAny, finishJobs, startResearch, incomePerMin, chipsBuilt }

class GoalDef {
  const GoalDef(this.kind, this.target, {this.upgrade});
  final GoalKind kind;
  final double target;
  final UpgradeId? upgrade;

  /// Income and chip goals read the current value; the others count events.
  bool get isLevel => kind == GoalKind.incomePerMin || kind == GoalKind.chipsBuilt;
}

abstract final class Goals {
  static const _script = <GoalDef>[
    GoalDef(GoalKind.buyUpgrade, 2, upgrade: UpgradeId.cores),
    GoalDef(GoalKind.buyUpgrade, 2, upgrade: UpgradeId.clock),
    GoalDef(GoalKind.finishJobs, 1),
    GoalDef(GoalKind.buyUpgrade, 1, upgrade: UpgradeId.uplink),
    GoalDef(GoalKind.buyUpgrade, 1, upgrade: UpgradeId.fan),
    GoalDef(GoalKind.incomePerMin, 30),
    GoalDef(GoalKind.buyUpgrade, 1, upgrade: UpgradeId.clusterSlot),
    GoalDef(GoalKind.buyAny, 10),
    GoalDef(GoalKind.finishJobs, 2),
    GoalDef(GoalKind.buyUpgrade, 2, upgrade: UpgradeId.psu),
    GoalDef(GoalKind.buyUpgrade, 3, upgrade: UpgradeId.memory),
    GoalDef(GoalKind.incomePerMin, 200),
    GoalDef(GoalKind.startResearch, 1),
    GoalDef(GoalKind.buyUpgrade, 2, upgrade: UpgradeId.uplink),
    GoalDef(GoalKind.finishJobs, 3),
    GoalDef(GoalKind.incomePerMin, 2000),
    GoalDef(GoalKind.chipsBuilt, 2),
  ];

  /// Goal number [i] (0-based). After the script, an endless generated loop.
  static GoalDef at(int i) {
    if (i < _script.length) return _script[i];
    final k = i - _script.length;
    final round = k ~/ 4;
    return switch (k % 4) {
      0 => GoalDef(GoalKind.buyAny, 15 + 5.0 * round),
      1 => const GoalDef(GoalKind.finishJobs, 2),
      2 => GoalDef(GoalKind.startResearch, 1 + (round ~/ 2).toDouble()),
      _ => GoalDef(GoalKind.incomePerMin, 6000 * math.pow(3.0, round).toDouble()),
    };
  }

  static int gems(int i) => math.min(Balance.goalMaxGems, Balance.goalBaseGems + i * Balance.goalGemsStep);

  static String text(GoalDef g) {
    final n = g.target.round();
    return switch (g.kind) {
      GoalKind.buyUpgrade => 'Upgrade ${upgradeName(g.upgrade!)} ×$n',
      GoalKind.buyAny => 'Beli upgrade apa aja ×$n',
      GoalKind.finishJobs => n == 1 ? 'Selesaiin 1 job' : 'Selesaiin $n job',
      GoalKind.startResearch => n == 1 ? 'Mulai 1 riset' : 'Mulai $n riset',
      GoalKind.incomePerMin => 'Income ${Fmt.money(g.target)}/mnt',
      GoalKind.chipsBuilt => 'Punya $n chip di board',
    };
  }

  static String progressText(GoalDef g, double p) => g.kind == GoalKind.incomePerMin
      ? '${Fmt.money(math.min(p, g.target))} / ${Fmt.money(g.target)}'
      : '${math.min(p, g.target).floor()}/${g.target.round()}';

  static String upgradeName(UpgradeId id) => switch (id) {
        UpgradeId.cores => 'Cores',
        UpgradeId.clock => 'Clock',
        UpgradeId.clusterSlot => 'Cluster',
        UpgradeId.fan => 'Fan',
        UpgradeId.radiator => 'Radiator',
        UpgradeId.psu => 'PSU',
        UpgradeId.uplink => 'Uplink',
        UpgradeId.memory => 'Memory',
        UpgradeId.queue => 'Antrean',
        UpgradeId.chiller => 'Chiller',
        UpgradeId.solar => 'Solar',
        UpgradeId.battery => 'Battery',
        UpgradeId.nic => 'NIC',
        UpgradeId.netSwitch => 'Switch',
        UpgradeId.npu => 'NPU',
      };

  static GoalDef current(GameState s) => at(s.goalIndex);

  // --- progress hooks; each returns the goals finished (with their gem reward) ---

  static List<(GoalDef, int)> onBuy(GameState s, UpgradeId id) {
    final g = current(s);
    if (g.kind == GoalKind.buyAny || (g.kind == GoalKind.buyUpgrade && g.upgrade == id)) s.goalProgress++;
    return _settle(s, null);
  }

  static List<(GoalDef, int)> onResearchStarted(GameState s) {
    if (current(s).kind == GoalKind.startResearch) s.goalProgress++;
    return _settle(s, null);
  }

  static List<(GoalDef, int)> onEvents(GameState s, Iterable<SimEvent> events) {
    if (current(s).kind == GoalKind.finishJobs) {
      s.goalProgress += events.where((e) => e.type == SimEventType.jobDone).length;
    }
    return _settle(s, null);
  }

  /// Level goals read live values each tick.
  static List<(GoalDef, int)> onTick(GameState s, double incomePerMin) => _settle(s, incomePerMin);

  static List<(GoalDef, int)> _settle(GameState s, double? incomePerMin) {
    final done = <(GoalDef, int)>[];
    for (var guard = 0; guard < 8; guard++) {
      final g = current(s);
      if (g.kind == GoalKind.incomePerMin && incomePerMin != null) s.goalProgress = incomePerMin;
      if (g.kind == GoalKind.chipsBuilt) s.goalProgress = s.chips.where((c) => c.unlocked).length.toDouble();
      if (s.goalProgress < g.target) break;
      final reward = gems(s.goalIndex);
      s.gems += reward;
      done.add((g, reward));
      s.goalIndex++;
      s.goalProgress = 0;
    }
    return done;
  }
}
