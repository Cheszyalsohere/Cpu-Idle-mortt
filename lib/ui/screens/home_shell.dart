import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sim/offline.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/common.dart';
import '../widgets/welcome_back_sheet.dart';
import 'rig_screen.dart';
import 'shop_screen.dart';

/// Root screen: body + bottom nav. Saves when the app goes to background.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> with WidgetsBindingObserver {
  NavTab _tab = NavTab.rig;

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

  void _onTap(NavTab tab) {
    if (!tab.implemented) {
      showSoon(context, tab.label);
      return;
    }
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(gameProvider.select((v) => v.welcome), (_, r) => _maybeWelcome(r));
    final c = context.rig;
    final Widget body = switch (_tab) {
      NavTab.rig => const RigScreen(),
      NavTab.shop => const ShopScreen(),
      _ => Center(
          child: Text(
            _tab.label.toUpperCase(),
            style: Tokens.mono(size: 12, color: c.textMuted, letterSpacing: 2),
          ),
        ),
    };
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(bottom: false, child: body),
      bottomNavigationBar: BottomNav(current: _tab, onTap: _onTap),
    );
  }
}
