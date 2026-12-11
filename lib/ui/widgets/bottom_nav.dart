import 'package:flutter/material.dart';

import '../theme/tokens.dart';

enum NavTab {
  shop('Toko', Icons.storefront_outlined),
  missions('Misi', Icons.flag_outlined, implemented: false),
  rig('Rig', Icons.memory_outlined),
  lab('Lab', Icons.science_outlined),
  collection('Koleksi', Icons.inventory_2_outlined, implemented: false),
  global('Global', Icons.public, implemented: false);

  const NavTab(this.label, this.icon, {this.implemented = true});
  final String label;
  final IconData icon;
  final bool implemented;
}

/// Bottom nav (58 high at 390 base width). Rig sits in the middle as a raised cyan box.
class BottomNav extends StatelessWidget {
  const BottomNav({
    super.key,
    required this.current,
    required this.onTap,
    this.labReady = false,
  });

  final NavTab current;
  final ValueChanged<NavTab> onTap;
  final bool labReady;

  @override
  Widget build(BuildContext context) {
    final scale = context.sc;
    final c = context.rig;
    return Container(
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(top: BorderSide(color: c.divider)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58 * scale,
          child: Row(
            children: [
              for (final tab in NavTab.values)
                Expanded(
                  child: _NavItem(
                    tab: tab,
                    active: tab == current,
                    scale: scale,
                    showDot: tab == NavTab.lab && labReady,
                    onTap: () => onTap(tab),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.active,
    required this.scale,
    required this.showDot,
    required this.onTap,
  });

  final NavTab tab;
  final bool active;
  final double scale;
  final bool showDot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final isRig = tab == NavTab.rig;
    final color = active ? c.cyan : c.textMuted;

    final Widget icon = isRig
        ? Container(
            width: 40 * scale,
            height: 40 * scale,
            decoration: BoxDecoration(
              color: active ? c.cyan : c.cardBg,
              borderRadius: BorderRadius.circular(Tokens.rCard),
              border: Border.all(color: c.cyan, width: 1.5),
              boxShadow: c.isDark ? [BoxShadow(color: c.cyan.withValues(alpha: 0.35), blurRadius: 12)] : null,
            ),
            child: Icon(
              tab.icon,
              size: 22 * scale,
              color: active ? c.onCyan : c.cyan,
            ),
          )
        : Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(tab.icon, size: 22 * scale, color: color),
              if (showDot)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: c.money,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          );

    return Semantics(
      button: true,
      selected: active,
      label: tab.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isRig) Transform.translate(offset: Offset(0, -6 * scale), child: icon) else icon,
            if (!isRig) ...[
              SizedBox(height: 3 * scale),
              Text(
                tab.label,
                style: Tokens.ui(size: 10 * scale, color: color, weight: FontWeight.w600),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
