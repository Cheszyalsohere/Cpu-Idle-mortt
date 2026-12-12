import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/economy/cards.dart';
import 'package:silicon_rise/core/models/collection.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/sim/bench.dart';
import 'package:silicon_rise/core/sim/pipeline.dart';
import 'package:silicon_rise/core/sim/simulator.dart';

void main() {
  GameState fresh() => GameState.newGame();

  test('catalog: 3 families of 10 crew, unique ids, every slot covered', () {
    final ids = CardCatalog.all.map((c) => c.id).toSet();
    expect(ids.length, CardCatalog.all.length);
    for (final f in CrewFamily.values) {
      expect(CardCatalog.family(f).length, 10);
    }
    for (final slot in CrewSlot.values) {
      expect(CardCatalog.crew.where((c) => c.slot == slot), isNotEmpty);
    }
  });

  test('packs give the right count, are seeded, and rare packs have no commons', () {
    final a = fresh(), b = fresh();
    final da = Cards.openPack(a, PackKind.basic, math.Random(7));
    final db = Cards.openPack(b, PackKind.basic, math.Random(7));
    expect(da.length, 3);
    expect(da.map((d) => d.card.id), db.map((d) => d.card.id));
    final rare = Cards.openPack(fresh(), PackKind.rare, math.Random(1));
    expect(rare.length, 5);
    expect(rare.every((d) => d.card.rarity != Rarity.common), isTrue);
  });

  test('duplicates level a card up to the max', () {
    final s = fresh();
    s.collection.owned['k_dimas'] = 9;
    expect(Cards.level(s, 'k_dimas'), Balance.cardMaxLevel);
    expect(Cards.crewBonus(s, 'k_dimas'), closeTo(0.05 * 3, 1e-9));
  });

  test('AUTO puts the best crew in each slot, each card in one place only', () {
    final s = fresh();
    s.collection.owned.addAll({'k_dimas': 1, 'k_reza': 1, 'k_sekar': 1});
    s.chips[1].unlocked = true;
    Cards.autoAssign(s);
    // Newest chip (5nm) gets the best cards first.
    expect(s.collection.chipCrew[1][CrewSlot.cores], 'k_reza');
    expect(s.collection.chipCrew[1][CrewSlot.clock], 'k_sekar');
    expect(s.collection.chipCrew[0][CrewSlot.cores], 'k_dimas');
    expect(s.collection.chipCrew[0][CrewSlot.clock], isNull);
  });

  test('manual placement moves the card and turns AUTO off for that chip', () {
    final s = fresh();
    s.collection.owned.addAll({'k_reza': 1});
    Cards.autoAssign(s);
    expect(s.collection.chipCrew[0][CrewSlot.cores], 'k_reza');
    expect(Cards.setSquad(s, 0, 'k_reza'), isTrue);
    expect(s.collection.squad[0], 'k_reza');
    expect(s.collection.chipCrew[0][CrewSlot.cores], isNull);
    expect(Cards.assign(s, 0, CrewSlot.clock, 'k_reza'), isFalse, reason: 'wrong slot');
    expect(Cards.assign(s, 0, CrewSlot.cores, 'k_reza'), isTrue);
    expect(s.collection.squad[0], isNull);
    expect(s.collection.autoCrew[0], isFalse);
  });

  test('crew raises chip capacity; squad and models raise billing; sets raise Bench', () {
    final s = fresh();
    final base = Pipeline.capacity(s.chips[0], s, throttled: false);
    final bill = Simulator.billingPerTok(s, 0);
    final bench = Bench.mult(s);
    s.collection.owned.addAll({'k_reza': 1, 't_fajar': 1, 'n_eko': 1, 'm_bintang': 1});
    Cards.autoAssign(s);
    Cards.setSquad(s, 0, 'n_eko');
    final cap = Pipeline.capacity(s.chips[0], s, throttled: false);
    expect(cap.clusters[0].computeTok, closeTo(base.clusters[0].computeTok * 1.18, 1e-6));
    expect(cap.uplinkCap, base.uplinkCap, reason: 'n_eko sits in the squad, not the uplink slot');
    expect(Simulator.billingPerTok(s, 0), closeTo(bill * 1.01 * 1.12, 1e-9));
    for (final m in CardCatalog.models) {
      s.collection.owned[m.id] = 1;
    }
    expect(Cards.completeSets(s), 1);
    expect(Bench.mult(s), greaterThan(bench * Cards.modelCardMult(s)));
  });

  test('headhunt: 3 distinct candidates, hiring adds the card and rerolls', () {
    final s = fresh();
    final rng = math.Random(3);
    Cards.refreshHeadhunt(s, rng);
    expect(s.collection.headhunt.toSet().length, 3);
    final id = s.collection.headhunt[1];
    final d = Cards.hire(s, 1, rng)!;
    expect(d.card.id, id);
    expect(Cards.copies(s, id), 1);
    expect(s.collection.headhunt.length, 3);
  });

  test('a built chip gets AUTO crew', () {
    final s = fresh();
    s.collection.owned.addAll({'k_reza': 1});
    Cards.autoAssign(s);
    s.building = BuildState(1, 1);
    Simulator.step(s, 2);
    expect(s.collection.chipCrew[1][CrewSlot.cores], 'k_reza');
  });

  test('collection survives a save round-trip', () {
    final s = fresh();
    Cards.openPack(s, PackKind.rare, math.Random(5));
    Cards.setSquad(s, 2, s.collection.owned.keys.firstWhere((id) => !CardCatalog.byId(id).isModel, orElse: () => ''));
    Cards.setAuto(s, 0, false);
    final r = GameState.fromJson(s.toJson());
    expect(r.collection.owned, s.collection.owned);
    expect(r.collection.squad, s.collection.squad);
    expect(r.collection.chipCrew[0], s.collection.chipCrew[0]);
    expect(r.collection.autoCrew, s.collection.autoCrew);
  });
}
