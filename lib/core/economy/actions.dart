// Player actions that change GameState. Each returns true if it happened. Pure Dart.

import 'dart:math' as math;

import '../balance.dart';
import '../models/cluster_state.dart';
import '../models/game_state.dart';
import '../models/research.dart';
import '../models/upgrade.dart';
import '../sim/perks.dart';
import 'costs.dart';
import 'prestige.dart';

abstract final class Actions {
  static bool buyUpgrade(GameState s, int chip, UpgradeId id) {
    final c = s.chips[chip];
    if (!Costs.isAvailable(c, id)) return false;
    final price = Costs.upgradeCost(c, id, s.research);
    if (s.cash < price) return false;
    s.cash -= price;
    final cl = c.selected;
    switch (id) {
      case UpgradeId.cores:
        cl.cores++;
      case UpgradeId.clock:
        cl.clockLv++;
      case UpgradeId.memory:
        if (c.node.sharedVram) {
          c.vramLv++;
        } else {
          cl.hbmLv++;
        }
      case UpgradeId.clusterSlot:
        c.clusters.add(ClusterState(cores: Balance.newClusterCores));
      case UpgradeId.fan:
        c.fanLv++;
      case UpgradeId.radiator:
        c.radiatorLv++;
      case UpgradeId.psu:
        c.psuLv++;
      case UpgradeId.uplink:
        c.uplinkLv++;
      case UpgradeId.queue:
        c.queueLv++;
      case UpgradeId.chiller:
        c.chillerLv++;
      case UpgradeId.solar:
        c.solarLv++;
      case UpgradeId.battery:
        c.batteryLv++;
      case UpgradeId.nic:
        cl.nicLv++;
      case UpgradeId.netSwitch:
        c.switchLv++;
      case UpgradeId.npu:
        c.npuLv++;
    }
    return true;
  }

  static void selectCluster(GameState s, int chip, int cluster) {
    final c = s.chips[chip];
    c.selectedCluster = cluster.clamp(0, c.clusters.length - 1);
  }

  /// Pick option 0/1 on a job choice step. Only allowed before that step is finished.
  static bool chooseJob(GameState s, int chip, int step, int option) {
    final c = s.chips[chip];
    if (step < c.contractIndex || !Balance.jobChoiceSteps.contains(step) || option < 0 || option > 1) {
      return false;
    }
    c.jobChoices[step] = option;
    return true;
  }

  // --- research (6.7) ---

  static bool startResearch(GameState s, ResearchId id, {int? target}) {
    final r = s.research;
    if (r.active.length >= r.slots) return false;
    if (r.active.any((a) => a.id == id)) return false;
    if (r.level(id) >= Balance.researchMaxLevel) return false;
    final price = Costs.researchCost(r, id);
    if (s.cash < price) return false;
    s.cash -= price;
    final t = target?.clamp(0, Balance.researchMaxLevel);
    r.active.add(ActiveResearch(id, Costs.researchSeconds(r, id), t != null && t > r.level(id) + 1 ? t : null));
    return true;
  }

  static bool unlockResearchSlot(GameState s) {
    final gems = Costs.nextSlotGemCost(s.research);
    if (gems == null || s.gems < gems) return false;
    s.gems -= gems;
    s.research.slots++;
    return true;
  }

  // --- build next chip (6.8) ---

  /// Index of the next chip to build, or null if all are unlocked or one is building.
  static int? nextChip(GameState s) {
    if (s.building != null) return null;
    for (var i = 0; i < s.chips.length; i++) {
      if (!s.chips[i].unlocked) return i;
    }
    return null;
  }

  static bool canBuild(GameState s, double totalIncomePerMin) {
    final next = nextChip(s);
    if (next == null || next == 0) return false;
    final prev = s.chips[next - 1];
    final spec = s.chips[next].spec;
    return prev.jobsDone && totalIncomePerMin >= spec.unlockIncomePerMin && s.cash >= spec.socketPrice;
  }

  static bool startBuild(GameState s, double totalIncomePerMin) {
    if (!canBuild(s, totalIncomePerMin)) return false;
    final next = nextChip(s)!;
    final spec = s.chips[next].spec;
    s.cash -= spec.socketPrice;
    s.building = BuildState(next, spec.buildSeconds * JobPerks.of(s).buildTimeMult * Prestige.buildTimeMult(s));
    return true;
  }

  // --- rush with gems ---

  /// Gems to finish a timer with [seconds] left right away.
  static int rushCost(double seconds) =>
      seconds <= 0 ? 0 : math.max(1, (seconds / Balance.rushSecondsPerGem).ceil());

  /// Finish research [id] now; it completes on the next step (normal event + effect).
  static bool rushResearch(GameState s, ResearchId id) {
    final a = s.research.active.where((a) => a.id == id).firstOrNull;
    if (a == null) return false;
    final cost = rushCost(a.remainingSeconds);
    if (s.gems < cost) return false;
    s.gems -= cost;
    a.remainingSeconds = 0;
    return true;
  }

  /// Finish the chip build now.
  static bool rushBuild(GameState s) {
    final b = s.building;
    if (b == null) return false;
    final cost = rushCost(b.remainingSeconds);
    if (s.gems < cost) return false;
    s.gems -= cost;
    b.remainingSeconds = 0;
    return true;
  }

  // --- boosts (6.14) ---

  static void addBoost(GameState s, BoostType t) {
    final now = s.boostRemaining[t] ?? 0;
    s.boostRemaining[t] = math.min(Balance.boostMaxSeconds, now + Balance.boostAddSeconds);
  }
}
