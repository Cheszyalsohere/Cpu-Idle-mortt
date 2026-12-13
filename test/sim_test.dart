import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/models/cluster_state.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/research.dart';
import 'package:silicon_rise/core/sim/pipeline.dart';
import 'package:silicon_rise/core/sim/traffic.dart';
import 'package:silicon_rise/core/sim/simulator.dart';

import 'helpers.dart';

void main() {
  group('pipeline capacities', () {
    test('fresh 7nm chip numbers match the formulas', () {
      final s = GameState.newGame();
      s.chips[0].fixedDemand = 8;
      final cap = Pipeline.capacity(s.chips[0], s, throttled: false);
      expect(cap.demand, 8);
      expect(cap.uplinkCap, 10);
      expect(cap.admitted, 8);
      expect(cap.clusters.single.computeTok, closeTo(2 * 1.0 * 6, 1e-9));
      expect(cap.clusters.single.hbmTok, 60);
      expect(cap.watts, closeTo(2 * 60.0, 1e-9));
      expect(cap.powerFactor, 1);
      expect(cap.fanCount, 2);
      expect(cap.serviceTok, closeTo(12, 1e-9));
      expect(Pipeline.bottleneck(cap), Bottleneck.compute);
    });

    test('memory-bound: HBM below compute caps the cluster', () {
      final s = GameState.newGame();
      s.chips[0].clusters[0] = ClusterState(cores: 16, clockLv: 0, hbmLv: 0);
      s.chips[0].fixedDemand = 12.5; // more than what 60 tok/s can serve
      final cap = Pipeline.capacity(s.chips[0], s, throttled: false);
      expect(cap.clusters.single.computeTok, 96);
      expect(cap.clusters.single.tok, 60);
      expect(Pipeline.bottleneck(cap), Bottleneck.memory);
    });

    test('PSU brownout scales compute by psuCap / watts', () {
      final s = GameState.newGame();
      s.chips[0].clusters[0] = ClusterState(cores: 16, clockLv: 10, hbmLv: 20);
      s.chips[0].fixedDemand = 12.5;
      final cap = Pipeline.capacity(s.chips[0], s, throttled: false);
      // 16 cores * 60 W * 1.5^2 = 2160 W > 1000 W
      expect(cap.watts, closeTo(2160, 1e-6));
      expect(cap.powerFactor, closeTo(1000 / 2160, 1e-9));
      expect(cap.clusterTokCap, closeTo(cap.clusters.single.tok * 1000 / 2160, 1e-6));
      expect(Pipeline.bottleneck(cap), Bottleneck.power);
    });

    test('ingress bottleneck when uplink is the tightest stage', () {
      final s = GameState.newGame();
      final c = s.chips[0];
      c.fixedDemand = 30.5; // > uplink 10
      c.clusters[0] = ClusterState(cores: 16, clockLv: 4, hbmLv: 10);
      c.psuLv = 10;
      c.fanLv = 6;
      final cap = Pipeline.capacity(c, s, throttled: false);
      expect(cap.serviceReq, greaterThan(cap.uplinkCap));
      expect(Pipeline.bottleneck(cap), Bottleneck.ingress);
    });

    test('no bottleneck when demand fits everywhere', () {
      final s = GameState.newGame();
      final c = s.chips[0];
      c.clusters[0] = ClusterState(cores: 12, clockLv: 0, hbmLv: 3);
      c.fixedDemand = 8;
      final cap = Pipeline.capacity(c, s, throttled: false);
      expect(cap.demand, lessThanOrEqualTo(cap.uplinkCap));
      expect(cap.demand, lessThanOrEqualTo(cap.serviceReq));
      expect(Pipeline.bottleneck(cap), Bottleneck.none);
    });

    test('research multipliers apply', () {
      final s = GameState.newGame();
      s.research.levels[ResearchId.kernelFusion] = 10; // +15%
      s.research.levels[ResearchId.admissionControl] = 5; // +10%
      final cap = Pipeline.capacity(s.chips[0], s, throttled: false);
      expect(cap.clusters.single.computeTok, closeTo(12 * 1.15, 1e-9));
      expect(cap.uplinkCap, closeTo(11, 1e-9));
    });

    test('NPU adds capacity only for the AI share', () {
      final s = GameState.newGame();
      final c = s.chips[0];
      c.clusters
        ..clear()
        ..addAll(List.generate(4, (_) => ClusterState(cores: 4, hbmLv: 5)));
      final without = Pipeline.capacity(c, s, throttled: false).serviceTok;
      c.npuLv = 1; // 20 tok/s
      final withNpu = Pipeline.capacity(c, s, throttled: false);
      expect(withNpu.npuTok, 20);
      // C = 96; min(96/0.7, 96+20) = 116
      expect(withNpu.serviceTok, closeTo(without + 20, 1e-9));
      c.npuLv = 200; // huge NPU → capped by AI share
      final big = Pipeline.capacity(c, s, throttled: false);
      expect(big.serviceTok, closeTo(without / (1 - Balance.aiShare), 1e-9));
    });
  });

  group('thermal throttle', () {
    test('enters at the limit and leaves only below limit - 8 (hysteresis)', () {
      final s = GameState.newGame();
      final c = s.chips[0];
      c.psuLv = 20; // plenty of power so watts are not capped
      c.clusters[0] = ClusterState(cores: 16, clockLv: 6, hbmLv: 30);
      // 16 * 60 * 1.3^2 = 1622.4 W; cooling 520 * 1.5 = 780 → 30 + 2.08*40 = 113°
      Simulator.step(s, 120); // let the temperature settle
      expect(c.throttled, isTrue);

      c.fanLv = 3; // 5 fans: 520 * 2.25 = 1170 → 85.5° (still >= 83)
      Simulator.step(s, 120); // let the temperature settle
      expect(c.throttled, isTrue);
      c.fanLv = 4; // 6 fans: 1300 → 79.9°, under 83 but not under 75
      Simulator.step(s, 120); // let the temperature settle
      expect(c.throttled, isTrue, reason: 'hysteresis keeps it throttled');
      c.fanLv = 6; // 8 fans: 1560 → 71.6° < 75 → leaves throttle
      Simulator.step(s, 120); // let the temperature settle
      expect(c.throttled, isFalse);
    });

    test('throttle cuts compute and cooling boost removes it', () {
      final s = GameState.newGame();
      final c = s.chips[0];
      c.psuLv = 20;
      c.contractIndex = 2;
      c.clusters[0] = ClusterState(cores: 16, clockLv: 6, hbmLv: 30);
      final snap = Simulator.step(s, 0.1).forChip(0)!;
      expect(snap.throttled, isTrue);
      expect(snap.capacity.thermalFactor, Balance.throttleFactor);
      expect(snap.bottleneck, Bottleneck.thermal);

      s.boostRemaining[BoostType.cooling] = 300;
      final boosted = Simulator.step(s, 0.1).forChip(0)!;
      expect(boosted.capacity.thermalFactor, 1);
    });
  });

  group('queue', () {
    test('fills when service < admitted, then rejects', () {
      final s = GameState.newGame(); // 8 req/s admitted, ~1.71 req/s served
      final c = s.chips[0]..fixedDemand = 8;
      var snap = Simulator.step(s, 1.0).forChip(0)!;
      expect(snap.rejectedQueue, 0);
      expect(c.queueFill, greaterThan(0));
      for (var i = 0; i < 5; i++) {
        snap = Simulator.step(s, 1.0).forChip(0)!;
      }
      expect(c.queueFill, Pipeline.queueCap(c));
      expect(snap.rejectedQueue, closeTo(8 - 12 / 7, 1e-9));
      expect(snap.servedReq, closeTo(12 / 7, 1e-9));
    });

    test('drains when service > admitted', () {
      final s = GameState.newGame();
      final c = s.chips[0];
      c.queueFill = 8;
      c.clusters[0] = ClusterState(cores: 16, clockLv: 0, hbmLv: 10);
      c.psuLv = 5;
      c.fanLv = 6; // keep it cool so it doesn't throttle
      final snap = Simulator.step(s, 0.1).forChip(0)!;
      expect(snap.servedReq, greaterThan(snap.admitted));
      expect(c.queueFill, lessThan(8));
    });
  });

  group('money & jobs', () {
    test('income = servedTok × billing, ×2 with income boost', () {
      final s = midGame7nm();
      final cash0 = s.cash;
      final snap = Simulator.step(s, 1);
      final c = snap.forChip(0)!;
      final billing = Simulator.billingPerTok(s, 0);
      expect(c.incomePerSec, closeTo(c.servedTok * billing, 1e-9));
      expect(s.cash, closeTo(cash0 + c.incomePerSec, 1e-9));

      s.boostRemaining[BoostType.income] = 60;
      final boosted = Simulator.step(s, 1).forChip(0)!;
      expect(boosted.incomePerSec, closeTo(boosted.servedTok * billing * 2, 1e-9));
    });

    test('job completes, pays a bonus and grants perks (users do not depend on jobs)', () {
      final s = midGame7nm();
      final c = s.chips[0];
      c.contractIndex = 0;
      c.contractProgress = Balance.spec(c.node).jobBase - 0.1;
      final t0 = s.clockMs;
      final demand0 = Pipeline.capacity(c, s, throttled: false).demand;
      final snap = Simulator.step(s, 1);
      expect(c.contractIndex, 1);
      expect(snap.events.single.type, SimEventType.jobDone);
      s.clockMs = t0; // same moment in the traffic pattern
      expect(Pipeline.capacity(c, s, throttled: false).demand, closeTo(demand0, 1e-9));
      expect(Simulator.billingPerTok(s, 0), closeTo(Balance.spec(c.node).billingPerTok * 1.10, 1e-12)); // pay +10%
    });

    test('gems perk is granted once on completion', () {
      final s = midGame7nm();
      final c = s.chips[0];
      c.contractIndex = 1; // step 1 = +20 gems
      c.contractProgress = Balance.spec(c.node).jobBase * Balance.jobGrowth - 0.01;
      Simulator.step(s, 1);
      expect(s.gems, 20);
    });

    test('choice step waits until the player picks', () {
      final s = midGame7nm();
      final c = s.chips[0];
      c.jobChoices[2] = null;
      c.contractIndex = 2;
      Simulator.step(s, 10);
      expect(c.contractProgress, 0);
      c.jobChoices[2] = 1;
      Simulator.step(s, 10);
      expect(c.contractProgress, greaterThan(0));
    });
  });

  group('timers', () {
    test('research finishes and raises its level', () {
      final s = GameState.newGame();
      s.research.active.add(ActiveResearch(ResearchId.heatsinkDesign, 5));
      Simulator.step(s, 3);
      expect(s.research.level(ResearchId.heatsinkDesign), 0);
      final snap = Simulator.step(s, 3);
      expect(s.research.level(ResearchId.heatsinkDesign), 1);
      expect(s.research.active, isEmpty);
      expect(snap.events.single.type, SimEventType.researchDone);
    });

    test('build finishes and unlocks the chip, which then earns too', () {
      final s = GameState.newGame();
      s.building = BuildState(1, 10);
      Simulator.step(s, 11);
      expect(s.chips[1].unlocked, isTrue);
      expect(s.building, isNull);
      final snap = Simulator.step(s, 1);
      expect(snap.chips.length, 2);
      expect(snap.forChip(1)!.incomePerSec, greaterThan(0));
    });

    test('boosts count down to zero', () {
      final s = GameState.newGame();
      s.boostRemaining[BoostType.jobs] = 5;
      Simulator.step(s, 3);
      expect(s.boostRemaining[BoostType.jobs], 2);
      Simulator.step(s, 3);
      expect(s.boostActive(BoostType.jobs), isFalse);
    });
  });

  group('users follow the rig', () {
    test('mean users = max(base, rig req/s × ratio); more rig → more users', () {
      final s = GameState.newGame();
      final c = s.chips[0];
      double avgUsers() {
        var sum = 0.0;
        for (var t = 0; t < 3600; t += 5) {
          s.clockMs = t * 1000.0;
          sum += Pipeline.capacity(c, s, throttled: false).demand;
        }
        return sum / (3600 / 5);
      }

      final small = avgUsers();
      expect(small, closeTo(Balance.spec(c.node).baseDemand, Balance.spec(c.node).baseDemand * 0.15));
      c.clusters[0] = ClusterState(cores: 16, clockLv: 10, hbmLv: 20);
      c.psuLv = 10;
      final big = avgUsers();
      final rig = Pipeline.capacity(c, s, throttled: false).clusterTokCap / 7;
      expect(big, greaterThan(small * 2));
      expect(big / rig, closeTo(Balance.demandRatio, 0.25), reason: 'about ratio × rig');
      // Jobs do not change it.
      c.contractIndex = 6;
      expect(avgUsers(), closeTo(big, big * 1e-9));
    });

    test('traffic: waves, sudden bursts, rarely quiet; deterministic', () {
      var bursts = 0, quiet = 0, n = 0;
      var maxJump = 0.0;
      var prev = Traffic.mult(0, 0);
      for (var t = 1.0; t < 6 * 3600; t += 1) {
        final m = Traffic.mult(t, 0);
        if (m > 1.6) bursts++;
        if (m < 0.7) quiet++;
        maxJump = math.max(maxJump, m - prev);
        prev = m;
        n++;
      }
      expect(bursts / n, greaterThan(0.03), reason: 'bursts happen');
      expect(quiet / n, lessThan(0.08), reason: 'rarely quiet');
      expect(maxJump, greaterThan(0.5), reason: 'a burst hits at once');
      expect(Traffic.mult(1234.5, 2), Traffic.mult(1234.5, 2));
    });
  });
}
