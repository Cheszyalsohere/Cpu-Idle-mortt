import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/data/save_repository.dart';
import 'package:silicon_rise/state/game_controller.dart';

import 'helpers.dart';

class FakeRepo extends SaveRepository {
  String? stored;

  @override
  Future<GameState?> load() async =>
      stored == null ? null : GameState.fromJson(jsonDecode(stored!) as Map<String, dynamic>);

  @override
  Future<void> save(GameState s) async => stored = jsonEncode(s.toJson());
}

const t0 = 1700000000000;
const hourMs = 3600 * 1000;

void main() {
  late FakeRepo repo;
  late int now;
  late ProviderContainer container;

  GameController ctl() => container.read(gameProvider.notifier);
  GameView view() => container.read(gameProvider);

  setUp(() {
    repo = FakeRepo();
    now = t0;
    container = ProviderContainer(
      overrides: [gameProvider.overrideWith(() => GameController(repo: repo, autoStart: false, clock: () => now))],
    );
    addTearDown(container.dispose);
  });

  Future<void> saveAt(GameState s, int ms) async {
    s.lastSeenMs = ms;
    await repo.save(s);
  }

  test('opening after 1 h away: catch-up, Welcome back, money waits until claimed', () async {
    final s = midGame7nm();
    final cash0 = s.cash;
    await saveAt(s, t0);
    now = t0 + hourMs;
    view(); // build
    await ctl().load();

    final v = view();
    expect(v.welcome, isNotNull);
    expect(v.welcome!.simulatedSeconds, 3600);
    expect(v.s.cash, closeTo(cash0, 1e-6), reason: 'not in the balance yet');
    final pending = v.s.pendingOffline;
    expect(pending, greaterThan(0));
    expect(repo.stored, contains('pendingOffline'), reason: 'pending money is saved too');

    final got = ctl().claimOffline(multiplier: 2);
    expect(got, closeTo(pending * 2, 1e-6));
    expect(view().s.cash, closeTo(cash0 + pending * 2, 1e-6));
    expect(view().s.pendingOffline, 0);
    expect(view().welcome, isNull);
  });

  test('clock moved back: nothing is simulated and no sheet', () async {
    final s = midGame7nm();
    await saveAt(s, t0);
    now = t0 - hourMs;
    view();
    await ctl().load();
    expect(view().welcome, isNull);
    expect(view().s.pendingOffline, 0);
    expect(view().s.lastSeenMs, now);
  });

  test('unclaimed money from a killed app shows the sheet again', () async {
    final s = midGame7nm()..pendingOffline = 1234;
    await saveAt(s, t0);
    now = t0 + 5000; // only 5 s later
    view();
    await ctl().load();
    expect(view().welcome, isNotNull);
    expect(view().s.pendingOffline, greaterThanOrEqualTo(1234));
  });

  test('online ticks use real elapsed time; a long gap becomes offline catch-up', () async {
    view();
    final s = ctl().raw;
    s.cash = 0;
    now += 100;
    ctl().tick();
    expect(view().welcome, isNull);
    final afterTick = view().s.cash;
    expect(afterTick, greaterThan(0));

    // Throttled timer: 2 s between ticks still counts as 2 s.
    now += 2000;
    ctl().tick();
    expect(view().s.cash - afterTick, closeTo(view().incomePerSec * 2, view().incomePerSec * 0.2));

    // Suspended for 10 minutes.
    now += 10 * 60 * 1000;
    ctl().tick();
    expect(view().welcome, isNotNull);
    expect(view().welcome!.simulatedSeconds, closeTo(600, 1));
  });

  test('pause saves; resume catches up', () async {
    view();
    await ctl().pause();
    expect(repo.stored, isNotNull);
    now += 2 * hourMs;
    ctl().resume();
    expect(view().welcome, isNotNull);
    expect(view().welcome!.simulatedSeconds, closeTo(7200, 1));
  });
}
