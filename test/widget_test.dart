import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flame/game.dart';
import 'dart:convert';

import 'package:silicon_rise/app.dart';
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

  testWidgets('rig HUD shows and buying an upgrade spends cash', (tester) async {
    final container = await boot(tester);
    for (final label in ['Toko', 'Misi', 'Lab', 'Koleksi', 'Global', 'COMPUTE', 'THERMAL', 'INGRESS', 'CORES']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('\$50'), findsWidgets);

    await tester.tap(find.text('\$15'));
    await tester.pump();
    final s = container.read(gameProvider).s;
    expect(s.cash, 35);
    expect(s.chips[0].selected.cores, 3);

    await tester.pump(const Duration(seconds: 1)); // a few ticks
    expect(container.read(gameProvider).s.cash, greaterThan(35));
  });

  testWidgets('free shop gives gems and money', (tester) async {
    final container = await boot(tester);
    await tester.tap(find.text('Toko'));
    await tester.pump();
    expect(find.text('TOKO'), findsOneWidget);

    await tester.tap(find.text('AMBIL').at(3)); // first gem pack (+50)
    await tester.pump();
    expect(container.read(gameProvider).s.gems, 50);

    await tester.tap(find.text('Global'));
    await tester.pump();
    expect(find.text('Global: Segera'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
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
}
