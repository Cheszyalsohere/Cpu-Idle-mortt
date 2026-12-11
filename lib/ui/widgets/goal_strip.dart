import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sim/status.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import 'common.dart';

Color statusColor(BuildContext context, RigStatus s) {
  final c = context.rig;
  return switch (s) {
    RigStatus.balance => c.buyFill,
    RigStatus.ingress || RigStatus.queue => c.request,
    RigStatus.compute => c.cluster,
    RigStatus.memory => c.hbm,
    RigStatus.power => c.psu,
    RigStatus.thermal => c.heat,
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
      RigStatus.npu => Icons.hub_outlined,
      RigStatus.drops => Icons.water_drop_outlined,
    };

/// Goal strip (30): status monitor chip (6.12) + goal text (goals arrive in M7).
class GoalStrip extends ConsumerWidget {
  const GoalStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(gameProvider.select((v) => v.status));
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
            label: 'Status rig ${Status.label(status)}',
            child: GestureDetector(
              onTap: () => showToast(context, Status.advice(status), accent: col, bottom: 236),
              onLongPress: () => showSoon(context, 'Kamus Rig'),
              child: Container(
                height: 22 * sc,
                padding: EdgeInsets.symmetric(horizontal: 8 * sc),
                decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(Tokens.rPill)),
                child: Row(children: [
                  Icon(statusIcon(status), size: 13 * sc, color: c.isDark ? c.bg : Colors.white),
                  SizedBox(width: 4 * sc),
                  Text(
                    Status.label(status),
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
          Caps('GOAL', color: c.cyan),
          SizedBox(width: 6 * sc),
          Expanded(
            child: Text(
              'Misi kecil datang di update berikutnya',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Tokens.ui(size: 11 * sc, color: c.textMuted),
            ),
          ),
        ]),
      ),
    );
  }
}
