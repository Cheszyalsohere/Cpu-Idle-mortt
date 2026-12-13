// Jobs: 10 steps per chip, some steps are a choice between two jobs (CLAUDE.md 6.9).
// Client names are our own inventions.

import 'dart:math' as math;

import '../balance.dart';

enum PerkType { pay, jobSpeed, offline, buildTime, gems }

class JobDef {
  const JobDef(this.name, this.perk, this.value);
  final String name;
  final PerkType perk;

  /// Fraction for pay/jobSpeed/offline/buildTime (0.10 = 10%), count for gems.
  final double value;
}

/// One step of the job path: one job, or two to choose from.
class JobStep {
  const JobStep(this.options);
  final List<JobDef> options;
  bool get isChoice => options.length > 1;
}

abstract final class Jobs {
  /// Perk pattern shared by all nodes; names differ per node.
  static const _perks = <List<(PerkType, double)>>[
    [(PerkType.pay, 0.10)],
    [(PerkType.gems, 20)],
    [(PerkType.jobSpeed, 0.10), (PerkType.offline, 0.40)],
    [(PerkType.pay, 0.10)],
    [(PerkType.buildTime, 0.15), (PerkType.gems, 40)],
    [(PerkType.pay, 0.15)],
    [(PerkType.jobSpeed, 0.10), (PerkType.pay, 0.10)],
    [(PerkType.offline, 0.40)],
    [(PerkType.buildTime, 0.15), (PerkType.gems, 40)],
    [(PerkType.pay, 0.15)],
  ];

  static const _names = <NodeType, List<String>>{
    NodeType.n7: [
      'Kopi Kilat', 'Pixelpasar', 'Warung Data', 'Lumbung Chat', 'Tiketin', 'Ruang Baca', 'Sinyal Desa',
      'Mesin Resep', 'Kurir Kata', 'Kampus Pintar', 'Laut Logistik', 'Studio Suara', 'Arsip Kota', 'Bengkel Bot',
    ],
    NodeType.n5: [
      'Orbitly', 'Nimbus Desk', 'Fernvale', 'Quarkly', 'Brightloom', 'Tidewell', 'Copperleaf',
      'Saltmarsh', 'Ironpine', 'Velvetbyte', 'Glasswing', 'Hollowpeak', 'Driftcode', 'Starbridge',
    ],
    NodeType.n3: [
      'Aurora Grid', 'Basalt Labs', 'Cinder Health', 'Dune Mobility', 'Ember Finance', 'Fjord Media',
      'Garnet Games', 'Harbor Legal', 'Indigo Retail', 'Juniper Bio', 'Kestrel Air', 'Lantern Edu',
      'Monsoon Agri', 'Nova Civic',
    ],
    NodeType.n2: [
      'Obsidian', 'Prism Bank', 'Quasar Rail', 'Rookery', 'Sable Space', 'Tundra Power', 'Umbra Sec',
      'Vanta Health', 'Willow Gov', 'Xenon Lab', 'Yarrow', 'Zephyr Net', 'Atlas Port', 'Beacon World',
    ],
    NodeType.gpu: [
      'Galaksi Render', 'Hujan Model', 'Kilau Vision', 'Lensa Medis', 'Mimpi Studio', 'Nadi Genom',
      'Ombak Cuaca', 'Pelita Riset', 'Rimba Robot', 'Samudra Sim', 'Tenun Bahasa', 'Ufuk Auto',
      'Varia Game', 'Wahana XR',
    ],
    NodeType.rack: [
      'Arus Kargo', 'Bayu Mobil', 'Cakra Pay', 'Dermaga Data', 'Elang Satelit', 'Fajar Klinik',
      'Gelora Liga', 'Halo Kota', 'Intan Asuransi', 'Jala Nelayan', 'Kompas Peta', 'Lentera Sekolah',
      'Mega Pasar', 'Nusa Energi',
    ],
    NodeType.hall: [
      'Awan Nasional', 'Bumi Riset', 'Cahaya Media', 'Delta Bank', 'Ekspres Logistik', 'Fondasi Kesehatan',
      'Garuda Sains', 'Hutan Data', 'Ibu Kota Pintar', 'Jagat Bahasa', 'Kelana Mobil', 'Langit Cuaca',
      'Mercu Energi', 'Nadi Bangsa',
    ],
  };

  static List<JobStep> path(NodeType node) {
    final names = _names[node]!;
    var n = 0;
    return [
      for (final step in _perks)
        JobStep([for (final (perk, v) in step) JobDef(names[n++], perk, v)]),
    ];
  }

  /// Requests that must be served to finish job [step] on [node].
  static double target(NodeType node, int step) =>
      Balance.spec(node).jobBase * math.pow(Balance.jobGrowth, step);
}
