import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/actions.dart' as game;
import '../../core/economy/build_status.dart';
import '../../core/economy/format.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// Next chip: checklist JOBS + INCOME, price, and the BUILD button or the build timer (6.8, 6.9).
class BuildPanel extends ConsumerWidget {
  const BuildPanel({super.key, required this.status, this.compact = false});
  final BuildStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = status;
    final c = context.rig;
    final sc = context.sc;
    final node = b.node.longName;

    Widget check(bool ok, String label, String value, {double? frac}) => Padding(
          padding: EdgeInsets.only(top: 6 * sc),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(ok ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 14 * sc, color: ok ? c.money : c.textMuted),
              SizedBox(width: 6 * sc),
              Caps(label, color: ok ? c.text : c.textDim),
              SizedBox(width: 8 * sc),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(value, style: Tokens.mono(size: 11 * sc, color: ok ? c.money : c.text)),
                ),
              ),
            ]),
            if (frac != null) ...[
              SizedBox(height: 4 * sc),
              _Bar(frac: frac, color: ok ? c.money : c.cyan),
            ],
          ]),
        );

    if (b.building) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.precision_manufacturing_outlined, size: 16 * sc, color: c.clock),
          SizedBox(width: 6 * sc),
          Caps('BUILD $node', color: c.clock),
          const Spacer(),
          Text(Fmt.duration(b.remainingSeconds!),
              style: Tokens.mono(size: 13 * sc, color: c.text, weight: FontWeight.w700)),
        ]),
        SizedBox(height: 6 * sc),
        _Bar(frac: b.buildFrac, color: c.clock),
        SizedBox(height: 6 * sc),
        Row(children: [
          Expanded(
            child: Text('Tetap jalan waktu app ditutup.', style: Tokens.ui(size: 11 * sc, color: c.textMuted)),
          ),
          RushButton(
            seconds: b.remainingSeconds!,
            onTap: () => ref.read(gameProvider.notifier).rushBuild(),
          ),
        ]),
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!compact)
        Row(children: [
          Caps(b.node.isLocation ? 'LOKASI BERIKUTNYA' : 'CHIP BERIKUTNYA', color: c.textDim),
          const Spacer(),
          Text(node, style: Tokens.mono(size: 14 * sc, color: c.cyan, weight: FontWeight.w800)),
        ]),
      check(b.jobsOk, 'JOBS', '${b.jobsDone} / ${Balance.jobsPerChip}'),
      check(b.incomeOk, 'INCOME', '${Fmt.money(b.incomePerMin)} / ${Fmt.money(b.targetPerMin)} /MNT',
          frac: b.incomeFrac),
      check(b.cashOk, 'HARGA', Fmt.money(b.price)),
      SizedBox(height: 10 * sc),
      BuyButton(
        label: 'BUILD $node · ${Fmt.duration(b.buildSeconds).toUpperCase()}',
        icon: Icons.precision_manufacturing_outlined,
        enabled: b.canBuild,
        height: 38,
        onTap: () {
          final ok = ref.read(gameProvider.notifier).startBuild();
          if (ok) showToast(context, 'Build $node mulai.', accent: c.clock);
          return false;
        },
      ),
    ]);
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.frac, required this.color});
  final double frac;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: frac,
          minHeight: 5 * context.sc,
          color: color,
          backgroundColor: context.rig.divider,
        ),
      );
}

/// "SELESAIKAN ◆ n": finish a timer now with gems (grey when there aren't enough).
class RushButton extends ConsumerWidget {
  const RushButton({super.key, required this.seconds, required this.onTap});
  final double seconds;
  final bool Function() onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rig;
    final sc = context.sc;
    final gems = ref.watch(gameProvider.select((v) => v.s.gems));
    final cost = game.Actions.rushCost(seconds);
    final ok = gems >= cost && cost > 0;
    return Semantics(
      button: true,
      label: 'Selesaikan sekarang, $cost gem',
      child: GestureDetector(
        onTap: () {
          if (!ok) {
            showToast(context, 'Gem kurang: butuh $cost, punya $gems. Ambil gratis di Toko.', accent: c.usersLight);
            return;
          }
          if (onTap()) showToast(context, 'Diselesaiin pakai $cost gem', accent: c.usersLight);
        },
        child: Container(
          height: 26 * sc,
          padding: EdgeInsets.symmetric(horizontal: 9 * sc),
          decoration: BoxDecoration(
            color: ok ? c.usersLight.withValues(alpha: 0.16) : c.divider,
            borderRadius: BorderRadius.circular(Tokens.rPill),
            border: Border.all(color: ok ? c.usersLight : c.cardBorder, width: 1.2),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.bolt_rounded, size: 13 * sc, color: ok ? c.usersLight : c.textMuted),
            SizedBox(width: 3 * sc),
            Text('SELESAIKAN', style: Tokens.mono(size: 9.5 * sc, weight: FontWeight.w800, color: ok ? c.text : c.textMuted)),
            SizedBox(width: 5 * sc),
            Icon(Icons.diamond_outlined, size: 12 * sc, color: ok ? c.usersLight : c.textMuted),
            SizedBox(width: 2 * sc),
            Text('$cost', style: Tokens.mono(size: 10.5 * sc, weight: FontWeight.w800, color: ok ? c.usersLight : c.textMuted)),
          ]),
        ),
      ),
    );
  }
}
