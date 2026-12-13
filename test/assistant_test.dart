import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/economy/actions.dart';
import 'package:silicon_rise/core/economy/quiz.dart';
import 'package:silicon_rise/core/models/cluster_state.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/research.dart';
import 'package:silicon_rise/core/models/upgrade.dart';
import 'package:silicon_rise/core/sim/advisor.dart';
import 'package:silicon_rise/core/sim/simulator.dart';
import 'package:silicon_rise/core/sim/status.dart';

void main() {
  group('rush with gems', () {
    test('cost: 1 gem per 5 minutes left, at least 1', () {
      expect(Actions.rushCost(0), 0);
      expect(Actions.rushCost(10), 1);
      expect(Actions.rushCost(300), 1);
      expect(Actions.rushCost(301), 2);
      expect(Actions.rushCost(6 * 3600), 72);
    });

    test('rush research finishes it on the next step and spends gems', () {
      final s = GameState.newGame()..cash = 1e6;
      expect(Actions.startResearch(s, ResearchId.tokenPricing), isTrue);
      final left = s.research.active.single.remainingSeconds;
      s.gems = 100;
      expect(Actions.rushResearch(s, ResearchId.tokenPricing), isTrue);
      expect(s.gems, 100 - Actions.rushCost(left));
      final snap = Simulator.step(s, 0.1);
      expect(s.research.level(ResearchId.tokenPricing), 1);
      expect(snap.events.any((e) => e.type == SimEventType.researchDone), isTrue);
    });

    test('rush build needs enough gems', () {
      final s = GameState.newGame();
      s.building = BuildState(1, 20 * 60);
      s.gems = 3;
      expect(Actions.rushBuild(s), isFalse, reason: '20 min = 4 gems');
      s.gems = 4;
      expect(Actions.rushBuild(s), isTrue);
      expect(s.gems, 0);
      final snap = Simulator.step(s, 0.1);
      expect(snap.events.any((e) => e.type == SimEventType.chipBuilt), isTrue);
      expect(s.chips[1].unlocked, isTrue);
    });
  });

  group('asisten rig', () {
    test('memory-bound rig: explains HBM with the numbers and points at Memory', () {
      final s = GameState.newGame();
      s.chips[0]
        ..clusters[0] = ClusterState(cores: 16, clockLv: 0, hbmLv: 0)
        ..psuLv = 10
        ..fanLv = 6
        ..uplinkLv = 10
        ..fixedDemand = 40;
      final snap = Simulator.step(s, 1).forChip(0)!;
      final st = Status.of(snap);
      expect(st, RigStatus.memory);
      final d = Advisor.diagnose(snap, s.chips[0], st);
      expect(d.fix, UpgradeId.memory);
      expect(d.kamusId, 'hbm');
      expect(d.facts.join(' '), contains('C1'));
      expect(d.facts.join(' '), contains('96'));
    });

    test('every status gives a headline and facts', () {
      final s = GameState.newGame();
      final snap = Simulator.step(s, 1).forChip(0)!;
      for (final st in RigStatus.values) {
        final d = Advisor.diagnose(snap, s.chips[0], st);
        expect(d.headline, isNotEmpty);
        expect(d.facts, isNotEmpty);
        expect(d.fix == null, st == RigStatus.balance);
      }
    });

    test('quiz hides the name and has one right answer', () {
      final src = [
        const QuizSource(id: 'psu', name: 'PSU', text: 'Total daya maksimal rig. Kalau PSU kurang, core mati.'),
        const QuizSource(id: 'fan', name: 'Fan', text: 'Membuang panas keluar rig.'),
        const QuizSource(id: 'hbm', name: 'Memory (HBM)', text: 'Memory nyuplai data ke core.'),
        const QuizSource(id: 'cores', name: 'Core', text: 'Unit yang ngerjain token.'),
      ];
      final rng = math.Random(4);
      for (var i = 0; i < 20; i++) {
        final q = Quiz.next(src, rng);
        expect(q.options.length, Quiz.optionCount);
        expect(q.options.toSet().length, Quiz.optionCount);
        final name = src.firstWhere((x) => x.id == q.id).name;
        expect(q.options[q.answer], name);
        expect(q.prompt.toLowerCase(), isNot(contains(name.split(' ').first.toLowerCase())));
      }
      expect(Quiz.hideName('Memory nyuplai data', 'Memory (HBM)'), '___ nyuplai data');
      expect(Balance.quizGems, greaterThan(0));
    });
  });
}
