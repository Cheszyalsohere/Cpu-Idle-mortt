// One simulation function for everything: online ticks and offline catch-up
// both call Simulator.step (CLAUDE.md section 1 & 6). Pure Dart.
//
// step() mutates the given GameState in place and returns a snapshot of the
// numbers the UI shows. Use GameState.copy() first if you need the old state.

import 'dart:math' as math;

import '../balance.dart';
import '../economy/costs.dart';
import '../economy/unlimited.dart';
import '../models/chip_state.dart';
import '../models/cluster_state.dart';
import '../models/contract.dart';
import '../models/game_state.dart';
import '../economy/cards.dart';
import '../economy/prestige.dart';
import '../models/research.dart';
import 'perks.dart';
import 'pipeline.dart';

enum SimEventType { jobDone, researchDone, chipBuilt }

class SimEvent {
  const SimEvent(this.type, {this.chip, this.research, this.job, this.gems = 0});
  final SimEventType type;
  final int? chip;
  final ResearchId? research;
  final JobDef? job;
  final int gems;
}

class ChipSnapshot {
  const ChipSnapshot({
    required this.chip,
    required this.capacity,
    required this.admitted,
    required this.rejectedIngress,
    required this.rejectedQueue,
    required this.servedReq,
    required this.servedTok,
    required this.npuTokUsed,
    required this.incomePerSec,
    required this.queueFill,
    required this.queueCap,
    required this.throttled,
    required this.bottleneck,
  });

  final int chip;
  final ChipCapacity capacity;
  final double admitted;
  final double rejectedIngress;
  final double rejectedQueue;
  final double servedReq;
  final double servedTok;
  final double npuTokUsed;
  final double incomePerSec;
  final double queueFill;
  final int queueCap;
  final bool throttled;
  final Bottleneck bottleneck;

  double get rejected => rejectedIngress + rejectedQueue;
  double get npuBusy => capacity.npuTok <= 0 ? 0 : (npuTokUsed / capacity.npuTok).clamp(0.0, 1.0);
}

class SimSnapshot {
  const SimSnapshot(this.chips, this.events);

  /// Snapshots for unlocked chips only.
  final List<ChipSnapshot> chips;
  final List<SimEvent> events;

  double get incomePerSec => chips.fold(0.0, (a, c) => a + c.incomePerSec);
  double get incomePerMin => incomePerSec * 60;
  double get servedTok => chips.fold(0.0, (a, c) => a + c.servedTok);
  double get rejected => chips.fold(0.0, (a, c) => a + c.rejected);

  ChipSnapshot? forChip(int i) {
    for (final c in chips) {
      if (c.chip == i) return c;
    }
    return null;
  }
}

abstract final class Simulator {
  static SimSnapshot step(GameState s, double dt) {
    final events = <SimEvent>[];
    final chipSnaps = <ChipSnapshot>[];
    final perks = JobPerks.of(s);

    for (var i = 0; i < s.chips.length; i++) {
      final c = s.chips[i];
      if (!c.unlocked) continue;
      chipSnaps.add(_stepChip(s, i, c, dt, perks, events));
    }

    _advanceTimers(s, dt, events);
    Unlimited.tick(s, dt);
    s.clockMs += dt * 1000;
    return SimSnapshot(chipSnaps, events);
  }

  /// Billing per token for a chip, including research and perks (6.3).
  static double billingPerTok(GameState s, int chip, [JobPerks? perks]) {
    final p = perks ?? JobPerks.of(s);
    final r = s.research;
    return s.chips[chip].spec.billingPerTok *
        (1 + r.effect(ResearchId.tokenPricing)) *
        (1 + r.effect(ResearchId.promptCache)) *
        p.payMult(chip) *
        Cards.payMult(s) *
        Prestige.incomeMult(s);
  }

  static double jobSpeedMult(GameState s, [JobPerks? perks]) {
    final p = perks ?? JobPerks.of(s);
    return p.jobSpeedMult *
        (1 + s.research.effect(ResearchId.jobPipeline)) *
        Prestige.jobSpeedMult(s) *
        (s.boostActive(BoostType.jobs) ? Balance.jobsBoostMult : 1);
  }

