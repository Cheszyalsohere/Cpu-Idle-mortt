import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/economy/goals.dart';
import '../../core/sim/status.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'kamus_sheet.dart';

Color statusColor(BuildContext context, RigStatus s) {
  final c = context.rig;
  return switch (s) {
    RigStatus.balance => c.buyFill,
    RigStatus.ingress || RigStatus.queue => c.request,
    RigStatus.compute => c.cluster,
    RigStatus.memory => c.hbm,
    RigStatus.power => c.psu,
    RigStatus.thermal => c.heat,
    RigStatus.network => c.cyanAlt,
    RigStatus.npu => c.bottleneck,
    RigStatus.drops => c.danger,
  };
}

IconData statusIcon(RigStatus s) => switch (s) {
      RigStatus.balance => Icons.balance,
      RigStatus.ingress => Icons.login,
      RigStatus.queue => Icons.filter_alt_outlined,
      RigStatus.compute => Icons.memory,
      RigStatus.memory => Icons.sd_card_outlined,
      RigStatus.power => Icons.power_outlined,
      RigStatus.thermal => Icons.thermostat,
      RigStatus.network => Icons.lan_outlined,
      RigStatus.npu => Icons.hub_outlined,
      RigStatus.drops => Icons.water_drop_outlined,
    };

/// Goal strip (30): status monitor chip (6.12) + goal text (goals arrive in M7).
class GoalStrip extends ConsumerWidget {
  const GoalStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(gameProvider.select((v) => v.status));
    final node = ref.watch(gameProvider.select((v) => v.s.chips[v.s.activeChip].node));
    final goalIndex = ref.watch(gameProvider.select((v) => v.s.goalIndex));
    final progress = ref.watch(gameProvider.select((v) => v.s.goalProgress));
    final goal = Goals.at(goalIndex);
    final frac = (progress / goal.target).clamp(0.0, 1.0);
    final c = context.rig;
    final sc = context.sc;
    final col = statusColor(context, status);

    return SizedBox(
      height: 30 * sc,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12 * sc),
        child: Row(children: [
          Semantics(
            button: true,
            label: 'Status rig ${Status.label(status, node)}',
            child: GestureDetector(
              onTap: () => showToast(context, Status.advice(status, node), accent: col, bottom: 236),
              onLongPress: () => showKamusSheet(context, ref, Status.kamusId(status, node)),
              child: Container(
                height: 22 * sc,
                padding: EdgeInsets.symmetric(horizontal: 8 * sc),
                decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(Tokens.rPill)),
                child: Row(children: [
                  Icon(statusIcon(status), size: 13 * sc, color: c.isDark ? c.bg : Colors.white),
                  SizedBox(width: 4 * sc),
                  Text(
                    Status.label(status, node),
                    style: Tokens.mono(
                      size: 10 * sc,
                      weight: FontWeight.w800,
                      color: c.isDark ? c.bg : Colors.white,
                    ),
                  ),
                ]),
              ),
            ),
          ),
          SizedBox(width: 10 * sc),
          Expanded(
            child: Container(
              height: 24 * sc,
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider, width: 2))),
              foregroundDecoration: _ProgressLine(frac, c.cyan),
              child: Row(children: [
                Caps('GOAL ${goalIndex + 1}', color: c.cyan),
                SizedBox(width: 6 * sc),
                Expanded(
                  child: Text(
                    Goals.text(goal),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Tokens.ui(size: 11.5 * sc, color: c.text),
                  ),
                ),
                SizedBox(width: 4 * sc),
                Text(Goals.progressText(goal, progress), style: Tokens.mono(size: 10 * sc, color: c.textDim)),
                SizedBox(width: 6 * sc),
                Icon(Icons.diamond_outlined, size: 12 * sc, color: c.cyan),
                Text('${Goals.gems(goalIndex)}', style: Tokens.mono(size: 10 * sc, color: c.cyan, weight: FontWeight.w700)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Cyan progress line along the bottom edge of the goal text.
class _ProgressLine extends Decoration {
  const _ProgressLine(this.frac, this.color);
  final double frac;
  final Color color;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _ProgressPainter(frac, color);
}

class _ProgressPainter extends BoxPainter {
  _ProgressPainter(this.frac, this.color);
  final double frac;
  final Color color;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration cfg) {
    final size = cfg.size!;
    canvas.drawRect(
      Rect.fromLTWH(offset.dx, offset.dy + size.height - 2, size.width * frac, 2),
      Paint()..color = color,
    );
  }
}
