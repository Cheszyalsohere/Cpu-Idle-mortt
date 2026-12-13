import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/economy/actions.dart';
import 'package:silicon_rise/core/economy/build_status.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/upgrade.dart';
import 'package:silicon_rise/core/sim/simulator.dart';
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

  test('time away of unclaimed money survives a restart', () async {
    final s = midGame7nm();
    await saveAt(s, t0);
    now = t0 + 10 * 60 * 1000;
    view();
    await ctl().load();
    expect(view().s.pendingOfflineSeconds, closeTo(600, 1));
    // App killed before claiming, reopened 3 s later.
    final c2 = ProviderContainer(overrides: [
      gameProvider.overrideWith(() => GameController(repo: repo, autoStart: false, clock: () => now + 3000)),
    ]);
    addTearDown(c2.dispose);
    c2.read(gameProvider);
    await c2.read(gameProvider.notifier).load();
    expect(c2.read(gameProvider).s.pendingOfflineSeconds, closeTo(603, 1));
    final tok10min = view().s.pendingOfflineTokens;
    expect(tok10min, greaterThan(0));
    expect(c2.read(gameProvider).s.pendingOfflineTokens, greaterThan(tok10min), reason: 'tokens survive too');
    c2.read(gameProvider.notifier).claimOffline();
    expect(c2.read(gameProvider).s.pendingOfflineSeconds, 0);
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

  test('short gaps go straight to cash; gaps while the sheet is open merge', () async {
    view();
    final s = ctl().raw;
    final cash0 = s.cash;
    now += 20 * 1000; // 20 s: below the Welcome back threshold
    ctl().tick();
    expect(view().welcome, isNull);
    expect(s.pendingOffline, 0);
    expect(s.cash, greaterThan(cash0));

    now += 10 * 60 * 1000;
    ctl().tick();
    final first = view().welcome!;
    now += 30 * 1000; // another gap while the sheet is open
    ctl().tick();
    expect(view().welcome!.simulatedSeconds, closeTo(first.simulatedSeconds + 30, 1));
    expect(view().welcome!.earned, closeTo(s.pendingOffline, 1e-6));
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

  test('build 5nm: needs jobs + income + cash, timer runs, then both chips earn', () async {
    view();
    final s = ctl().raw;
    expect(ctl().startBuild(), isFalse, reason: 'jobs not done yet');

    // A 7nm rig with all jobs done and enough income for the 5nm target.
    final rich = midGame7nm()
      ..chips[0].contractIndex = Balance.jobsPerChip
      ..cash = 1e6;
    s.chips[0] = rich.chips[0];
    s.cash = rich.cash;
    ctl().tick();
    final st = BuildStatus.of(s, view().snap.incomePerMin)!;
    expect(st.node, NodeType.n5);
    expect(st.jobsOk, isTrue);
    expect(st.incomeOk, isFalse, reason: 'this rig earns less than \$2K/min');
    expect(ctl().startBuild(), isFalse);

    // Same check the controller runs, with the income target met.
    expect(Actions.startBuild(s, 1e9), isTrue);
    expect(s.cash, closeTo(1e6 - Balance.spec(NodeType.n5).socketPrice, 1e3));
    expect(BuildStatus.socket(s, 1), SocketState.building);
    ctl().setActiveChip(1);
    expect(s.activeChip, 0, reason: 'cannot open a chip that is still building');

    // App closed through the build: the chip is built offline and starts earning.
    await ctl().pause();
    now += 30 * 60 * 1000;
    ctl().resume();
    expect(s.chips[1].unlocked, isTrue);
    expect(view().welcome!.events.any((e) => e.type == SimEventType.chipBuilt), isTrue);
    ctl().setActiveChip(1);
    expect(s.activeChip, 1);
    now += 100;
    ctl().tick();
    expect(view().snap.chips.length, 2);
    expect(view().snap.chips.every((c) => c.incomePerSec > 0), isTrue);
  });

  test('a bug appears within 8 minutes online and FIX pays 15 min of income', () async {
    view();
    var seen = false;
    for (var i = 0; i < 8 * 60 + 5 && !seen; i++) {
      now += 1000;
      ctl().tick();
      seen = view().bugVisible;
    }
    expect(seen, isTrue);
    final cash = view().s.cash;
    final bounty = ctl().tapBug();
    expect(view().bugVisible, isFalse);
    expect(bounty, greaterThanOrEqualTo(Balance.bugMinBounty));
    ctl().claimBug(bounty);
    expect(view().s.cash, closeTo(cash + bounty, 1e-6));
  });

  test('no bug while a modal is open', () async {
    view();
    ctl().modalOpened();
    for (var i = 0; i < 9 * 60; i++) {
      now += 1000;
      ctl().tick();
    }
    expect(view().bugVisible, isFalse);
    ctl().modalClosed();
    now += 1000;
    ctl().tick();
    expect(view().bugVisible, isTrue);
  });

  test('buying cores twice finishes goal 1 and pays gems', () async {
    view();
    final s = ctl().raw..cash = 1000;
    ctl().buy(UpgradeId.cores);
    ctl().buy(UpgradeId.cores);
    expect(s.goalIndex, 1);
    expect(s.gems, 5);
    expect(view().goalsDone, hasLength(1), reason: 'the view of that buy carries it');
    ctl().selectCluster(0);
    expect(view().goalsDone, isEmpty, reason: 'only once');
  });
}
