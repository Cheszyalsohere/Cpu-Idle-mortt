// Stress Test (6.17): every scenario can be won with 3 stars, and doing nothing loses.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/economy/stress.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/stress.dart';
import 'package:silicon_rise/core/models/upgrade.dart';

final scenarios = [
  for (final j in jsonDecode(File('assets/data/stress_tests.json').readAsStringSync()) as List)
    StressScenario.fromJson(j as Map<String, dynamic>),
];

StressScenario sc(String id) => scenarios.firstWhere((s) => s.id == id);

/// A buy plan: (upgrade, cluster index, how many).
typedef Buy = (UpgradeId, int, int);

StressRun play(String id, List<Buy> plan) {
  final r = StressRun(sc(id));
  for (final (u, cl, n) in plan) {
    if (u != UpgradeId.clusterSlot) r.selectCluster(cl);
    for (var i = 0; i < n; i++) {
      expect(r.buy(u), isTrue, reason: '$id: could not buy $u #${i + 1} (cash ${r.s.cash.toStringAsFixed(0)})');
    }
  }
  while (!r.done) {
    r.step(0.1);
  }
  return r;
}

const u = UpgradeId.values;

void main() {
  test('scenario data parses, ids are unique, one pool per difficulty', () {
    expect(scenarios.length, greaterThanOrEqualTo(6));
    expect(scenarios.map((s) => s.id).toSet().length, scenarios.length);
    for (final d in StressDifficulty.values) {
      expect(scenarios.where((s) => s.difficulty == d), isNotEmpty);
    }
  });

  test('doing nothing never wins', () {
    for (final s in scenarios) {
      final r = StressRun(s);
      while (!r.done) {
        r.step(0.1);
      }
      expect(r.result!.won, isFalse, reason: s.id);
    }
  });

  final solutions = <String, List<Buy>>{
    'hari_pertama': [(UpgradeId.fan, 0, 1), (UpgradeId.cores, 0, 12), (UpgradeId.memory, 0, 3), (UpgradeId.uplink, 0, 1)],
    'pintu_sempit': [(UpgradeId.uplink, 0, 7)],
    'memori_sempit': [
      (UpgradeId.fan, 0, 4),
      (UpgradeId.psu, 0, 1),
      (UpgradeId.clusterSlot, 0, 1),
      (UpgradeId.cores, 0, 6),
      (UpgradeId.cores, 1, 8),
      (UpgradeId.uplink, 0, 4),
    ],
    'psu_seret': [
      (UpgradeId.fan, 0, 8),
      (UpgradeId.clusterSlot, 0, 1),
      (UpgradeId.cores, 0, 12),
      (UpgradeId.cores, 1, 11),
      (UpgradeId.memory, 0, 4),
      (UpgradeId.memory, 1, 2),
      (UpgradeId.uplink, 0, 7),
    ],
    'tanpa_kipas': [(UpgradeId.memory, 0, 2), (UpgradeId.cores, 0, 6)],
    'lonjakan_trafik': [
      (UpgradeId.psu, 0, 3),
      (UpgradeId.fan, 0, 5),
      (UpgradeId.cores, 0, 6),
      (UpgradeId.cores, 1, 6),
      (UpgradeId.memory, 0, 4),
      (UpgradeId.memory, 1, 4),
      (UpgradeId.uplink, 0, 4),
    ],
    'satu_cluster': [
      (UpgradeId.fan, 0, 9),
      (UpgradeId.psu, 0, 4),
      (UpgradeId.cores, 0, 14),
      (UpgradeId.memory, 0, 6),
      (UpgradeId.clock, 0, 9),
      (UpgradeId.uplink, 0, 5),
    ],
  };

  for (final e in solutions.entries) {
    test('${e.key} can be won with 3 stars', () {
      final r = play(e.key, e.value);
      // ignore: avoid_print
      print('${e.key}: ${r.result!.reason} stars ${r.result!.stars}, left ${(r.budgetLeft * 100).round()}%, '
          't ${r.t.toStringAsFixed(1)}s, value ${r.progressValue.toStringAsFixed(2)}, rejects ${(r.rejectShare * 100).toStringAsFixed(2)}%');
      expect(r.result!.won, isTrue);
      expect(r.result!.stars, 3);
    });
  }

  test('locked upgrades cannot be bought and the main rig is untouched', () {
    final r = StressRun(sc('psu_seret'));
    expect(r.buy(UpgradeId.psu), isFalse);
    final main = GameState.newGame();
    final before = main.toJson().toString();
    r.step(1);
    expect(main.toJson().toString(), before);
  });

  test('throttling fails a no-throttle scenario at once', () {
    final r = StressRun(sc('tanpa_kipas'));
    for (var i = 0; i < 10; i++) {
      expect(r.buy(UpgradeId.cores), isTrue);
    }
    expect(r.buy(UpgradeId.clock), isTrue);
    expect(r.buy(UpgradeId.clock), isTrue);
    for (var i = 0; i < 40 && r.result == null; i++) {
      r.step(0.5); // the chip heats up over a few seconds
    }
    expect(r.result?.won, isFalse);
    expect(r.result?.reason, contains('throttle'));
  });

  test('daily picks one per difficulty, fixed for the day; rewards once per day', () {
    final a = StressRules.daily(scenarios, 20261213);
    expect(a.map((s) => s.difficulty), StressDifficulty.values);
    expect(StressRules.daily(scenarios, 20261213).map((s) => s.id), a.map((s) => s.id));

    final s = GameState.newGame();
    final hard = sc('satu_cluster');
    const win3 = StressResult(won: true, stars: 3, budgetLeft: 0.5, reason: '');
    final r1 = StressRules.apply(s, hard, win3, day: 1, daily: true);
    expect(r1.gems, Balance.stressGems[2]);
    expect(r1.parameters, 1);
    final r2 = StressRules.apply(s, hard, win3, day: 1, daily: true);
    expect(r2.gems, 0);
    expect(r2.parameters, 0);
    expect(StressRules.apply(s, hard, win3, day: 2, daily: true).gems, Balance.stressGems[2]);
    expect(StressRules.apply(s, sc('hari_pertama'), win3, day: 2, daily: false).gems, 0);
    expect(s.stress.best['satu_cluster'], 3);
    expect(GameState.fromJson(s.toJson()).stress.best['satu_cluster'], 3);
    expect(StressRules.unlocked(s, scenarios, [sc('psu_seret')]).map((x) => x.id), contains('hari_pertama'));
  });
}
