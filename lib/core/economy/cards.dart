// Collection rules (CLAUDE.md 6.15): packs, headhunt, crew placement and bonuses. Pure Dart.

import 'dart:math' as math;

import '../balance.dart';
import '../models/collection.dart';
import '../models/game_state.dart';

/// One card drawn from a pack or hired.
class CardDraw {
  const CardDraw(this.card, {required this.isNew, required this.level});
  final CardDef card;
  final bool isNew;
  final int level;
}

abstract final class Cards {
  // --- levels & bonuses ---

  static int copies(GameState s, String id) => s.collection.owned[id] ?? 0;

  static int level(GameState s, String id) => math.min(copies(s, id), Balance.cardMaxLevel);

  static double _levelMult(int lv) => lv <= 0 ? 0 : 1 + Balance.cardLevelStep * (lv - 1);

  /// Bonus of a crew card when placed in its matching chip slot.
  static double crewBonus(GameState s, String id) =>
      Balance.crewSlotBonus[CardCatalog.byId(id).rarity.index] * _levelMult(level(s, id));

  /// Bonus of a crew card in the squad (income, all chips).
  static double squadCardBonus(GameState s, String id) =>
      Balance.squadBonus[CardCatalog.byId(id).rarity.index] * _levelMult(level(s, id));

  static double modelCardBonus(GameState s, String id) =>
      Balance.modelBonus[CardCatalog.byId(id).rarity.index] * _levelMult(level(s, id));

  /// Multiplier for [slot] on chip [chip] from the crew placed there (1 = none).
  static double slotMult(GameState s, int chip, CrewSlot slot) {
    if (chip < 0 || chip >= s.collection.chipCrew.length) return 1;
    final id = s.collection.chipCrew[chip][slot];
    return id == null ? 1 : 1 + crewBonus(s, id);
  }

  static double squadBonus(GameState s) =>
      s.collection.squad.fold(0.0, (a, id) => id == null ? a : a + squadCardBonus(s, id));

  static double modelBonus(GameState s) =>
      CardCatalog.models.fold(0.0, (a, m) => copies(s, m.id) > 0 ? a + modelCardBonus(s, m.id) : a);

  /// Income multiplier from squad and model cards.
  static double payMult(GameState s) => (1 + squadBonus(s)) * (1 + modelBonus(s));

  /// Bench row MODEL CARDS.
  static double modelCardMult(GameState s) => 1 + modelBonus(s);

  static int ownedIn(GameState s, List<CardDef> set) => set.where((c) => copies(s, c.id) > 0).length;

  /// Complete sets: the three crew families and the model set.
  static int completeSets(GameState s) => [
    for (final f in CrewFamily.values) CardCatalog.family(f),
    CardCatalog.models,
  ].where((set) => ownedIn(s, set) == set.length).length;

  /// Bench row KOLEKSI.
  static double collectionMult(GameState s) => 1 + Balance.collectionSetBonus * completeSets(s);

  // --- getting cards ---

  static Rarity _rollRarity(List<double> odds, math.Random rng) {
    var x = rng.nextDouble();
    for (var i = 0; i < odds.length; i++) {
      if (x < odds[i]) return Rarity.values[i];
      x -= odds[i];
    }
    return Rarity.values[odds.lastIndexWhere((o) => o > 0)];
  }

  static CardDef _pick(List<CardDef> pool, Rarity r, math.Random rng) {
    var cands = pool.where((c) => c.rarity == r).toList();
    if (cands.isEmpty) cands = pool;
    return cands[rng.nextInt(cands.length)];
  }

  static CardDraw _add(GameState s, CardDef c) {
    final before = copies(s, c.id);
    s.collection.owned[c.id] = before + 1;
    return CardDraw(c, isNew: before == 0, level: level(s, c.id));
  }

  /// Opens a free pack: adds the cards and refreshes AUTO crew.
  static List<CardDraw> openPack(GameState s, PackKind kind, math.Random rng) {
    final odds = Balance.packOdds[kind]!;
    final draws = <CardDraw>[];
    for (var i = 0; i < Balance.packCards[kind]!; i++) {
      final r = _rollRarity(odds, rng);
      final pool = rng.nextDouble() < Balance.packModelChance ? CardCatalog.models : CardCatalog.crew;
      draws.add(_add(s, _pick(pool, r, rng)));
    }
    autoAssign(s);
    return draws;
  }

