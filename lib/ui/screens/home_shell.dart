import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/goals.dart';
import '../../core/sim/offline.dart';
import '../../core/sim/simulator.dart';
import '../../state/game_controller.dart';
import '../nav.dart';
import '../theme/tokens.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/common.dart';
import '../widgets/contract_bar.dart';
import '../widgets/welcome_back_sheet.dart';
import 'board_screen.dart';
import 'jobs_screen.dart';
import 'research_screen.dart';
import 'rig_screen.dart';
import 'shop_screen.dart';

/// Root screen: body + bottom nav. Saves when the app goes to background.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> with WidgetsBindingObserver {

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final game = ref.read(gameProvider.notifier);
    switch (state) {
      case AppLifecycleState.paused || AppLifecycleState.hidden || AppLifecycleState.detached:
        game.pause();
      case AppLifecycleState.inactive:
        game.save();
      case AppLifecycleState.resumed:
        game.resume();
    }
  }

  OfflineResult? _shownWelcome;
  bool _welcomeOpen = false;

  /// Show the Welcome back sheet once per result; never stack two (the open one
  /// already shows the combined pendingOffline).
  void _maybeWelcome(OfflineResult? r) {
    if (r == null || identical(r, _shownWelcome) || _welcomeOpen) return;
    _shownWelcome = r;
    _welcomeOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) await showWelcomeBack(context, r);
      _welcomeOpen = false;
    });
  }

  /// Toast for things that happen while playing (chip built, job done).
  void _announce(List<SimEvent> events) {
    if (events.isEmpty || !mounted) return;
    final c = context.rig;
    final s = ref.read(gameProvider).s;
    for (final e in events) {
      switch (e.type) {
        case SimEventType.chipBuilt:
          showToast(context, 'Chip ${s.chips[e.chip!].node.label} siap! Buka lewat Board.', accent: c.clock);
        case SimEventType.jobDone:
          showToast(context, 'Job ${e.job!.name} selesai · ${perkLabel(e.job!)}', accent: c.money);
        case SimEventType.researchDone:
          showToast(context, 'Riset ${ResearchText.name(e.research!)} naik ke LV ${s.research.level(e.research!)}',
              accent: c.hbm);
      }
    }
  }

  void _onTap(NavTab tab) {
    if (!tab.implemented) {
      showSoon(context, tab.label);
      return;
    }
    ref.read(navProvider.notifier).state = tab;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(gameProvider.select((v) => v.welcome), (_, r) => _maybeWelcome(r));
    ref.listen(gameProvider.select((v) => v.snap.events), (_, events) => _announce(events));
    ref.listen(gameProvider.select((v) => v.goalsDone), (_, done) {
      for (final (g, gems) in done) {
        showToast(context, 'Goal beres: ${Goals.text(g)} · +$gems gem', accent: context.rig.cyan);
      }
    });
    final c = context.rig;
    final tab = ref.watch(navProvider);
    final Widget body = switch (tab) {
      NavTab.rig => const RigScreen(),
      NavTab.shop => const ShopScreen(),
      NavTab.missions => const JobsScreen(),
      // Global shows the Board until Stress Test arrives (M13).
      NavTab.global => const BoardScreen(),
      NavTab.lab => const ResearchScreen(),
      _ => Center(
          child: Text(
            tab.label.toUpperCase(),
            style: Tokens.mono(size: 12, color: c.textMuted, letterSpacing: 2),
          ),
        ),
    };
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(bottom: false, child: body),
      bottomNavigationBar: BottomNav(
        current: tab,
        onTap: _onTap,
        labReady: ref.watch(gameProvider.select((v) => labReady(v.s))),
      ),
    );
  }
}
