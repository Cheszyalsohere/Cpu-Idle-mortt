import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/research.dart';
import 'package:silicon_rise/core/sim/offline.dart';
import 'package:silicon_rise/core/sim/simulator.dart';

import 'helpers.dart';

const hourMs = 3600 * 1000;

void main() {
  test('1 h offline (dt=60) ≈ 1 h online (dt=0.1), within 2%', () {
    final online = midGame7nm();
    final offline = online.copy();
    final cash0 = online.cash;

    for (var i = 0; i < 36000; i++) {
      Simulator.step(online, 0.1);
    }
    final onlineEarned = online.cash - cash0;

    offline.lastSeenMs = 0;
    final r = Offline.catchUp(offline, hourMs);
    expect(r.simulatedSeconds, 3600);
    expect(offline.cash, cash0, reason: 'offline money waits in pendingOffline');

    expect(r.earned, closeTo(onlineEarned, onlineEarned * 0.02));
    expect(offline.chips[0].contractIndex, online.chips[0].contractIndex);
  });

  test('offline is capped at 8 h by default', () {
    final s = midGame7nm()..lastSeenMs = 0;
    final r = Offline.catchUp(s, 20 * hourMs);
    expect(r.elapsedSeconds, 20 * 3600);
    expect(r.simulatedSeconds, Balance.offlineBaseCapSeconds);
    expect(s.lastSeenMs, 20 * hourMs);
  });

  test('Offline Window research extends the cap', () {
    final s = midGame7nm()..lastSeenMs = 0;
    s.research.levels[ResearchId.offlineWindow] = 4; // +2 h
    final r = Offline.catchUp(s, 20 * hourMs);
    expect(r.simulatedSeconds, 10 * 3600);
  });

  test('clock moved back is ignored', () {
    final s = midGame7nm()..lastSeenMs = 5 * hourMs;
    final cash0 = s.cash;
    final r = Offline.catchUp(s, 1 * hourMs);
    expect(r.simulatedSeconds, 0);
    expect(r.showWelcomeBack, isFalse);
    expect(s.cash, cash0);
    expect(s.pendingOffline, 0);
    expect(s.lastSeenMs, 1 * hourMs);
  });

  test('research and jobs finish while offline', () {
    final s = midGame7nm()..lastSeenMs = 0;
    s.research.active.add(ActiveResearch(ResearchId.heatsinkDesign, 600));
    final idx0 = s.chips[0].contractIndex;
    final r = Offline.catchUp(s, hourMs);
    expect(s.research.level(ResearchId.heatsinkDesign), 1);
    expect(s.chips[0].contractIndex, greaterThan(idx0));
    expect(r.jobsDone, s.chips[0].contractIndex - idx0);
    expect(r.events.any((e) => e.type == SimEventType.researchDone), isTrue);
  });

  test('chip build finishes offline and the new chip earns for the rest', () {
    final s = midGame7nm()..lastSeenMs = 0;
    s.building = BuildState(1, 600);
    final r = Offline.catchUp(s, hourMs);
    expect(s.chips[1].unlocked, isTrue);
    expect(r.events.any((e) => e.type == SimEventType.chipBuilt && e.chip == 1), isTrue);
  });

  test('boost only counts until it runs out', () {
    final a = midGame7nm()..lastSeenMs = 0;
    final b = a.copy();
    b.boostRemaining[BoostType.income] = 600;
    final ra = Offline.catchUp(a, hourMs);
    final rb = Offline.catchUp(b, hourMs);
    expect(rb.earned, greaterThan(ra.earned));
    expect(rb.earned, lessThan(ra.earned * 1.5), reason: '10 boosted minutes out of 60');
    expect(b.boostActive(BoostType.income), isFalse);
  });

  test('claim ×2 doubles the pending money', () {
    final s = midGame7nm()..lastSeenMs = 0;
    final r = Offline.catchUp(s, hourMs);
    final cash0 = s.cash;
    final got = Offline.claim(s, multiplier: 2);
    expect(got, closeTo(r.earned * 2, 1e-6));
    expect(s.cash, closeTo(cash0 + r.earned * 2, 1e-6));
    expect(s.pendingOffline, 0);
  });

  test('short absence does not show the Welcome back sheet', () {
    final s = midGame7nm()..lastSeenMs = 0;
    expect(Offline.catchUp(s, 30 * 1000).showWelcomeBack, isFalse);
    expect(Offline.catchUp(s, 30 * 1000 + 61 * 1000).showWelcomeBack, isTrue);
  });
}
