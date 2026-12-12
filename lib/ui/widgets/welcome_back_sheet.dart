import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/economy/format.dart';
import '../../core/sim/insight_text.dart';
import '../../core/sim/offline.dart';
import '../../core/sim/simulator.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// Welcome back modal (CLAUDE.md 7.5). Money stays in pendingOffline until a button is pressed.
Future<void> showWelcomeBack(BuildContext context, OfflineResult r) => showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: context.rig.scrim,
      builder: (_) => _WelcomeBack(r),
    );

class _WelcomeBack extends ConsumerWidget {
  const _WelcomeBack(this.r);
  final OfflineResult r;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rig;
    final sc = context.sc;
    final pending = ref.watch(gameProvider.select((v) => v.s.pendingOffline));
    // Gaps that happen while the sheet is open are merged into the controller's result.
    final r = ref.watch(gameProvider.select((v) => v.welcome)) ?? this.r;
    final research = r.events.where((e) => e.type == SimEventType.researchDone).length;
    final built = r.events.where((e) => e.type == SimEventType.chipBuilt).length;
    // Money still unclaimed from an earlier session counts its own time away too.
    final awaySec = ref.watch(gameProvider.select((v) => v.s.pendingOfflineSeconds));
    final awayTok = ref.watch(gameProvider.select((v) => v.s.pendingOfflineTokens));
    final gone = awaySec > r.simulatedSeconds ? awaySec : r.simulatedSeconds;
    final away = r.capSeconds <= 0 ? 0.0 : (gone / r.capSeconds).clamp(0.0, 1.0);

    void claim(double m) {
      final got = ref.read(gameProvider.notifier).claimOffline(multiplier: m);
      showToast(context, '+${Fmt.money(got)} masuk saldo', accent: c.money);
      Navigator.of(context).pop();
    }

    Widget row(IconData icon, Color color, String label, Widget value) => Padding(
          padding: EdgeInsets.symmetric(vertical: 5 * sc),
          child: Row(children: [
            Icon(icon, size: 15 * sc, color: color),
            SizedBox(width: 6 * sc),
            Expanded(child: Caps(label)),
            value,
          ]),
        );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 22 * sc),
      child: Container(
        padding: EdgeInsets.fromLTRB(18 * sc, 18 * sc, 18 * sc, 12 * sc),
        decoration: c.panel(c.moneyLine, radius: 16).copyWith(color: c.cardBg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('WELCOME BACK',
              textAlign: TextAlign.center,
              style: Tokens.mono(size: 13 * sc, color: c.money, weight: FontWeight.w800, letterSpacing: 2)),
          SizedBox(height: 2 * sc),
          Text('Rig lu tetap jalan',
              textAlign: TextAlign.center,
              style: Tokens.ui(size: 18 * sc, color: c.text, weight: FontWeight.w700)),
          SizedBox(height: 14 * sc),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.token_outlined, size: 14 * sc, color: c.token),
            SizedBox(width: 4 * sc),
            Caps('TOKEN TERLAYANI · ${Fmt.compact(awayTok)}'),
          ]),
          SizedBox(height: 6 * sc),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.payments_outlined, size: 28 * sc, color: c.money),
              SizedBox(width: 8 * sc),
              Text('+${Fmt.money(pending)}',
                  style: Tokens.mono(size: 34 * sc, color: c.money, weight: FontWeight.w800)),
            ]),
          ),
          SizedBox(height: 14 * sc),
          Divider(color: c.divider, height: 1),
          row(
            Icons.schedule,
            c.cyan,
            'WAKTU PERGI',
            Text('${Fmt.duration(gone)} / ${Fmt.duration(r.capSeconds)}',
                style: Tokens.mono(size: 12 * sc, color: c.text)),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: away,
              minHeight: 5 * sc,
              color: c.cyan,
              backgroundColor: c.divider,
            ),
          ),
          if (r.elapsedSeconds > r.capSeconds && r.capSeconds > 0)
            Padding(
              padding: EdgeInsets.only(top: 4 * sc),
              child: Text('Lewat batas offline, sisanya nggak dihitung.',
                  style: Tokens.ui(size: 10.5 * sc, color: c.textMuted)),
            ),
          if (r.jobsDone > 0)
            row(
              Icons.flag_outlined,
              c.clock,
              'JOBS SELESAI',
              Text('${r.jobsDone}${r.gemsEarned > 0 ? ' · +${r.gemsEarned} gem' : ''}',
                  style: Tokens.mono(size: 12 * sc, color: c.text)),
            ),
          if (research > 0)
            row(Icons.science_outlined, c.hbm, 'RISET SELESAI',
                Text('$research', style: Tokens.mono(size: 12 * sc, color: c.text))),
          if (built > 0)
            row(Icons.memory, c.cluster, 'CHIP BARU',
                Text('$built', style: Tokens.mono(size: 12 * sc, color: c.text))),
          SizedBox(height: 8 * sc),
          Container(
            padding: EdgeInsets.fromLTRB(10 * sc, 6 * sc, 6 * sc, 6 * sc),
            decoration: BoxDecoration(border: Border(left: BorderSide(color: c.cyan, width: 3))),
            child: Text(InsightText.of(r), style: Tokens.ui(size: 12.5 * sc, color: c.textDim)),
          ),
          SizedBox(height: 14 * sc),
          BuyButton(
            label: 'AMBIL ×2',
            icon: Icons.bolt,
            enabled: true,
            height: 46,
            onTap: () {
              claim(2);
              return false;
            },
          ),
          TextButton(
            onPressed: () => claim(1),
            child: Text('AMBIL ${Fmt.money(pending)}',
                style: Tokens.mono(size: 11 * sc, color: c.textMuted, weight: FontWeight.w600)),
          ),
        ]),
      ),
    );
  }
}
