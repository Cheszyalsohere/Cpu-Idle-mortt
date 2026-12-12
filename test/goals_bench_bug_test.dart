import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/economy/goals.dart';
import 'package:silicon_rise/core/models/contract.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/research.dart';
import 'package:silicon_rise/core/models/upgrade.dart';
import 'package:silicon_rise/core/sim/bench.dart';
import 'package:silicon_rise/core/sim/bug_bounty.dart';
import 'package:silicon_rise/core/sim/simulator.dart';

import 'helpers.dart';

void main() {
  group('goals', () {
    test('counts the right purchases and pays gems in order', () {
      final s = GameState.newGame();
      expect(Goals.current(s).upgrade, UpgradeId.cores);
      expect(Goals.onBuy(s, UpgradeId.clock), isEmpty, reason: 'wrong upgrade');
      expect(Goals.onBuy(s, UpgradeId.cores), isEmpty);
      final done = Goals.onBuy(s, UpgradeId.cores);
      expect(done, hasLength(1));
      expect(s.gems, Goals.gems(0));
      expect(s.goalIndex, 1);
      expect(s.goalProgress, 0);
      expect(Goals.text(Goals.current(s)), 'Upgrade Clock ×2');
    });

    test('job, research, income and chip goals', () {
      final s = GameState.newGame()..goalIndex = 2; // finish 1 job
      final job = SimEvent(SimEventType.jobDone, chip: 0, job: Jobs.path(NodeType.n7)[0].options[0]);
      expect(Goals.onEvents(s, [job]), hasLength(1));

      s.goalIndex = 5; // income $30/min
      expect(Goals.onTick(s, 10), isEmpty);
      expect(Goals.progressText(Goals.current(s), s.goalProgress), r'$10 / $30');
      expect(Goals.onTick(s, 31), hasLength(1));

      s.goalIndex = 12; // start 1 research
      expect(Goals.onResearchStarted(s), hasLength(1));
    });

    test('goals never run out and rewards stay capped', () {
      for (var i = 0; i < 300; i++) {
        final g = Goals.at(i);
        expect(g.target, greaterThan(0));
        expect(Goals.text(g), isNotEmpty);
        expect(Goals.gems(i), lessThanOrEqualTo(Balance.goalMaxGems));
      }
    });

    test('goal progress survives a save round-trip', () {
      final s = GameState.newGame()
        ..goalIndex = 7
        ..goalProgress = 4;
      final back = GameState.fromJson(s.toJson());
      expect(back.goalIndex, 7);
      expect(back.goalProgress, 4);
    });
  });

  group('bench', () {
    test('records the best online minute and never goes down', () {
      final s = midGame7nm();
      final b = BenchTracker();
      var records = 0;
      for (var i = 0; i < 600; i++) {
        final snap = Simulator.step(s, 0.1);
        if (b.add(s, snap, 0.1, 1000 + i)) records++;
      }
      expect(records, 1);
      final best = s.bestMinuteTok;
      expect(best, greaterThan(0));
      expect(Bench.value(s), closeTo(10 * math.sqrt(best), 1e-6));

      // A weaker minute does not lower it.
      s.chips[0].clusters[0].cores = 2;
      for (var i = 0; i < 600; i++) {
        b.add(s, Simulator.step(s, 0.1), 0.1, 5000);
      }
      expect(s.bestMinuteTok, best);
    });

    test('Token Pricing research multiplies the score', () {
      final s = GameState.newGame()..bestMinuteTok = 74800;
      s.research.levels[ResearchId.tokenPricing] = 1; // ×1.02
      expect(Bench.value(s), closeTo(10 * math.sqrt(74800 * 1.02), 1e-6));
    });
  });

  group('bug bounty', () {
    test('spawns between 3 and 8 minutes, shows 60 s, then reschedules', () {
      for (var seed = 0; seed < 20; seed++) {
        final bug = BugBounty(math.Random(seed));
        expect(bug.untilSpawn, inInclusiveRange(180, 480));
        var t = 0.0;
        while (!bug.visible) {
          bug.tick(1);
          t++;
        }
        expect(t, inInclusiveRange(180, 481));
        for (var i = 0; i < 60; i++) {
          bug.tick(1);
        }
        expect(bug.visible, isFalse);
        expect(bug.untilSpawn, inInclusiveRange(180, 480));
      }
    });

    test('a due bug waits while a modal is open; tapping hides it', () {
      final bug = BugBounty(math.Random(1));
      bug.tick(1000, blocked: true);
      expect(bug.visible, isFalse);
      bug.tick(0.1);
      expect(bug.visible, isTrue);
      bug.take();
      expect(bug.visible, isFalse);
    });

    test('bounty is 15 minutes of total income, at least \$500', () {
      expect(BugBounty.bounty(0.1), 500);
      expect(BugBounty.bounty(1000), 900000);
    });
  });
}
