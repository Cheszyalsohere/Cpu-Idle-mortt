import 'dart:convert';
import 'package:silicon_rise/core/balance.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/research.dart';
import 'package:silicon_rise/core/sim/simulator.dart';

import 'helpers.dart';

void main() {
  test('JSON round-trip keeps every field', () {
    final s = midGame7nm()
      ..gems = 77
      ..pendingOffline = 1234.5
      ..bestMinuteTok = 9999
      ..lastSeenMs = 1700000000000
      ..building = BuildState(1, 321);
    s.boostRemaining[BoostType.jobs] = 120;
    s.research.levels[ResearchId.promptCache] = 3;
    s.research.slots = 2;
    s.research.active.add(ActiveResearch(ResearchId.undervolting, 45));
    Simulator.step(s, 1); // fill queue/throttle state too

    final text = jsonEncode(s.toJson());
    final back = GameState.fromJson(jsonDecode(text) as Map<String, dynamic>);
    expect(jsonEncode(back.toJson()), text);
  });

  test('migrates a version 0 save', () {
    final v0 = <String, dynamic>{
      'cash': 321.0,
      'gems': 5,
      'lastSeen': '2026-01-01T00:00:00.000Z',
      'chips': [
        {'node': 'n7', 'unlocked': true, 'cores': 6, 'uplinkLv': 2, 'contractIndex': 3},
      ],
    };
    final s = GameState.fromJson(v0);
    expect(s.saveVersion, GameState.currentSaveVersion);
    expect(s.cash, 321);
    expect(s.gems, 5);
    expect(s.chips.length, NodeType.values.length);
    expect(s.chips[0].clusters.single.cores, 6);
    expect(s.chips[0].uplinkLv, 2);
    expect(s.chips[0].contractIndex, 3);
    expect(s.chips[1].unlocked, isFalse);
    expect(s.lastSeenMs, DateTime.utc(2026).millisecondsSinceEpoch);
    expect(s.research.slots, 1);
  });

  test('new game defaults', () {
    final s = GameState.newGame();
    expect(s.cash, 50);
    expect(s.chips.where((c) => c.unlocked).length, 1);
    expect(s.chips[0].clusters.single.cores, 2);
  });
}
