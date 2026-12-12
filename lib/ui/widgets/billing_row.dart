import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/economy/format.dart';
import '../../core/economy/prestige.dart';
import '../../core/models/game_state.dart';
import '../../core/sim/simulator.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import 'kamus_sheet.dart';
import 'rig_modals.dart';

/// Billing row (34): boost button · BILLING $/tok · output tok/s (8.1). Chip-local data.
class BillingRow extends ConsumerWidget {
  const BillingRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(gameProvider);
    final c = context.rig;
    final sc = context.sc;
    final billing = Simulator.billingPerTok(v.s, v.s.activeChip);
    final out = v.active?.servedTok ?? 0;
    final boosts = BoostType.values.where(v.s.boostActive).length;
    final s = v.s;

    final boost = GestureDetector(
      onTap: () => showBoostModal(context, ref),
      child: Container(
        height: 26 * sc,
        padding: EdgeInsets.symmetric(horizontal: 8 * sc),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Tokens.rPill),
          border: Border.all(color: boosts > 0 ? c.cyan : c.cardBorder, width: 1.5),
        ),
        child: Row(
          children: [
            Icon(Icons.bolt, size: 15 * sc, color: c.cyan),
            SizedBox(width: 2 * sc),
            Text(
              boosts > 0 ? '$boosts AKTIF' : '×2 BOOSTS',
              style: Tokens.mono(size: 10 * sc, color: c.cyan, weight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );

    final pill = GestureDetector(
      onTap: () => showKamusSheet(context, ref, 'billing'),
      child: Container(
        height: 26 * sc,
        padding: EdgeInsets.symmetric(horizontal: 10 * sc),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.moneyBg,
          borderRadius: BorderRadius.circular(Tokens.rPill),
          border: Border.all(color: c.moneyLine, width: 1.5),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'BILLING ',
                  style: Tokens.ui(size: 10 * sc, color: c.textDim, weight: FontWeight.w700),
                ),
                TextSpan(
                  text: '${Fmt.money(billing)}/tok',
                  style: Tokens.mono(size: 12 * sc, color: c.money, weight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final output = Text.rich(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.right,
      TextSpan(
        children: [
          TextSpan(
            text: 'output ',
            style: Tokens.ui(size: 11 * sc, color: c.textMuted),
          ),
          TextSpan(
            text: Fmt.compact(out),
            style: Tokens.mono(size: 12 * sc, color: c.text),
          ),
          TextSpan(
            text: ' tok/s',
            style: Tokens.ui(size: 11 * sc, color: c.textMuted),
          ),
        ],
      ),
    );

    return SizedBox(
      height: 34 * sc,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12 * sc),
        child: Row(
          children: [
            boost,
            SizedBox(width: 8 * sc),
            Flexible(flex: 3, child: pill),
            SizedBox(width: 8 * sc),
            Expanded(flex: 2, child: output),
            if (Prestige.autoUnlocked(s)) ...[
              SizedBox(width: 6 * sc),
              GestureDetector(
                onTap: () => ref.read(gameProvider.notifier).setAutoUpgrade(!s.prestige.autoUpgrade),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 6 * sc, vertical: 3 * sc),
                  decoration: BoxDecoration(
                    color: s.prestige.autoUpgrade ? c.moneyBg : c.cardBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: s.prestige.autoUpgrade ? c.money : c.cardBorder, width: 1.2),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.auto_mode, size: 12 * sc, color: s.prestige.autoUpgrade ? c.money : c.textMuted),
                    SizedBox(width: 2 * sc),
                    Text('AUTO',
                        style: Tokens.mono(
                            size: 9.5 * sc,
                            color: s.prestige.autoUpgrade ? c.money : c.textMuted,
                            weight: FontWeight.w800)),
                  ]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
