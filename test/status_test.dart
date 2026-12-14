import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/economy/preview.dart';
import 'package:silicon_rise/core/economy/shop.dart';
import 'package:silicon_rise/core/models/cluster_state.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/upgrade.dart';
import 'package:silicon_rise/core/sim/simulator.dart';
import 'package:silicon_rise/core/sim/status.dart';

void main() {
  group('status monitor', () {
    test('fresh rig: queue overflows → DROPS, then BALANCE once compute fits', () {
      final s = GameState.newGame();
      s.chips[0].fixedDemand = 8;
      for (var i = 0; i < 10; i++) {
        Simulator.step(s, 1);
      }
      expect(Status.of(Simulator.step(s, 1).forChip(0)!), RigStatus.drops);

      s.chips[0].clusters[0] = ClusterState(cores: 12, hbmLv: 3);
      s.chips[0].queueFill = 0;
      expect(Status.of(Simulator.step(s, 1).forChip(0)!), RigStatus.balance);
    });

    test('power beats thermal beats others', () {
      final s = GameState.newGame();
      s.chips[0]
        ..clusters[0] = ClusterState(cores: 16, clockLv: 10, hbmLv: 20)
        ..fixedDemand = 12.5;
      expect(Status.of(Simulator.step(s, 0.1).forChip(0)!), RigStatus.power);
    });

    test('users bursting does not change the status; balanced stages read BALANCE', () {
    final s = GameState.newGame();
    s.chips[0]
      ..clusters[0] = ClusterState(cores: 12, hbmLv: 3)
      ..fanLv = 4;
    final seen = <RigStatus>{};
    for (var t = 0; t < 600; t++) {
      seen.add(Status.of(Simulator.step(s, 1).forChip(0)!));
    }
    expect(seen, {RigStatus.balance}, reason: 'uplink 10 req/s vs compute ~10.3 req/s: within 20%');
  });

  test('debouncer holds a new status for 3 s before switching', () {
      final d = StatusDebouncer();
      expect(d.update(RigStatus.compute, 0.1), RigStatus.compute);
      for (var i = 0; i < 29; i++) {
        expect(d.update(RigStatus.balance, 0.1), RigStatus.compute);
      }
      expect(d.update(RigStatus.balance, 0.1), RigStatus.balance);
    });

    test('every status has text and a tab or none', () {
      for (final st in RigStatus.values) {
        expect(Status.label(st), isNotEmpty);
        expect(Status.advice(st), isNotEmpty);
        expect(Status.tabOf(st) == null, st == RigStatus.balance);
      }
    });
  });

  test('preview shows current → next and does not change the real state', () {
    final s = GameState.newGame();
    final p = Preview.of(s, 0, UpgradeId.clock);
    expect(p.current, 1.0);
    expect(p.next, closeTo(1.0 + Balance.spec(NodeType.n7).clockStep, 1e-9));
    expect(p.price, closeTo(40 * Balance.upgradePriceMult, 1e-9));
    expect(s.chips[0].selected.clockLv, 0);
    expect(s.cash, 50);

    s.chips[0].selected.cores = 16;
    expect(Preview.of(s, 0, UpgradeId.cores).maxed, isTrue);
    expect(Preview.of(s, 0, UpgradeId.cores).next, isNull);
    expect(Preview.tabVisible(s, 0, UpgradeTab.npu), isFalse);
  });

  test('free shop: money pack uses total income with a minimum, boosts fill to 60 min', () {
    final s = GameState.newGame();
    expect(Shop.moneyPackValue(0, 0), 1000);
    expect(Shop.moneyPackValue(1, 100), 360000);
    expect(Shop.moneyPackValue(3, 100), 100 * (100 * 60), reason: '100× income per minute');
    Shop.claimMoney(s, 0, 0);
    expect(s.cash, 1050);
    Shop.claimGems(s, 2);
    expect(s.gems, 5000);
    Shop.fillBoosts(s);
    for (final t in BoostType.values) {
      expect(s.boostRemaining[t], 3600);
    }
  });

  test('zero-length step changes nothing and has no NaN', () {
    final s = GameState.newGame()..chips[0].queueFill = 8;
    final cash = s.cash;
    final snap = Simulator.step(s, 0).forChip(0)!;
    expect(s.cash, cash);
    expect(s.chips[0].queueFill, 8);
    expect(snap.rejectedQueue.isNaN, isFalse);
    expect(snap.servedReq.isNaN, isFalse);
  });
}
