import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/format.dart';
import '../../state/game_controller.dart';
import '../../core/sim/bench.dart';
import '../nav.dart';
import '../theme/tokens.dart';
import 'bottom_nav.dart';
import 'rig_modals.dart';
import 'common.dart';
import 'settings_sheet.dart';

/// Top bar (58): avatar · bench + gems · node + income/min · wallet (8.1).
class TopBar extends ConsumerWidget {
  const TopBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(gameProvider);
    final c = context.rig;
    final sc = context.sc;
    final bench = Bench.value(v.s);
    final node = v.s.chips[v.s.activeChip].node.label;

    return SizedBox(
      height: 58 * sc,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12 * sc),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: 'Pengaturan',
              child: GestureDetector(
                onTap: () => showSettingsSheet(context),
                child: Container(
                  width: 38 * sc,
                  height: 38 * sc,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.cardBg,
                    border: Border.all(color: c.cyan, width: 1.5),
                  ),
                  child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                    Icon(Icons.person_outline, size: 20 * sc, color: c.cyan),
                    if (v.s.prestige.modelVersion > 1)
                      Positioned(
                        right: -6 * sc,
                        bottom: -5 * sc,
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 3 * sc, vertical: 0.5 * sc),
                          decoration: BoxDecoration(color: c.hbm, borderRadius: BorderRadius.circular(999)),
                          child: Text('v${v.s.prestige.modelVersion}',
                              style: Tokens.mono(size: 8 * sc, color: c.bg, weight: FontWeight.w800)),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
            SizedBox(width: 8 * sc),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => showBenchModal(context, ref),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.speed, size: 14 * sc, color: c.clock),
                      SizedBox(width: 3 * sc),
                      Text(
                        Fmt.compact(bench),
                        style: Tokens.mono(size: 12 * sc, color: c.text),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 3 * sc),
                GemCount(v.s.gems),
              ],
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: () => ref.read(navProvider.notifier).state = NavTab.board,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          node,
                          style: Tokens.mono(size: 12 * sc, color: c.cyan, weight: FontWeight.w700),
                        ),
                        Icon(Icons.arrow_drop_down, size: 16 * sc, color: c.cyan),
                      ],
                    ),
                  ),
                  const Caps('INCOME / MNT', size: 9),
                  Text(
                    Fmt.money(v.snap.incomePerMin),
                    style: Tokens.mono(size: 15 * sc, color: c.money, weight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            _Wallet(cash: v.s.cash),
          ],
        ),
      ),
    );
  }
}

class _Wallet extends StatelessWidget {
  const _Wallet({required this.cash});
  final double cash;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          constraints: BoxConstraints(minWidth: 96 * sc),
          padding: EdgeInsets.symmetric(horizontal: 10 * sc, vertical: 5 * sc),
          decoration: BoxDecoration(
            color: c.moneyBg,
            borderRadius: BorderRadius.circular(Tokens.rPill),
            border: Border.all(color: c.moneyLine, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.account_balance_wallet_outlined, size: 15 * sc, color: c.money),
              SizedBox(width: 5 * sc),
              // Running balance: eases toward the real value each tick (10, animasi lain).
              TweenAnimationBuilder<double>(
                key: ValueKey(cash >= 1e299),
                tween: Tween(end: cash),
                duration: const Duration(milliseconds: 250),
                builder: (_, value, _) => Text(
                  Fmt.money(value),
                  style: Tokens.mono(size: 15 * sc, color: c.money, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        // Room for the floating "+$x" drawn by MoneyFlow.
        SizedBox(height: 14 * sc),
      ],
    );
  }
}
