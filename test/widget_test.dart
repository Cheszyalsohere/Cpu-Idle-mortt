import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flame/game.dart';
import 'dart:convert';

import 'package:silicon_rise/state/stress_controller.dart';
import 'package:silicon_rise/core/models/prestige.dart';
import 'package:silicon_rise/core/economy/prestige.dart';
import 'package:silicon_rise/app.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/economy/format.dart';
import 'package:silicon_rise/core/models/cluster_state.dart';
import 'package:silicon_rise/data/kamus.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/game/rig_game.dart';
import 'package:silicon_rise/state/game_controller.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: SiliconRiseApp()));
    await tester.pump();
    return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  }

  testWidgets('bug bounty: tap the bug icon, then FIX pays and closes', (tester) async {
    final container = await boot(tester);
    final ctl = container.read(gameProvider.notifier);
    ctl.debugShowBug();
    await tester.pump(const Duration(milliseconds: 200));
    final before = container.read(gameProvider).s.cash;
    await tester.tap(find.byIcon(Icons.bug_report_outlined).first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('BUG KETEMU'), findsOneWidget);
    await tester.tap(find.text('FIX'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.text('BUG KETEMU'), findsNothing);
    expect(container.read(gameProvider).s.cash, greaterThanOrEqualTo(before + 500));
    await tester.pump(const Duration(seconds: 3)); // let the toast finish
  });

  testWidgets('asisten rig: opens from the goal strip, explains the rig, quiz pays gems', (tester) async {
    final container = await boot(tester);
    Future<void> settle(Finder f) async {
      for (var i = 0; i < 8 && f.evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    // Load the Kamus with real IO first (rootBundle caches the future across tests).
    await tester.runAsync(() => container.read(kamusProvider.future));
    await tester.tap(find.bySemanticsLabel('Asisten Rig'));
    await settle(find.text('ASISTEN RIG'));
    expect(find.text('ASISTEN RIG'), findsOneWidget);
    await settle(find.text('BACA KAMUS'));
    expect(find.text('BACA KAMUS'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500)); // sheet slide-in

    await tester.tap(find.text('KUIS'));
    await settle(find.text('KOMPONEN APA INI?'));
    expect(find.text('KOMPONEN APA INI?'), findsOneWidget);
    final gems0 = container.read(gameProvider).s.gems;
    var paid = false;
    for (var round = 0; round < 15 && !paid; round++) {
      final opt = find.byKey(ValueKey('quiz-opt-${round % 3}'));
      await tester.tap(opt);
      await tester.pump(const Duration(milliseconds: 200));
      paid = container.read(gameProvider).s.gems > gems0;
      if (!paid) {
        expect(find.textContaining('Salah'), findsOneWidget);
        await tester.tap(find.text('SOAL BERIKUTNYA'));
        await tester.pump(const Duration(milliseconds: 200));
      }
    }
    expect(paid, isTrue, reason: 'a right answer pays gems');
    expect(find.textContaining('Bener'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('status chip tap jumps to the tab of the upgrade that fixes it', (tester) async {
    final container = await boot(tester);
    final g = container.read(gameProvider.notifier).raw;
    g.chips[0]
      ..clusters[0] = ClusterState(cores: 16, clockLv: 0, hbmLv: 0)
      ..psuLv = 10
      ..fanLv = 6
      ..uplinkLv = 30;
    await tester.pump(const Duration(seconds: 4)); // status debounce
    expect(find.text('MEMORY'), findsWidgets);
    expect(find.text('UPLINK'), findsNothing, reason: 'COMPUTE tab first');
    await tester.tap(find.text('MEMORY').first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('UPLINK'), findsOneWidget, reason: 'jumped to INGRESS, where Memory lives');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('rig HUD shows and buying an upgrade spends cash', (tester) async {
    final container = await boot(tester);
    for (final label in ['Toko', 'Misi', 'Lab', 'Koleksi', 'Global', 'COMPUTE', 'THERMAL', 'INGRESS', 'CORES']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('\$50'), findsWidgets);

    const price = 15 * Balance.upgradePriceMult;
    await tester.tap(find.text(Fmt.money(price)).first);
    await tester.pump();
    final s = container.read(gameProvider).s;
    expect(s.cash, closeTo(50 - price, 1e-9));
    expect(s.chips[0].selected.cores, 3);

    await tester.pump(const Duration(seconds: 1)); // a few ticks
    expect(container.read(gameProvider).s.cash, greaterThan(50 - price));
  });

  testWidgets('free shop gives gems and money', (tester) async {
    final container = await boot(tester);
    await tester.tap(find.text('Toko'));
    await tester.pump();
    expect(find.text('TOKO'), findsOneWidget);

    await tester.tap(find.text('AMBIL').at(3)); // first gem pack (+50)
    await tester.pump();
    expect(container.read(gameProvider).s.gems, 50);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a free card pack fills the collection and AUTO crew', (tester) async {
    final container = await boot(tester);
    await tester.tap(find.text('Toko'));
    await tester.pump();
    await tester.tap(find.text('AMBIL').at(2)); // rare pack (5 cards)
    await tester.pump();
    expect(find.text('PACK LANGKA'), findsWidgets);
    final s = container.read(gameProvider).s;
    expect(s.collection.owned.values.fold(0, (a, b) => a + b), 5);
    await tester.tap(find.text('OK'));
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Koleksi'));
    await tester.pump();
    expect(find.text('KOLEKSI'), findsOneWidget);
    expect(find.text('SLOT CREW · 7NM'), findsOneWidget);
    expect(find.text('HEADHUNT'), findsOneWidget);
    final crewOwned = s.collection.owned.keys.any((id) => !id.startsWith('m_'));
    expect(s.collection.chipCrew[0].isNotEmpty, crewOwned, reason: 'AUTO places owned crew');

    await tester.tap(find.text('ALBUM'));
    await tester.pump();
    expect(find.text('MODEL'), findsWidgets);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Board and Jobs screens open from the nav', (tester) async {
    await boot(tester);
    await tester.tap(find.byIcon(Icons.arrow_drop_down)); // top bar 7NM ▾

    await tester.pump();
    expect(find.text('BOARD'), findsOneWidget);
    expect(find.text('+ 5NM'), findsOneWidget);
    expect(find.textContaining('BUILD 5NM'), findsOneWidget);

    await tester.tap(find.text('Misi'));
    await tester.pump();
    expect(find.text('JOBS'), findsWidgets);
    expect(find.text('Kopi Kilat'), findsOneWidget);
    expect(find.text('ATAU'), findsWidgets);

    // Back to the rig through the 7NM socket.
    await tester.tap(find.byIcon(Icons.memory_outlined));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_drop_down));
    await tester.pump();
    await tester.tap(find.text('7NM'));
    await tester.pump();
    expect(find.text('INCOME / MNT'), findsOneWidget);
  });

  testWidgets('rig particles run inside the Flame game', (tester) async {
    await boot(tester);
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final game = tester.widget<GameWidget<RigGame>>(find.byType(GameWidget<RigGame>)).game!;
    expect(game.size.x, greaterThan(0));
    expect(game.packets.emitters, isNotEmpty);
    expect(game.packets.activeCount, greaterThan(0));
  });

  testWidgets('Welcome back sheet after time away; AMBIL x2 doubles the money', (tester) async {
    final saved = GameState.newGame(nowMs: DateTime.now().millisecondsSinceEpoch - 3600 * 1000);
    SharedPreferences.setMockInitialValues({'save_v1': jsonEncode(saved.toJson())});
    final container = await boot(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    await tester.pump();
    expect(find.text('WELCOME BACK'), findsOneWidget);
    final pending = container.read(gameProvider).s.pendingOffline;
    final cash = container.read(gameProvider).s.cash;
    expect(pending, greaterThan(0));

    await tester.tap(find.text('AMBIL ×2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('WELCOME BACK'), findsNothing);
    expect(container.read(gameProvider).s.cash, greaterThanOrEqualTo(cash + pending * 2));
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Lab starts a research; Boost and Bench modals open', (tester) async {
    final container = await boot(tester);
    final g = container.read(gameProvider.notifier).raw..cash = 1e6;
    await tester.tap(find.text('Lab'));
    await tester.pump();
    expect(find.text('RISET'), findsOneWidget);
    expect(find.text('JOB PIPELINE'), findsOneWidget);
    await tester.tap(find.text(r'$6.00K').first);
    await tester.pump();
    expect(g.research.active, hasLength(1));
    expect(find.text('JALAN'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    await tester.tap(find.byIcon(Icons.memory_outlined));
    await tester.pump();
    expect(find.textContaining('GOAL 1'), findsOneWidget);
    await tester.tap(find.text('×2 BOOSTS'));
    await tester.pump();
    expect(find.text('BOOST'), findsOneWidget);
    await tester.tap(find.text('+5 MNT').first);
    await tester.pump();
    expect(g.boostRemaining[BoostType.income], 300);
    await tester.tap(find.text('OK'));
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byIcon(Icons.speed).first);
    await tester.pump();
    expect(find.text('MENIT TERBAIK'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Board GPU tab: build card before, VRAM pool and G labels after', (tester) async {
    final container = await boot(tester);
    final g = container.read(gameProvider.notifier).raw;
    for (var i = 1; i < 4; i++) {
      g.chips[i].unlocked = true;
    }
    g.chips[3].contractIndex = 10;
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byIcon(Icons.arrow_drop_down));
    await tester.pump();
    for (final t in ['CHIP', 'GPU', 'RACK', 'HALL']) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    await tester.tap(find.text('GPU').first);
    await tester.pump();
    expect(find.text('GPU BOARD'), findsWidgets);
    expect(find.text('LOKASI BERIKUTNYA'), findsOneWidget);
    expect(find.textContaining('BUILD GPU BOARD'), findsOneWidget);

    g.chips[4].unlocked = true;
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('VRAM POOL'), findsOneWidget);
    await tester.tap(find.text('GPU BOARD'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(container.read(gameProvider).s.activeChip, 4);
    expect(find.text('G1'), findsWidgets);
    expect(find.text('+ GPU'), findsOneWidget);
    expect(find.text('GPU'), findsWidgets);
  });

  testWidgets('Server Rack: Board RACK page, S labels and the NETWORK tab', (tester) async {
    final container = await boot(tester);
    final g = container.read(gameProvider.notifier).raw;
    for (var i = 1; i <= 5; i++) {
      g.chips[i].unlocked = true;
    }
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byIcon(Icons.arrow_drop_down));
    await tester.pump();
    await tester.tap(find.text('RACK').first);
    await tester.pump();
    expect(find.text('SERVER RACK'), findsWidgets);
    expect(find.text('NETWORK'), findsOneWidget);
    await tester.tap(find.text('SERVER RACK'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(container.read(gameProvider).s.activeChip, 5);
    expect(find.text('S1'), findsWidgets);
    expect(find.text('+ SERVER'), findsOneWidget);
    await tester.tap(find.text('NETWORK'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('NIC'), findsOneWidget);
    expect(find.text('SWITCH'), findsOneWidget);
  });

  testWidgets('Data Hall: Board HALL page, R labels, GRID and the hall thermal cards', (tester) async {
    final container = await boot(tester);
    final g = container.read(gameProvider.notifier).raw;
    for (var i = 1; i <= 6; i++) {
      g.chips[i].unlocked = true;
    }
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byIcon(Icons.arrow_drop_down));
    await tester.pump();
    await tester.tap(find.text('HALL').first);
    await tester.pump();
    expect(find.text('DATA HALL'), findsWidgets);
    await tester.tap(find.text('DATA HALL'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(container.read(gameProvider).s.activeChip, 6);
    expect(find.text('R1'), findsWidgets);
    expect(find.text('+ ROW'), findsOneWidget);
    await tester.tap(find.text('THERMAL'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('CHILLER'), findsWidgets);
    expect(find.text('FAN'), findsNothing);
    expect(find.text('GRID'), findsWidgets);
  });

  testWidgets('release model: Board card, hold 2 s, then Lab MODEL tab', (tester) async {
    final container = await boot(tester);
    final g = container.read(gameProvider.notifier).raw;
    g.chips[1].unlocked = true;
    g.chips[2].unlocked = true;
    g.prestige.runEarned = 1e9;
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byIcon(Icons.arrow_drop_down));
    await tester.pump();
    await tester.scrollUntilVisible(find.text('RILIS MODEL v2'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('+10 P'), findsWidgets);
    expect(Prestige.canRelease(g), isTrue);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -200));
    await tester.pump();
    await tester.tap(find.text('RILIS MODEL v2').hitTestable());
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('DI-RESET'), findsOneWidget);

    // A short press does nothing; holding for 2 s releases.
    final hold = find.text('TAHAN 2 DETIK BUAT RILIS');
    var gesture = await tester.startGesture(tester.getCenter(hold));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.up();
    await tester.pump(const Duration(seconds: 1));
    expect(g.prestige.modelVersion, 1);
    gesture = await tester.startGesture(tester.getCenter(hold));
    await tester.pump(const Duration(milliseconds: 150)); // tap-down fires
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 1100));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 400));
    expect(g.prestige.modelVersion, 2);
    expect(g.prestige.parameters, 10);
    expect(g.chips[1].unlocked, isFalse);
    expect(find.text('LAB MODEL'), findsOneWidget);
    expect(find.text('MODEL SCALE'), findsOneWidget);
    await tester.tap(find.text('1 P').first);
    await tester.pump();
    expect(Prestige.level(g, PrestigeId.modelScale), 1);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('Global opens Stress Test; a sandbox run never touches the rig', (tester) async {
    final container = await boot(tester);
    final g = container.read(gameProvider.notifier).raw;
    final cash = g.cash;
    await tester.tap(find.text('Global'));
    await tester.pump();
    await tester.pump();
    expect(find.text('STRESS TEST'), findsOneWidget);
    expect(find.text('MULAI'), findsNWidgets(3));
    await tester.tap(find.text('MULAI').first);
    await tester.pump();
    final ctl = container.read(stressProvider.notifier);
    expect(ctl.run, isNotNull);
    expect(find.text('UPGRADE'), findsOneWidget);
    // Play it out quickly: time runs out.
    for (var i = 0; i < 2000 && !ctl.run!.done; i++) {
      ctl.step(0.1);
    }
    await tester.pump();
    expect(find.text('GAGAL'), findsOneWidget);
    expect(g.cash, greaterThanOrEqualTo(cash), reason: 'main rig keeps earning; sandbox spends nothing from it');
    await tester.tap(find.text('SELESAI'));
    await tester.pump();
    expect(ctl.run, isNull);
    expect(find.text('HARI INI'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('cluster card is visible on the rig without scrolling', (tester) async {
    final container = await boot(tester);
    expect(find.text('+ CLUSTER').hitTestable(), findsOneWidget);
    expect(find.text('PUNYA 1/4'), findsOneWidget);
    final g = container.read(gameProvider.notifier).raw..cash = 1000;
    await tester.pump(const Duration(milliseconds: 200)); // next tick enables the button
    await tester.tap(find.text(Fmt.money(500 * Balance.upgradePriceMult)));
    await tester.pump();
    expect(g.chips[0].clusters, hasLength(2));
    expect(find.text('PUNYA 2/4'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Kamus Rig opens from the billing pill and switches entries', (tester) async {
    await boot(tester);
    await tester.tap(find.textContaining('BILLING'));
    for (var i = 0; i < 5 && find.text('KAMUS RIG').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('KAMUS RIG'), findsOneWidget);
    expect(find.text(r'Billing $/token'), findsWidgets);
    expect(find.text('DI GAME'), findsOneWidget);
    expect(find.text('DI DUNIA NYATA'), findsOneWidget);

    await tester.tap(find.text('THERMAL').last);
    await tester.pump();
    expect(find.text('Fan'), findsWidgets);
    await tester.tap(find.text('Fan').first);
    await tester.pump();
    expect(find.text('KALAU NGGAK DI-UPGRADE'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('finishing a job shows a celebration', (tester) async {
    final container = await boot(tester);
    final g = container.read(gameProvider.notifier).raw;
    g.chips[0].contractProgress = Balance.spec(NodeType.n7).jobBase - 0.01; // job 0 target = jobBase
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('JOB SELESAI'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('JOB SELESAI'), findsNothing, reason: 'removes itself');
  });
}
