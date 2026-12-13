import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/economy/prestige.dart';
import 'package:silicon_rise/core/models/collection.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/prestige.dart';
import 'package:silicon_rise/core/models/research.dart';
import 'package:silicon_rise/core/sim/simulator.dart';

GameState ready({double runEarned = 1e9}) {
  final s = GameState.newGame();
  s.chips[1].unlocked = true;
  s.chips[2].unlocked = true;
  s.chips[0].clusters[0].cores = 12;
  s.chips[0].contractIndex = 10;
  s.prestige.runEarned = runEarned;
  s.cash = 5e8;
  return s;
}

void main() {
  test('P = floor(sqrt(runEarned / 1e7))', () {
    expect(Prestige.pGain(ready(runEarned: 1e9)), 10);
    expect(Prestige.pGain(ready(runEarned: 1e11)), 100);
    expect(Prestige.pGain(ready(runEarned: 1e13)), 1000);
    expect(Prestige.pGain(ready(runEarned: 3e9)), 17);
  });

  test('release needs 3nm and releaseMin, which grows ×4 per version', () {
    final s = ready(runEarned: 9.9e8);
    expect(Prestige.canRelease(s), isFalse);
    s.prestige.runEarned = 1e9;
    expect(Prestige.canRelease(s), isTrue);
    s.chips[2].unlocked = false;
    expect(Prestige.canRelease(s), isFalse);
    s.prestige.modelVersion = 3;
    expect(Prestige.releaseMin(s), 16e9);
  });

  test('release resets the rig and keeps research, gems, cards, bench, boosts', () {
    final s = ready()
      ..gems = 77
      ..bestMinuteTok = 5000
      ..lifetimeEarned = 2e9;
    s.research.levels[ResearchId.tokenPricing] = 4;
    s.collection.owned['k_reza'] = 2;
    s.boostRemaining[BoostType.income] = 600;
    s.building = BuildState(3, 100);
    s.activeChip = 2;

    expect(Prestige.release(s), 10);
    expect(s.prestige.modelVersion, 2);
    expect(s.prestige.parameters, 10);
    expect(s.prestige.runEarned, 0);
    expect(s.cash, Balance.startCash);
    expect(s.building, isNull);
    expect(s.activeChip, 0);
    expect([for (final c in s.chips) c.unlocked], [true, for (var i = 1; i < NodeType.values.length; i++) false]);
    expect(s.chips[0].clusters.single.cores, Balance.startCores);
    expect(s.chips[0].contractIndex, 0);
    // Kept.
    expect(s.gems, 77);
    expect(s.bestMinuteTok, 5000);
    expect(s.lifetimeEarned, 2e9);
    expect(s.research.level(ResearchId.tokenPricing), 4);
    expect(s.collection.owned['k_reza'], 2);
    expect(s.collection.chipCrew[0][CrewSlot.cores], 'k_reza');
    expect(s.boostRemaining[BoostType.income], 600);
    expect(Prestige.release(s), 0, reason: 'cannot release again right away');
  });

  test('P upgrades: cost grows, max level, and each effect applies', () {
    final s = GameState.newGame();
    s.prestige.parameters = 1000;
    expect(Prestige.cost(s, PrestigeId.modelScale), 1);
    Prestige.buy(s, PrestigeId.modelScale);
    expect(Prestige.cost(s, PrestigeId.modelScale), 2); // ceil(1.35)
    final bill = Simulator.billingPerTok(s, 0);
    Prestige.buy(s, PrestigeId.modelScale);
    expect(Simulator.billingPerTok(s, 0), closeTo(bill / 1.1 * 1.2, 1e-12));

    Prestige.buy(s, PrestigeId.seedFunding);
    expect(Prestige.startCash(s), 1e4);
    Prestige.buy(s, PrestigeId.headStart);
    expect(Prestige.buy(s, PrestigeId.headStart), isFalse, reason: 'max 1');
    for (var i = 0; i < 12; i++) {
      Prestige.buy(s, PrestigeId.fastFab);
    }
    expect(Prestige.level(s, PrestigeId.fastFab), 10);
    expect(Prestige.buildTimeMult(s), closeTo(0.5, 1e-9));
    Prestige.buy(s, PrestigeId.longContext);
    expect(Prestige.offlineCapSeconds(s), s.research.offlineCapSeconds + 3600);

    // Head start: chips start (and get built) with 2 clusters.
    s.chips[2].unlocked = true;
    s.prestige.runEarned = 1e9;
    Prestige.release(s);
    expect(s.chips[0].clusters.length, 2);
    s.building = BuildState(1, 1);
    Simulator.step(s, 2);
    expect(s.chips[1].clusters.length, 2);
  });

  test('auto-upgrade buys the cheapest bottleneck fix only once unlocked and on', () {
    final s = GameState.newGame()..cash = 1000;
    final snap = Simulator.step(s, 0.1);
    expect(Prestige.autoUpgrade(s, snap), 0, reason: 'locked');
    s.prestige.levels[PrestigeId.autoTuner] = 1;
    final before = s.chips[0].clusters[0].cores;
    expect(Prestige.autoUpgrade(s, snap), 1);
    expect(s.chips[0].clusters[0].cores, before + 1, reason: 'compute-bound: cores is the cheapest fix');
    s.prestige.autoUpgrade = false;
    expect(Prestige.autoUpgrade(s, snap), 0);
  });

  test('prestige survives a save round-trip', () {
    final s = GameState.newGame();
    s.prestige
      ..modelVersion = 3
      ..parameters = 12
      ..runEarned = 4e8
      ..autoUpgrade = false
      ..levels[PrestigeId.jobBoost] = 2;
    final r = GameState.fromJson(s.toJson()).prestige;
    expect(r.modelVersion, 3);
    expect(r.parameters, 12);
    expect(r.runEarned, 4e8);
    expect(r.autoUpgrade, isFalse);
    expect(r.level(PrestigeId.jobBoost), 2);
  });

  test('income counts toward runEarned', () {
    final s = GameState.newGame();
    Simulator.step(s, 10);
    expect(s.prestige.runEarned, greaterThan(0));
    expect(s.prestige.runEarned, closeTo(s.lifetimeEarned, 1e-9));
  });
}