  /// New Headhunt candidates (free, any time).
  static void refreshHeadhunt(GameState s, math.Random rng) {
    final h = s.collection.headhunt..clear();
    while (h.length < Balance.headhuntCandidates) {
      final c = _pick(CardCatalog.crew, _rollRarity(Balance.packOdds[PackKind.basic]!, rng), rng);
      if (!h.contains(c.id)) h.add(c.id);
    }
  }

  /// Hires candidate [i]; new candidates appear.
  static CardDraw? hire(GameState s, int i, math.Random rng) {
    if (s.collection.headhunt.isEmpty) refreshHeadhunt(s, rng);
    if (i < 0 || i >= s.collection.headhunt.length) return null;
    final d = _add(s, CardCatalog.byId(s.collection.headhunt[i]));
    refreshHeadhunt(s, rng);
    autoAssign(s);
    return d;
  }

  // --- placement ---

  /// Where a crew card sits: chip index and slot, or squad index.
  static ({int? chip, CrewSlot? slot, int? squad}) placeOf(GameState s, String id) {
    final col = s.collection;
    for (var i = 0; i < col.chipCrew.length; i++) {
      for (final e in col.chipCrew[i].entries) {
        if (e.value == id) return (chip: i, slot: e.key, squad: null);
      }
    }
    final q = col.squad.indexOf(id);
    return (chip: null, slot: null, squad: q < 0 ? null : q);
  }

  static void _unplace(GameState s, String id) {
    for (final m in s.collection.chipCrew) {
      m.removeWhere((_, v) => v == id);
    }
    for (var i = 0; i < s.collection.squad.length; i++) {
      if (s.collection.squad[i] == id) s.collection.squad[i] = null;
    }
  }

  /// Puts crew [id] in [slot] of chip [chip] (or clears it with null). Turns AUTO off for that chip.
  static bool assign(GameState s, int chip, CrewSlot slot, String? id) {
    if (id != null) {
      final c = CardCatalog.tryId(id);
      if (c == null || c.slot != slot || copies(s, id) <= 0) return false;
      _unplace(s, id);
      s.collection.chipCrew[chip][slot] = id;
    } else {
      s.collection.chipCrew[chip].remove(slot);
    }
    s.collection.autoCrew[chip] = false;
    autoAssign(s);
    return true;
  }

  /// Puts crew [id] in squad slot [i] (or clears it with null).
  static bool setSquad(GameState s, int i, String? id) {
    if (i < 0 || i >= s.collection.squad.length) return false;
    if (id != null) {
      final c = CardCatalog.tryId(id);
      if (c == null || c.isModel || copies(s, id) <= 0) return false;
      _unplace(s, id);
    }
    s.collection.squad[i] = id;
    autoAssign(s);
    return true;
  }

  static void setAuto(GameState s, int chip, bool on) {
    s.collection.autoCrew[chip] = on;
    autoAssign(s);
  }

  /// Refills every AUTO chip with the best free crew, newest chip first.
  static void autoAssign(GameState s) {
    final col = s.collection;
    final auto = [
      for (var i = s.chips.length - 1; i >= 0; i--)
        if (i < col.autoCrew.length && col.autoCrew[i] && s.chips[i].unlocked) i,
    ];
    for (final i in auto) {
      col.chipCrew[i].clear();
    }
    final used = <String>{for (final m in col.chipCrew) ...m.values, for (final q in col.squad) ?q};
    for (final i in auto) {
      for (final slot in CrewSlot.values) {
        String? best;
        var bestBonus = 0.0;
        for (final c in CardCatalog.crew) {
          if (c.slot != slot || used.contains(c.id) || copies(s, c.id) <= 0) continue;
          final b = crewBonus(s, c.id);
          if (b > bestBonus) {
            best = c.id;
            bestBonus = b;
          }
        }
        if (best != null) {
          col.chipCrew[i][slot] = best;
          used.add(best);
        }
      }
    }
  }
}
