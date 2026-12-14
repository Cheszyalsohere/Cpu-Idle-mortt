import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/sim/pipeline.dart';
import 'package:silicon_rise/core/economy/actions.dart';
import 'package:silicon_rise/core/economy/costs.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/research.dart';
import 'package:silicon_rise/core/models/upgrade.dart';

void main() {
  test('price = cost0 × growth^level on 7nm', () {
    final s = GameState.newGame();
    final c = s.chips[0];
    const m = Balance.upgradePriceMult;
    expect(Costs.upgradeCost(c, UpgradeId.cores, s.research), closeTo(15 * m, 1e-9));
    expect(Costs.upgradeCost(c, UpgradeId.uplink, s.research), closeTo(30 * m, 1e-9));
    c.uplinkLv = 3;
    expect(Costs.upgradeCost(c, UpgradeId.uplink, s.research), closeTo(30 * m * math.pow(Upgrades.def(UpgradeId.uplink).growth, 3), 1e-9));
    c.selected.cores = 5; // level 3
    expect(Costs.upgradeCost(c, UpgradeId.cores, s.research), closeTo(15 * m * math.pow(Upgrades.def(UpgradeId.cores).growth, 3), 1e-9));
  });

  test('price rises with every level bought', () {
    final s = GameState.newGame()..cash = 1e9;
    var last = 0.0;
    for (var i = 0; i < 10; i++) {
      final p = Costs.upgradeCost(s.chips[0], UpgradeId.clock, s.research);
      expect(p, greaterThan(last));
      last = p;
      expect(Actions.buyUpgrade(s, 0, UpgradeId.clock), isTrue);
    }
  });

  test('node costMult scales prices', () {
    final s = GameState.newGame();
    for (final n in NodeType.values) {
      final c = s.chips[n.index];
      expect(Costs.upgradeCost(c, UpgradeId.uplink, s.research), closeTo(30 * Balance.spec(n).costMult * Balance.upgradePriceMult, 1e-6));
      expect(Costs.isAvailable(c, UpgradeId.queue), isFalse, reason: 'Antrean is part of Uplink now');
    }
  });

  test('research discount lowers its group only', () {
    final s = GameState.newGame();
    s.research.levels[ResearchId.computeDiscount] = 10; // -5%
    final c = s.chips[0];
    expect(Costs.upgradeCost(c, UpgradeId.clock, s.research), closeTo(40 * 0.95 * Balance.upgradePriceMult, 1e-9));
    expect(Costs.upgradeCost(c, UpgradeId.fan, s.research), closeTo(60 * Balance.upgradePriceMult, 1e-9));
  });

  test('MAX: 16 cores, 4 clusters; fans past 8 spin faster; NPU needs 4 clusters', () {
    final s = GameState.newGame()..cash = 1e12;
    final c = s.chips[0];
    while (Actions.buyUpgrade(s, 0, UpgradeId.cores)) {}
    expect(c.selected.cores, Balance.maxCores);
    expect(Costs.isMaxed(c, UpgradeId.cores), isTrue);

    for (var i = 0; i < 10; i++) {
      expect(Actions.buyUpgrade(s, 0, UpgradeId.fan), isTrue, reason: 'Fan keeps going past 8 fans');
    }
    expect(Pipeline.fanCount(c), Balance.maxFans);
    expect(Pipeline.fanMult(c), closeTo(3 * math.pow(Balance.fanSpeedGrowth, 4), 1e-9));
    expect(Costs.isAvailable(c, UpgradeId.radiator), isFalse, reason: 'Radiator is gone');

    expect(Actions.buyUpgrade(s, 0, UpgradeId.npu), isFalse);
    while (Actions.buyUpgrade(s, 0, UpgradeId.clusterSlot)) {}
    expect(c.clusters.length, Balance.maxClusters);
    expect(c.clusters.last.cores, Balance.newClusterCores);
    expect(Actions.buyUpgrade(s, 0, UpgradeId.npu), isTrue);
    expect(c.npuLv, 1);
  });

  test('cannot buy without cash; buying deducts the price', () {
    const price = 15 * Balance.upgradePriceMult;
    final s = GameState.newGame()..cash = price - 0.5;
    expect(Actions.buyUpgrade(s, 0, UpgradeId.cores), isFalse);
    s.cash = price + 5;
    expect(Actions.buyUpgrade(s, 0, UpgradeId.cores), isTrue);
    expect(s.cash, closeTo(5, 1e-9));
    expect(s.chips[0].selected.cores, 3);
  });

  test('cluster-scoped upgrades use the selected cluster', () {
    final s = GameState.newGame()..cash = 1e6;
    Actions.buyUpgrade(s, 0, UpgradeId.clusterSlot);
    Actions.selectCluster(s, 0, 1);
    Actions.buyUpgrade(s, 0, UpgradeId.clock);
    expect(s.chips[0].clusters[0].clockLv, 0);
    expect(s.chips[0].clusters[1].clockLv, 1);
  });

  test('anti-runaway: ln(gain) / ln(growth) < 1.5 for multiplicative upgrades', () {
    for (final d in Upgrades.defs.values) {
      final g = d.gainPerLevel;
      if (g == null) continue;
      expect(math.log(g) / math.log(d.growth), lessThan(1.5), reason: d.id.name);
    }
  });

  test('research: cost & time grow per level, slots unlock with gems', () {
    final s = GameState.newGame()..cash = 1e9;
    expect(Costs.researchCost(s.research, ResearchId.kernelFusion), 6000);
    expect(Costs.researchSeconds(s.research, ResearchId.kernelFusion), 90);
    expect(Actions.startResearch(s, ResearchId.kernelFusion), isTrue);
    expect(Actions.startResearch(s, ResearchId.quantization), isFalse, reason: 'only 1 slot');

    expect(Actions.unlockResearchSlot(s), isFalse, reason: 'no gems');
    s.gems = 30;
    expect(Actions.unlockResearchSlot(s), isTrue);
    expect(s.gems, 0);
    expect(Actions.startResearch(s, ResearchId.quantization), isTrue);
    expect(Actions.startResearch(s, ResearchId.kernelFusion), isFalse, reason: 'already running');

    s.research.levels[ResearchId.kernelFusion] = 2;
    expect(Costs.researchCost(s.research, ResearchId.kernelFusion), closeTo(6000 * 1.44, 1e-6));
  });

  test('build: needs jobs 10/10, total income target and cash', () {
    final s = GameState.newGame()..cash = 1e6;
    expect(Actions.canBuild(s, 1e9), isFalse, reason: 'jobs not done');
    s.chips[0].contractIndex = Balance.jobsPerChip;
    final n5 = Balance.spec(NodeType.n5);
    expect(Actions.canBuild(s, n5.unlockIncomePerMin - 1), isFalse, reason: 'income too low');
    expect(Actions.startBuild(s, n5.unlockIncomePerMin), isTrue);
    expect(s.cash, 1e6 - n5.socketPrice);
    expect(s.building!.chip, 1);
    expect(s.building!.remainingSeconds, closeTo(20 * 60 * (1 - 0.15 - 0.15), 1e-9),
        reason: 'two buildTime perks (left option default) on 7nm');
  });

  test('boost adds 5 min, capped at 60 min', () {
    final s = GameState.newGame();
    Actions.addBoost(s, BoostType.income);
    expect(s.boostRemaining[BoostType.income], 300);
    for (var i = 0; i < 20; i++) {
      Actions.addBoost(s, BoostType.income);
    }
    expect(s.boostRemaining[BoostType.income], 3600);
  });
}
