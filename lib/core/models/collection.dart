// Collection: crew and model cards (CLAUDE.md 6.15). Pure Dart.
// All names are made up for this game; none refer to real people or products.

import '../balance.dart';

/// The six crew slots of a chip; each boosts one upgrade.
enum CrewSlot {
  cores('CORES'),
  clock('CLOCK'),
  memory('MEMORY'),
  cooling('COOLING'),
  power('POWER'),
  uplink('UPLINK');

  const CrewSlot(this.label);
  final String label;
}

enum CrewFamily {
  kernel('Kernel Engineers', 'COMPUTE'),
  thermal('Thermal Ops', 'THERMAL'),
  net('Net Ops', 'INGRESS');

  const CrewFamily(this.label, this.subsystem);
  final String label;
  final String subsystem;
}

enum Rarity {
  common('BIASA'),
  rare('LANGKA'),
  epic('EPIK'),
  legendary('LEGENDA');

  const Rarity(this.label);
  final String label;
}

/// A card in the catalog. [slot] and [family] are null for model cards.
class CardDef {
  const CardDef(this.id, this.name, this.role, this.rarity, {this.slot, this.family});
  final String id;
  final String name;
  final String role;
  final Rarity rarity;
  final CrewSlot? slot;
  final CrewFamily? family;
  bool get isModel => slot == null;
}

abstract final class CardCatalog {
  static const _k = CrewFamily.kernel, _t = CrewFamily.thermal, _n = CrewFamily.net;
  static const _c = Rarity.common, _r = Rarity.rare, _e = Rarity.epic, _l = Rarity.legendary;

  static const crew = <CardDef>[
    // Kernel Engineers · Compute
    CardDef('k_dimas', 'Dimas Arta', 'Thread Wrangler', _c, slot: CrewSlot.cores, family: _k),
    CardDef('k_lusi', 'Lusi Wenda', 'Loop Unroller', _c, slot: CrewSlot.clock, family: _k),
    CardDef('k_bagas', 'Bagas Riyo', 'Cache Whisperer', _c, slot: CrewSlot.cores, family: _k),
    CardDef('k_niken', 'Niken Sari', 'Branch Predictor', _c, slot: CrewSlot.clock, family: _k),
    CardDef('k_yoga', 'Yoga Pratam', 'SIMD Tamer', _r, slot: CrewSlot.cores, family: _k),
    CardDef('k_mira', 'Mira Kalista', 'Overclock Lead', _r, slot: CrewSlot.clock, family: _k),
    CardDef('k_teo', 'Teo Halim', 'Scheduler Guru', _r, slot: CrewSlot.cores, family: _k),
    CardDef('k_ayu', 'Ayu Lintang', 'Silicon Tuner', _e, slot: CrewSlot.clock, family: _k),
    CardDef('k_reza', 'Reza Mahendra', 'Kernel Architect', _e, slot: CrewSlot.cores, family: _k),
    CardDef('k_sekar', 'Sekar Ningrum', 'Chief of Cycles', _l, slot: CrewSlot.clock, family: _k),
    // Thermal Ops · Thermal
    CardDef('t_bima', 'Bima Satya', 'Fan Wrangler', _c, slot: CrewSlot.cooling, family: _t),
    CardDef('t_wulan', 'Wulan Dari', 'Cable Tidier', _c, slot: CrewSlot.power, family: _t),
    CardDef('t_galih', 'Galih Prakoso', 'Paste Applier', _c, slot: CrewSlot.cooling, family: _t),
    CardDef('t_intan', 'Intan Puspa', 'Rail Watcher', _c, slot: CrewSlot.power, family: _t),
    CardDef('t_rangga', 'Rangga Adi', 'Airflow Mapper', _r, slot: CrewSlot.cooling, family: _t),
    CardDef('t_citra', 'Citra Ayunda', 'PSU Medic', _r, slot: CrewSlot.power, family: _t),
    CardDef('t_hendra', 'Hendra Wijaya', 'Coolant Chemist', _r, slot: CrewSlot.cooling, family: _t),
    CardDef('t_laras', 'Laras Kirana', 'Grid Negotiator', _e, slot: CrewSlot.power, family: _t),
    CardDef('t_fajar', 'Fajar Nugroho', 'Immersion Diver', _e, slot: CrewSlot.cooling, family: _t),
    CardDef('t_ratna', 'Ratna Dewanti', 'Head of Heat', _l, slot: CrewSlot.power, family: _t),
    // Net Ops · Ingress
    CardDef('n_eko', 'Eko Saputra', 'Packet Sorter', _c, slot: CrewSlot.uplink, family: _n),
    CardDef('n_putri', 'Putri Amelia', 'Buffer Keeper', _c, slot: CrewSlot.memory, family: _n),
    CardDef('n_arif', 'Arif Budiman', 'Port Opener', _c, slot: CrewSlot.uplink, family: _n),
    CardDef('n_salsa', 'Salsa Nabila', 'Bus Driver', _c, slot: CrewSlot.memory, family: _n),
    CardDef('n_dewa', 'Dewa Kusuma', 'Route Planner', _r, slot: CrewSlot.uplink, family: _n),
    CardDef('n_maya', 'Maya Anggita', 'Stack Builder', _r, slot: CrewSlot.memory, family: _n),
    CardDef('n_ilham', 'Ilham Fauzi', 'Rate Limiter', _r, slot: CrewSlot.uplink, family: _n),
    CardDef('n_tika', 'Tika Rahma', 'Bandwidth Broker', _e, slot: CrewSlot.memory, family: _n),
    CardDef('n_bayu', 'Bayu Samudra', 'Edge Captain', _e, slot: CrewSlot.uplink, family: _n),
    CardDef('n_anggun', 'Anggun Pertiwi', 'Lord of Lanes', _l, slot: CrewSlot.memory, family: _n),
  ];

