import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/format.dart';
import '../../core/models/contract.dart';
import '../../state/game_controller.dart';
import '../nav.dart';
import '../theme/tokens.dart';
import 'bottom_nav.dart';
import 'common.dart';

String perkLabel(JobDef j) => switch (j.perk) {
      PerkType.pay => '+${(j.value * 100).round()}% PAY',
      PerkType.jobSpeed => '+${(j.value * 100).round()}% JOB SPEED',
      PerkType.offline => '+${(j.value * 100).round()}% OFFLINE',
      PerkType.buildTime => '−${(j.value * 100).round()}% BUILD',
      PerkType.gems => '+${j.value.round()} GEM',
    };

/// Contract strip (52): job name, progress, 50 boxes (8.1, 6.9).
class ContractBar extends ConsumerWidget {
  const ContractBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(gameProvider);
    final c = context.rig;
    final sc = context.sc;
    final chip = v.s.chips[v.s.activeChip];
    final path = Jobs.path(chip.node);

    final String title;
    final String right;
    double frac;
    var needsChoice = false;
    if (chip.jobsDone) {
      final next = v.s.activeChip + 1;
      title = 'JOBS ${Balance.jobsPerChip}/${Balance.jobsPerChip}';
      if (next < v.s.chips.length && !v.s.chips[next].unlocked) {
        final spec = v.s.chips[next].spec;
        right = 'INCOME ${Fmt.money(spec.unlockIncomePerMin)}/MNT BUAT BUILD ${v.s.chips[next].node.label}';
      } else {
        right = 'SEMUA SELESAI';
      }
      frac = 1;
    } else {
      final idx = chip.contractIndex;
      final step = path[idx];
      final choice = chip.jobChoices[idx];
      needsChoice = step.isChoice && choice == null;
      final name = needsChoice
          ? '${step.options[0].name} ATAU ${step.options[1].name}'
          : step.options[step.isChoice ? choice! : 0].name;
      title = 'KONTRAK ${idx + 1}/${Balance.jobsPerChip} · ${name.toUpperCase()}';
      final target = Jobs.target(chip.node, idx);
      right = needsChoice ? 'TAP BUAT PILIH' : '${Fmt.grouped(chip.contractProgress)} / ${Fmt.grouped(target)} req';
      frac = (chip.contractProgress / target).clamp(0.0, 1.0);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => needsChoice ? _showChoice(context, ref) : ref.read(navProvider.notifier).state = NavTab.missions,
      child: Container(
        height: 52 * sc,
        margin: EdgeInsets.symmetric(horizontal: 12 * sc),
        padding: EdgeInsets.symmetric(horizontal: 10 * sc, vertical: 6 * sc),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(Tokens.rCard),
          border: Border.all(color: needsChoice ? c.clock : c.cardBorder, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: Caps(title, color: c.text)),
              SizedBox(width: 6 * sc),
              Flexible(
                child: Text(
                  right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Tokens.mono(size: 10 * sc, color: needsChoice ? c.clock : c.textDim, weight: FontWeight.w600),
                ),
              ),
            ]),
            const Spacer(),
            _Boxes(frac: frac, color: c.request, empty: c.divider),
          ],
        ),
      ),
    );
  }

  void _showChoice(BuildContext context, WidgetRef ref) {
    final v = ref.read(gameProvider);
    final chip = v.s.chips[v.s.activeChip];
    final idx = chip.contractIndex;
    final step = Jobs.path(chip.node)[idx];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.rig.cardBg,
      barrierColor: context.rig.scrim,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) {
        final c = ctx.rig;
        final sc = ctx.sc;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.all(16 * sc),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('PILIH JOB ${idx + 1}', style: Tokens.mono(size: 15 * sc, color: c.text, weight: FontWeight.w700)),
              SizedBox(height: 4 * sc),
              Text('Job yang nggak dipilih dicoret.', style: Tokens.ui(size: 12 * sc, color: c.textDim)),
              SizedBox(height: 14 * sc),
              for (var o = 0; o < step.options.length; o++) ...[
                GestureDetector(
                  onTap: () {
                    ref.read(gameProvider.notifier).chooseJob(idx, o);
                    Navigator.pop(ctx);
                  },
                  child: Container(
                    padding: EdgeInsets.all(12 * sc),
                    decoration: c.panel(c.request, glow: false),
                    child: Row(children: [
                      Expanded(
                        child: Text(step.options[o].name,
                            style: Tokens.ui(size: 14 * sc, color: c.text, weight: FontWeight.w600)),
                      ),
                      Text(perkLabel(step.options[o]),
                          style: Tokens.mono(size: 12 * sc, color: c.money, weight: FontWeight.w700)),
                    ]),
                  ),
                ),
                if (o == 0)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 6 * sc),
                    child: Center(child: Caps('ATAU', color: c.clock)),
                  ),
              ],
            ]),
          ),
        );
      },
    );
  }
}

class _Boxes extends StatelessWidget {
  const _Boxes({required this.frac, required this.color, required this.empty});
  final double frac;
  final Color color;
  final Color empty;

  @override
  Widget build(BuildContext context) {
    final filled = (frac * 50).floor();
    final sc = context.sc;
    Widget row(int start) => Row(children: [
          for (var i = start; i < start + 25; i++)
            Expanded(
              child: Container(
                height: 6 * sc,
                margin: EdgeInsets.symmetric(horizontal: 0.75 * sc),
                decoration: BoxDecoration(
                  color: i < filled ? color : empty,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
        ]);
    return Column(children: [row(0), SizedBox(height: 2 * sc), row(25)]);
  }
}
