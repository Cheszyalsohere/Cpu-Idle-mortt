import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// Opens a centered modal and tells the controller, so no Bug Bounty appears meanwhile (6.11).
Future<T?> showRigDialog<T>(BuildContext context, WidgetRef ref, WidgetBuilder builder) async {
  final ctl = ref.read(gameProvider.notifier)..modalOpened();
  try {
    return await showDialog<T>(context: context, barrierColor: context.rig.scrim, builder: builder);
  } finally {
    ctl.modalClosed();
  }
}

/// Standard modal frame: colored border, title, body, OK button.
class RigModal extends StatelessWidget {
  const RigModal({
    super.key,
    required this.title,
    required this.color,
    required this.child,
    this.icon,
    this.showOk = true,
  });

  final String title;
  final Color color;
  final Widget child;
  final IconData? icon;
  final bool showOk;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 20 * sc, vertical: 24 * sc),
      child: Container(
        padding: EdgeInsets.fromLTRB(16 * sc, 16 * sc, 16 * sc, 12 * sc),
        decoration: c.panel(color, radius: 16).copyWith(color: c.cardBg),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (icon != null) ...[
                Icon(icon, size: 16 * sc, color: color),
                SizedBox(width: 6 * sc),
              ],
              Text(title,
                  style: Tokens.mono(size: 14 * sc, color: color, weight: FontWeight.w800, letterSpacing: 2)),
            ]),
            SizedBox(height: 12 * sc),
            child,
            if (showOk) ...[
              SizedBox(height: 12 * sc),
              BuyButton(
                label: 'OK',
                enabled: true,
                height: 38,
                onTap: () {
                  Navigator.of(context).pop();
                  return false;
                },
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
