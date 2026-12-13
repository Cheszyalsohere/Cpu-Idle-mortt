import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/sim/status.dart';
import 'package:silicon_rise/data/kamus.dart';

void main() {
  final kamus = Kamus.parse(File(kamusAsset).readAsStringSync());

  test('kamus.json has every entry from the spec, in known groups', () {
    expect(kamus.entries, hasLength(23));
    expect(kamus.entries.map((e) => e.id).toSet(), hasLength(23), reason: 'ids are unique');
    for (final e in kamus.entries) {
      expect(Kamus.groups, contains(e.group), reason: e.id);
      for (final t in [e.name, e.riskLabel, e.game, e.real, e.risk, e.tip]) {
        expect(t.trim(), isNotEmpty, reason: e.id);
      }
    }
    for (final g in Kamus.groups) {
      expect(kamus.inGroup(g), isNotEmpty, reason: g);
    }
  });

  test('every entry the UI opens exists', () {
    const fromRig = ['clock', 'hbm', 'psu', 'tokenizer', 'queue', 'users', 'radiator', 'fan', 'cluster', 'billing'];
    for (final id in [
      ...fromRig,
      'vram',
      for (final s in RigStatus.values) Status.kamusId(s),
      for (final s in RigStatus.values) Status.kamusId(s, NodeType.gpu),
    ]) {
      expect(kamus.byId(id), isNotNull, reason: id);
    }
  });
}
