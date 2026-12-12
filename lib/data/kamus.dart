import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One Kamus Rig entry (CLAUDE.md 9), loaded from assets/data/kamus.json.
class KamusEntry {
  const KamusEntry({
    required this.id,
    required this.group,
    required this.name,
    required this.riskLabel,
    required this.game,
    required this.real,
    required this.risk,
    required this.tip,
  });

  factory KamusEntry.fromJson(Map<String, dynamic> j) => KamusEntry(
        id: j['id'] as String,
        group: j['group'] as String,
        name: j['name'] as String,
        riskLabel: j['riskLabel'] as String,
        game: j['game'] as String,
        real: j['real'] as String,
        risk: j['risk'] as String,
        tip: j['tip'] as String,
      );

  final String id, group, name, riskLabel, game, real, risk, tip;
}

class Kamus {
  Kamus(this.entries);

  factory Kamus.parse(String json) =>
      Kamus([for (final e in jsonDecode(json) as List) KamusEntry.fromJson(e as Map<String, dynamic>)]);

  /// Group chips, in display order.
  static const groups = ['ingress', 'compute', 'memory', 'power', 'thermal', 'konsep'];

  static String groupLabel(String g) => switch (g) {
        'ingress' => 'Ingress',
        'compute' => 'Compute',
        'memory' => 'Memory',
        'power' => 'Power',
        'thermal' => 'Thermal',
        _ => 'Konsep',
      };

  final List<KamusEntry> entries;

  KamusEntry? byId(String id) {
    for (final e in entries) {
      if (e.id == id) return e;
    }
    return null;
  }

  List<KamusEntry> inGroup(String g) => [for (final e in entries) if (e.group == g) e];
}

const kamusAsset = 'assets/data/kamus.json';

final kamusProvider = FutureProvider<Kamus>((ref) async => Kamus.parse(await rootBundle.loadString(kamusAsset)));
