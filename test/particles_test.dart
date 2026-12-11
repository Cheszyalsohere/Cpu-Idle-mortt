import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/sim/simulator.dart';
import 'package:silicon_rise/game/layout.dart';
import 'package:silicon_rise/game/particles/packet_system.dart';
import 'package:silicon_rise/game/particles/polyline.dart';
import 'package:silicon_rise/game/rig_frame.dart';
import 'package:silicon_rise/state/game_controller.dart';
import 'package:silicon_rise/core/sim/status.dart';

void main() {
  test('polyline: length and points along segments', () {
    final p = Polyline(const [Offset(0, 0), Offset(10, 0), Offset(10, 10)]);
    final out = [0.0, 0.0];
    expect(p.length, 20);
    p.pointAt(0, out);
    expect(out, [0, 0]);
    p.pointAt(0.25, out);
    expect(out, [5, 0]);
    p.pointAt(0.75, out);
    expect(out, [10, 5]);
    p.pointAt(1, out);
    expect(out, [10, 10]);
  });

  RigFrame frameFor(GameState s) {
    final snap = Simulator.step(s, 0.1);
    return RigFrame.of(GameView(s: s, snap: snap, status: RigStatus.balance, rev: 0));
  }

  test('packets spawn from sim rates, stay inside the pool cap, and expire', () {
    final s = GameState.newGame();
    final l = RigLayout.of(const Size(366, 410));
    final sys = PacketSystem()..ensurePaths(l, 1);
    sys.setRates(frameFor(s));
    for (var i = 0; i < 60; i++) {
      sys.update(1 / 60);
    }
    expect(sys.activeCount, greaterThan(0));

    // Absurd rates: never more than the pool.
    for (final e in sys.emitters) {
      e.rate = 1000;
    }
    for (var i = 0; i < 120; i++) {
      sys.update(1 / 60);
      expect(sys.activeCount, lessThanOrEqualTo(PacketSystem.maxActive));
    }
    expect(sys.activeCount, PacketSystem.maxActive);

    // Rates off → everything finishes its path.
    for (final e in sys.emitters) {
      e.rate = 0;
    }
    for (var i = 0; i < 60 * 10; i++) {
      sys.update(1 / 60);
    }
    expect(sys.activeCount, 0);
  });

  test('no rejected dots when nothing is rejected; paths rebuild per cluster count', () {
    final s = GameState.newGame();
    final l = RigLayout.of(const Size(366, 410));
    final sys = PacketSystem()..ensurePaths(l, 1);
    final f = frameFor(s);
    sys.setRates(f);
    final rejected = sys.emitters.firstWhere((e) => e.kind == PacketKind.rejected);
    expect(rejected.rate, f.rejected > 0.01 ? greaterThan(0) : 0);

    final tokenPaths1 = sys.emitters.where((e) => e.kind == PacketKind.token).length;
    sys.ensurePaths(l, 3);
    expect(tokenPaths1, 1);
    expect(sys.emitters.where((e) => e.kind == PacketKind.token).length, 3);
  });
}
