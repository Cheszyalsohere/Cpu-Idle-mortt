import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/common.dart';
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
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      ref.read(gameProvider.notifier).save();
    }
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
