import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../widgets/bottom_nav.dart';

/// Root screen: body + bottom nav. Screens are placeholders until later milestones.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  NavTab _tab = NavTab.rig;

  void _onTap(NavTab tab) {
    if (!tab.implemented) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('${tab.label}: Segera', style: Tokens.ui(size: 13)),
          backgroundColor: Tokens.cardBg,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1200),
        ));
      return;
    }
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Tokens.bg,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: Text(
            _tab.label.toUpperCase(),
            style: Tokens.mono(size: 12, color: Tokens.textMuted, letterSpacing: 2),
          ),
        ),
      ),
      bottomNavigationBar: BottomNav(current: _tab, onTap: _onTap),
    );
  }
}