  static ChipSnapshot _stepChip(GameState s, int i, ChipState c, double dt, JobPerks perks, List<SimEvent> events) {
    // Thermal hysteresis: enter at limit, leave below limit - 8.
    final probe = Pipeline.capacity(c, s, throttled: false);
    // Thermal mass: the chip warms and cools toward the target over ~tempTau seconds.
    final target = probe.targetTemp;
    final now = c.tempNow;
    c.tempNow = now == null ? target : now + (target - now) * (1 - math.exp(-dt / Balance.tempTau));
    final temp = c.tempNow!;
    if (c.throttled) {
      if (temp < probe.tempLimit - Balance.throttleHysteresis) c.throttled = false;
    } else if (temp >= probe.tempLimit) {
      c.throttled = true;
    }
    final cap = Pipeline.capacity(c, s, throttled: c.throttled, dt: dt);
    // Data Hall battery: solar surplus charges it, any shortfall drains it.
    if (c.node.isHall && dt > 0) {
      final drawn = math.min(cap.watts, cap.psuCap);
      final net = cap.gridW + cap.solarW - drawn;
      c.batteryWs = net > 0
          ? math.min(cap.batteryCapWs, c.batteryWs + math.min(net, cap.solarW) * dt)
          : math.max(0.0, c.batteryWs + net * dt);
    }

    // Queue (6.2).
    final admitted = cap.admitted;
    final rejectedIngress = cap.demand - admitted;
    final serviceReq = cap.serviceReq;
    final queueCap = Pipeline.queueCap(c);
    final netIn = admitted - serviceReq;
    double servedReq;
    var rejectedQueue = 0.0;
    if (dt <= 0) {
      // Zero-length step (UI refresh after an action): report rates, change nothing.
      servedReq = netIn > 0 ? serviceReq : admitted;
      if (netIn > 0 && c.queueFill >= queueCap) rejectedQueue = netIn;
    } else if (netIn > 0) {
      final room = math.max(0.0, queueCap - c.queueFill);
      final toQueue = math.min(netIn * dt, room);
      c.queueFill += toQueue;
      rejectedQueue = (netIn * dt - toQueue) / dt;
      servedReq = serviceReq;
    } else {
      final drain = math.min(c.queueFill, -netIn * dt);
      c.queueFill -= drain;
      servedReq = admitted + drain / dt;
    }
    c.queueFill = c.queueFill.clamp(0.0, queueCap.toDouble());

    // Money (6.3).
    final servedTok = servedReq * cap.tokPerReq;
    final npuUsed = math.min(cap.npuTok, servedTok * Balance.aiShare);
    final boost = s.boostActive(BoostType.income) ? Balance.incomeBoostMult : 1.0;
    final income = servedTok * billingPerTok(s, i, perks) * boost;
    s.cash += income * dt;
    s.earn(income * dt);

    // Jobs (6.9).
    _advanceJobs(s, i, c, servedReq * jobSpeedMult(s, perks) * dt, income, events);

    return ChipSnapshot(
      chip: i,
      capacity: cap,
      admitted: admitted,
      rejectedIngress: rejectedIngress,
      rejectedQueue: rejectedQueue,
      servedReq: servedReq,
      servedTok: servedTok,
      npuTokUsed: npuUsed,
      incomePerSec: income,
      queueFill: c.queueFill,
      queueCap: queueCap,
      throttled: c.throttled,
      bottleneck: Pipeline.bottleneck(cap),
    );
  }

  static void _advanceJobs(
    GameState s,
    int i,
    ChipState c,
    double progress,
    double incomePerSec,
    List<SimEvent> events,
  ) {
    final path = Jobs.path(c.node);
    var left = progress;
    while (left > 0 && !c.jobsDone) {
      final idx = c.contractIndex;
      final step = path[idx];
      if (step.isChoice && c.jobChoices[idx] == null) return; // waits for the player to choose
      final target = Jobs.target(c.node, idx);
      final need = target - c.contractProgress;
      if (left < need) {
        c.contractProgress += left;
        return;
      }
      left -= need;
      final job = step.options[step.isChoice ? c.jobChoices[idx]! : 0];
      final gems = job.perk == PerkType.gems ? job.value.round() : 0;
      s.cash += incomePerSec * Balance.jobCompletionBonusSeconds;
      s.earn(incomePerSec * Balance.jobCompletionBonusSeconds);
      s.gems += gems;
      c.contractIndex++;
      c.contractProgress = 0;
      events.add(SimEvent(SimEventType.jobDone, chip: i, job: job, gems: gems));
    }
  }

  static void _advanceTimers(GameState s, double dt, List<SimEvent> events) {
    for (final t in BoostType.values) {
      final rem = s.boostRemaining[t];
      if (rem != null) s.boostRemaining[t] = math.max(0, rem - dt);
    }

    for (final a in List.of(s.research.active)) {
      a.remainingSeconds -= dt;
      if (a.remainingSeconds <= 0) {
        s.research.active.remove(a);
        final lv = s.research.level(a.id) + 1;
        s.research.levels[a.id] = lv;
        events.add(SimEvent(SimEventType.researchDone, research: a.id));
        // Set level: carry on with the next level until the target (paid per level).
        final t = a.target;
        if (t != null && lv < t && lv < Balance.researchMaxLevel) {
          final price = Costs.researchCost(s.research, a.id);
          if (s.cash >= price) {
            s.cash -= price;
            s.research.active.add(ActiveResearch(a.id, Costs.researchSeconds(s.research, a.id), t));
          }
        }
      }
    }

    final b = s.building;
    if (b != null) {
      b.remainingSeconds -= dt;
      if (b.remainingSeconds <= 0) {
        final built = s.chips[b.chip]..unlocked = true;
        while (built.clusters.length < Prestige.startClusters(s)) {
          built.clusters.add(ClusterState()); // headStart (6.16)
        }
        Cards.autoAssign(s); // AUTO crew moves to the new chip
        s.building = null;
        events.add(SimEvent(SimEventType.chipBuilt, chip: b.chip));
      }
    }
  }
}
