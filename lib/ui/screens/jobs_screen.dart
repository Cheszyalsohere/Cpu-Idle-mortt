import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/build_status.dart';
import '../../core/economy/format.dart';
import '../../core/models/chip_state.dart';
import '../../core/models/contract.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import '../widgets/build_panel.dart';
import '../widgets/common.dart';
import '../widgets/contract_bar.dart';
import '../widgets/screen_header.dart';

/// Jobs (CLAUDE.md 6.9, 8.2b): chip row, next-chip target, branching job path, build panel.
class JobsScreen extends ConsumerStatefulWidget {
  const JobsScreen({super.key});

  @override
  ConsumerState<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends ConsumerState<JobsScreen> {
  int? _chip;

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(gameProvider);
    final c = context.rig;
    final sc = context.sc;
    final shown = (_chip ?? v.s.activeChip).clamp(0, v.s.chips.length - 1);
    final chip = v.s.chips[shown];
    final status = BuildStatus.of(v.s, v.snap.incomePerMin);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ScreenHeader(title: 'JOBS', subtitle: 'selesaiin job · buka chip berikutnya'),
      SizedBox(
        height: 34 * sc,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 16 * sc),
          children: [
            for (var i = 0; i < v.s.chips.length; i++)
              _ChipPill(
                label: switch (BuildStatus.socket(v.s, i)) {
                  SocketState.built => v.s.chips[i].node.label,
                  SocketState.building || SocketState.next => '+ ${v.s.chips[i].node.label}',
                  SocketState.locked => v.s.chips[i].node.label,
                },
                locked: BuildStatus.socket(v.s, i) == SocketState.locked,
                selected: i == shown,
                onTap: v.s.chips[i].unlocked ? () => setState(() => _chip = i) : null,
              ),
            _ChipPill(label: 'BOARD', locked: true, selected: false, onTap: () => showSoon(context, 'Lokasi BOARD')),
          ],
        ),
      ),
      if (status != null && !status.building)
        Padding(
          padding: EdgeInsets.fromLTRB(16 * sc, 8 * sc, 16 * sc, 0),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12 * sc, vertical: 8 * sc),
            decoration: c.panel(c.cyan, glow: false),
            child: Row(children: [
              Caps('TARGET ${status.node.label}', color: c.cyan),
              const Spacer(),
              Flexible(
                flex: 4,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${Fmt.money(status.incomePerMin)} / ${Fmt.money(status.targetPerMin)} /MNT',
                    style: Tokens.mono(size: 13 * sc, color: status.incomeOk ? c.money : c.text, weight: FontWeight.w700),
                  ),
                ),
              ),
            ]),
          ),
        ),
      Expanded(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16 * sc, 10 * sc, 16 * sc, 12 * sc),
          children: [
            for (var i = 0; i < Balance.jobsPerChip; i++)
              _StepRow(chipIndex: shown, chip: chip, step: i, last: i == Balance.jobsPerChip - 1),
          ],
        ),
      ),
      if (status != null && status.chip == shown + 1)
        Container(
          padding: EdgeInsets.fromLTRB(16 * sc, 10 * sc, 16 * sc, 12 * sc),
          decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: c.divider))),
          child: BuildPanel(status: status),
        ),
    ]);
  }
}

class _ChipPill extends StatelessWidget {
  const _ChipPill({required this.label, required this.locked, required this.selected, required this.onTap});
  final String label;
  final bool locked;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Padding(
      padding: EdgeInsets.only(right: 6 * sc),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12 * sc),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.cyan : c.cardBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? c.cyan : c.cardBorder, width: 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (locked) ...[
              Icon(Icons.lock_outline, size: 12 * sc, color: c.textMuted),
              SizedBox(width: 4 * sc),
            ],
            Text(label,
                style: Tokens.mono(
                    size: 11 * sc, color: selected ? c.onCyan : (locked ? c.textMuted : c.text), weight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

/// One step of the path: dot + connector line on the left, one job or two with ATAU.
class _StepRow extends ConsumerWidget {
  const _StepRow({required this.chipIndex, required this.chip, required this.step, required this.last});
  final int chipIndex;
  final ChipState chip;
  final int step;
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rig;
    final sc = context.sc;
    final def = Jobs.path(chip.node)[step];
    final done = step < chip.contractIndex;
    final current = step == chip.contractIndex;
    final choice = chip.jobChoices[step];
    final target = Jobs.target(chip.node, step);
    final dotColor = done ? c.money : (current ? c.cyan : c.textMuted);

    Widget card(int o) {
      final job = def.options[o];
      final struck = def.isChoice && choice != null && choice != o;
      final canChoose = def.isChoice && choice == null && step >= chip.contractIndex;
      final picked = def.isChoice && choice == o;
      final border = struck
          ? c.cardBorder
          : done
              ? c.moneyLine
              : (current && (!def.isChoice || picked))
                  ? c.cyan
                  : (canChoose ? c.clock : c.cardBorder);
      return GestureDetector(
        onTap: canChoose ? () => ref.read(gameProvider.notifier).chooseJob(step, o, chip: chipIndex) : null,
        child: Opacity(
          opacity: struck ? 0.45 : 1,
          child: Container(
            padding: EdgeInsets.all(9 * sc),
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(Tokens.rCard),
              border: Border.all(color: border, width: 1.5),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                job.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Tokens.ui(
                  size: 13 * sc,
                  color: c.text,
                  weight: FontWeight.w700,
                ).copyWith(decoration: struck ? TextDecoration.lineThrough : null, decorationColor: c.textDim),
              ),
              SizedBox(height: 2 * sc),
              Text(perkLabel(job), style: Tokens.mono(size: 10.5 * sc, color: c.money, weight: FontWeight.w700)),
              SizedBox(height: 4 * sc),
              if (current && !struck && !canChoose) ...[
                Text('${Fmt.grouped(chip.contractProgress)} / ${Fmt.grouped(target)} req',
                    style: Tokens.mono(size: 10 * sc, color: c.textDim)),
                SizedBox(height: 3 * sc),
                LinearProgressIndicator(
                  value: (chip.contractProgress / target).clamp(0.0, 1.0),
                  minHeight: 4 * sc,
                  color: c.request,
                  backgroundColor: c.divider,
                ),
              ] else
                Text(
                  canChoose ? 'TAP BUAT PILIH' : (done && !struck ? 'SELESAI' : '${Fmt.compact(target)} req'),
                  style: Tokens.mono(size: 10 * sc, color: canChoose ? c.clock : c.textMuted, weight: FontWeight.w600),
                ),
            ]),
          ),
        ),
      );
    }

    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 26 * sc,
          child: Column(children: [
            Container(
              width: 20 * sc,
              height: 20 * sc,
              margin: EdgeInsets.only(top: 10 * sc),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? c.moneyLine : c.bg,
                border: Border.all(color: dotColor, width: 1.5),
              ),
              child: done
                  ? Icon(Icons.check, size: 13 * sc, color: c.buyText)
                  : Text('${step + 1}', style: Tokens.mono(size: 9.5 * sc, color: dotColor, weight: FontWeight.w700)),
            ),
            if (!last)
              Expanded(child: Container(width: 2, color: done ? c.moneyLine : c.divider)),
          ]),
        ),
        SizedBox(width: 8 * sc),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: 10 * sc),
            child: def.isChoice
                ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    Expanded(child: card(0)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 5 * sc),
                      child: Caps('ATAU', color: c.clock, size: 8.5),
                    ),
                    Expanded(child: card(1)),
                  ])
                : card(0),
          ),
        ),
      ]),
    );
  }
}
