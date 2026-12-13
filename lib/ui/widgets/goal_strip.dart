import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/economy/costs.dart';
import '../../core/economy/goals.dart';
import '../../core/sim/status.dart';
import '../../state/game_controller.dart';
import '../nav.dart';
import '../theme/tokens.dart';
import 'assistant_sheet.dart';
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
      RigStatus.balance => Icons.check_circle_rounded,
      RigStatus.ingress => Icons.login_rounded,
      RigStatus.queue => Icons.view_agenda_rounded,
      RigStatus.compute => Icons.memory_rounded,
      RigStatus.memory => Icons.sd_card_rounded,
      RigStatus.power => Icons.bolt_rounded,
      RigStatus.thermal => Icons.device_thermostat_rounded,
      RigStatus.network => Icons.lan_rounded,
      RigStatus.npu => Icons.hub_rounded,
      RigStatus.drops => Icons.water_drop_rounded,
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
              onTap: () {
                showToast(context, Status.advice(status, node), accent: col, bottom: 236);
                // Jump to the upgrade that fixes it: first one still buyable on this chip.
                final g = ref.read(gameProvider).s;
                final chip = g.chips[g.activeChip];
                final fixes = Status.fixesFor(status, chip).where((id) => Costs.applies(chip, id)).toList();
                if (fixes.isEmpty) return;
                final pick = fixes.firstWhere((id) => Costs.isAvailable(chip, id), orElse: () => fixes.first);
                ref.read(upgradeFocusProvider.notifier).state = null;
                ref.read(upgradeFocusProvider.notifier).state = pick;
              },
              onLongPress: () => showKamusSheet(context, ref, Status.kamusId(status, node)),
              child: Container(
                height: 22 * sc,
                padding: EdgeInsets.symmetric(horizontal: 7 * sc),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color.lerp(col, Colors.white, 0.18)!, col],
                  ),
                  borderRadius: BorderRadius.circular(6 * sc),
                  boxShadow: c.isDark ? [BoxShadow(color: col.withValues(alpha: 0.35), blurRadius: 8 * sc)] : null,
                ),
                child: Row(children: [
                  Icon(statusIcon(status), size: 14 * sc, color: c.isDark ? c.bg : Colors.white),
                  SizedBox(width: 5 * sc),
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
          SizedBox(width: 8 * sc),
          const AssistantButton(),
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
