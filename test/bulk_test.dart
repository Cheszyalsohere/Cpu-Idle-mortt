import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/sim/simulator.dart';
import 'package:silicon_rise/core/models/research.dart';
import 'package:silicon_rise/core/economy/unlimited.dart';
import 'package:silicon_rise/core/economy/actions.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/economy/bulk.dart';
import 'package:silicon_rise/core/economy/costs.dart';
import 'package:silicon_rise/core/economy/preview.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/upgrade.dart';

void main() {
  test('×10 buys ten levels for the summed price, all or nothing', () {
    final s = GameState.newGame()..cash = 1e9;
    final c = s.chips[0];
    var sum = 0.0;
    final copy = s.copy();
    for (var i = 0; i < 10; i++) {
      sum += Costs.upgradeCost(copy.chips[0], UpgradeId.clock, copy.research);
      copy.chips[0].selected.clockLv++;
    }
    final q = Bulk.quote(s, 0, UpgradeId.clock, const BuyMode.count(10));
    expect(q.levels, 10);
    expect(q.price, closeTo(sum, 1e-6));
    expect(Bulk.buy(s, 0, UpgradeId.clock, const BuyMode.count(10)), 10);
    expect(c.selected.clockLv, 10);
    expect(s.cash, closeTo(1e9 - sum, 1e-3));

    s.cash = sum / 4;
    expect(Bulk.buy(s, 0, UpgradeId.clock, const BuyMode.count(10)), 0, reason: 'not enough for all ten');
    expect(c.selected.clockLv, 10);
  });

  test('MAX buys what the cash covers; cores stop at the cluster limit', () {
    final s = GameState.newGame()..cash = 1e12;
    expect(Bulk.buy(s, 0, UpgradeId.cores, const BuyMode.max()), greaterThan(0));
    expect(Costs.isMaxed(s.chips[0], UpgradeId.cores), isTrue);

    final t = GameState.newGame();
    final one = Costs.upgradeCost(t.chips[0], UpgradeId.fan, t.research);
    t.cash = one * 2.5;
    final n = Bulk.buy(t, 0, UpgradeId.fan, const BuyMode.max());
    expect(n, inInclusiveRange(1, 2));
    expect(t.cash, greaterThanOrEqualTo(0));
  });

  test('target level raises each upgrade up to that level and then shows done', () {
    final s = GameState.newGame()..cash = 1e12;
    expect(Bulk.buy(s, 0, UpgradeId.uplink, const BuyMode.target(20)), 20);
    expect(s.chips[0].uplinkLv, 20);
    final p = Preview.of(s, 0, UpgradeId.uplink, mode: const BuyMode.target(20));
    expect(p.levels, 0);
    expect(Bulk.buy(s, 0, UpgradeId.uplink, const BuyMode.target(20)), 0);
    expect(Preview.of(s, 0, UpgradeId.uplink, mode: const BuyMode.target(25)).levels, 5);
  });

  test('unlimited money: free buys for a minute, then real cash + income comes back', () {
    final s = GameState.newGame()..cash = 1000;
    Unlimited.activate(s);
    expect(s.unlimitedActive, isTrue);
    expect(Bulk.buy(s, 0, UpgradeId.clock, const BuyMode.count(200)), 200);
    Simulator.step(s, 1);
    expect(s.cash, Balance.unlimitedCash, reason: 'topped up again');
    final life = s.lifetimeEarned;
    for (var i = 0; i < 70; i++) {
      Simulator.step(s, 1);
    }
    expect(s.unlimitedActive, isFalse);
    expect(s.cash, closeTo(1000 + (s.lifetimeEarned - life) + (life - 0), 1e-6));
    expect(s.chips[0].selected.clockLv, 200, reason: 'what was bought stays');
    final j = GameState.fromJson(s.toJson());
    expect(j.unlimitedActive, isFalse);
  });

  test('Lab set level: research keeps going to the target, paying per level', () {
    final s = GameState.newGame()..cash = 1e12;
    final target = Bulk.researchTarget(0, Balance.researchMaxLevel, const BuyMode.count(10));
    expect(target, 10);
    expect(Actions.startResearch(s, ResearchId.tokenPricing, target: target), isTrue);
    for (var i = 0; i < 20000 && s.research.level(ResearchId.tokenPricing) < 10; i++) {
      Simulator.step(s, 5);
    }
    expect(s.research.level(ResearchId.tokenPricing), 10);
    expect(s.research.active, isEmpty);
    expect(Bulk.researchTarget(3, 50, const BuyMode.max()), 50);
    expect(Bulk.researchTarget(3, 50, const BuyMode.target(7)), 7);
  });
}