  static const models = <CardDef>[
    CardDef('m_tirta', 'Tirta 1B', 'model kecil, cepat', _c),
    CardDef('m_kenari', 'Kenari 3B', 'model obrolan', _c),
    CardDef('m_lentera', 'Lentera 8B', 'model serbaguna', _c),
    CardDef('m_nusa', 'Nusa 13B', 'model multibahasa', _r),
    CardDef('m_awan', 'Awan Vision', 'model gambar', _r),
    CardDef('m_rimba', 'Rimba 70B', 'model penalaran', _e),
    CardDef('m_samudra', 'Samudra Code', 'model kode', _e),
    CardDef('m_bintang', 'Bintang 1T', 'model frontier', _l),
  ];

  static final all = [...crew, ...models];
  static final _byId = {for (final c in all) c.id: c};
  static CardDef byId(String id) => _byId[id]!;
  static CardDef? tryId(String id) => _byId[id];
  static List<CardDef> family(CrewFamily f) => [
    for (final c in crew)
      if (c.family == f) c,
  ];
}

/// Cards owned and where crew is placed. Saved with the game.
class CollectionState {
  CollectionState({
    Map<String, int>? owned,
    List<Map<CrewSlot, String>>? chipCrew,
    List<bool>? autoCrew,
    List<String?>? squad,
    List<String>? headhunt,
  }) : owned = owned ?? {},
       chipCrew = chipCrew ?? [for (var i = 0; i < NodeType.values.length; i++) <CrewSlot, String>{}],
       autoCrew = autoCrew ?? List<bool>.filled(NodeType.values.length, true),
       squad = squad ?? List<String?>.filled(Balance.squadSlots, null),
       headhunt = headhunt ?? [];

  /// Card id → copies owned. Copies above 1 raise the card level (max [Balance.cardMaxLevel]).
  final Map<String, int> owned;

  /// Per chip index: crew card in each slot.
  final List<Map<CrewSlot, String>> chipCrew;

  /// Per chip index: AUTO picks the best crew for each slot.
  final List<bool> autoCrew;
  final List<String?> squad;

  /// Current Headhunt candidates (crew ids).
  final List<String> headhunt;

  CollectionState copy() => CollectionState(
    owned: Map.of(owned),
    chipCrew: [for (final m in chipCrew) Map.of(m)],
    autoCrew: List.of(autoCrew),
    squad: List.of(squad),
    headhunt: List.of(headhunt),
  );

  Map<String, dynamic> toJson() => {
    'owned': owned,
    'chipCrew': [
      for (final m in chipCrew) {for (final e in m.entries) e.key.name: e.value},
    ],
    'autoCrew': autoCrew,
    'squad': squad,
    'headhunt': headhunt,
  };

  static CollectionState fromJson(Map<String, dynamic> j) {
    bool known(Object? id) => id is String && CardCatalog.tryId(id) != null;
    final crew = (j['chipCrew'] as List<dynamic>? ?? const []);
    final auto = (j['autoCrew'] as List<dynamic>? ?? const []);
    final squad = (j['squad'] as List<dynamic>? ?? const []);
    return CollectionState(
      owned: {
        for (final e in (j['owned'] as Map<String, dynamic>? ?? const {}).entries)
          if (known(e.key)) e.key: (e.value as num).toInt(),
      },
      chipCrew: [
        for (var i = 0; i < NodeType.values.length; i++)
          {
            if (i < crew.length)
              for (final e in (crew[i] as Map<String, dynamic>).entries)
                if (CrewSlot.values.any((s) => s.name == e.key) && known(e.value))
                  CrewSlot.values.byName(e.key): e.value as String,
          },
      ],
      autoCrew: [for (var i = 0; i < NodeType.values.length; i++) i < auto.length ? auto[i] as bool : true],
      squad: [
        for (var i = 0; i < Balance.squadSlots; i++) i < squad.length && known(squad[i]) ? squad[i] as String : null,
      ],
      headhunt: [
        for (final id in (j['headhunt'] as List<dynamic>? ?? const []))
          if (known(id)) id as String,
      ],
    );
  }
}
