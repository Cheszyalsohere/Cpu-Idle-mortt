import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/economy/format.dart';
import '../../core/economy/prestige.dart';
import '../../core/models/game_state.dart';
import '../../state/game_controller.dart';
import '../nav.dart';
import '../theme/tokens.dart';
import 'bottom_nav.dart';
import 'celebration.dart';
import 'common.dart';
import 'rig_dialog.dart';

/// Board card RILIS MODEL (6.16): shown once 3nm is built this run.
class ReleaseCard extends ConsumerWidget {
  const ReleaseCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(gameProvider).s;
    final c = context.rig;
    final sc = context.sc;
    final min = Prestige.releaseMin(s);
    final frac = (s.prestige.runEarned / min).clamp(0.0, 1.0);
    final next = s.prestige.modelVersion + 1;
    final ok = Prestige.canRelease(s);
    return Container(
      padding: EdgeInsets.all(12 * sc),
      decoration: c.panel(c.hbm, radius: 10).copyWith(color: c.cardBg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.rocket_launch_outlined, size: 18 * sc, color: c.hbm),
          SizedBox(width: 6 * sc),
          Text('RILIS MODEL', style: Tokens.mono(size: 13 * sc, color: c.hbm, weight: FontWeight.w800, letterSpacing: 1.5)),
          const Spacer(),
          Text('+${Fmt.compact(Prestige.pGain(s))} P',
              style: Tokens.mono(size: 16 * sc, color: c.money, weight: FontWeight.w800)),
        ]),
        SizedBox(height: 4 * sc),
        Text('Rig lu udah nge-train model. Rilis buat dapet Parameter, lalu mulai ulang lebih kuat.',
            style: Tokens.ui(size: 11 * sc, color: c.textDim)),
        SizedBox(height: 8 * sc),
        Row(children: [
          const Caps('INCOME RUN INI'),
          const Spacer(),
          Text('${Fmt.money(s.prestige.runEarned)} / ${Fmt.money(min)}',
              style: Tokens.mono(size: 11 * sc, color: c.text)),
        ]),
        SizedBox(height: 4 * sc),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: frac,
            minHeight: 5 * sc,
            color: c.hbm,
            backgroundColor: c.rigBorder,
          ),
        ),
        SizedBox(height: 10 * sc),
        BuyButton(
          label: 'RILIS MODEL v$next',
          enabled: ok,
          height: 36,
          onTap: () {
            showReleaseConfirm(context, ref);
            return false;
          },
        ),
      ]),
    );
  }
}

/// Confirmation: what resets, what stays, P gained, then hold 2 s to release.
Future<void> showReleaseConfirm(BuildContext context, WidgetRef ref) async {
  final released = await showRigDialog<double>(context, ref, (ctx) => const _ReleaseDialog());
  if (released == null || released <= 0 || !context.mounted) return;
  final v = ref.read(gameProvider).s.prestige.modelVersion;
  showCelebration(context,
      title: 'MODEL v$v DIRILIS', subtitle: '+${Fmt.compact(released)} P', color: context.rig.hbm, big: true);
  ref.read(labModelTabProvider.notifier).state = true;
  ref.read(navProvider.notifier).state = NavTab.lab;
}

class _ReleaseDialog extends ConsumerWidget {
  const _ReleaseDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(gameProvider).s;
    final c = context.rig;
    final sc = context.sc;
    Widget list(String title, Color color, List<String> items) => Expanded(
          child: Container(
            padding: EdgeInsets.all(8 * sc),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withValues(alpha: 0.6)),
              color: color.withValues(alpha: 0.06),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Caps(title, color: color),
              SizedBox(height: 4 * sc),
              for (final i in items)
                Padding(
                  padding: EdgeInsets.only(top: 2 * sc),
                  child: Text('· $i', style: Tokens.ui(size: 10.5 * sc, color: c.textDim)),
                ),
            ]),
          ),
        );

    return RigModal(
      title: 'RILIS MODEL v${s.prestige.modelVersion + 1}',
      color: c.hbm,
      icon: Icons.rocket_launch_outlined,
      showOk: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('+${Fmt.compact(Prestige.pGain(s))} P',
            textAlign: TextAlign.center,
            style: Tokens.mono(size: 32 * sc, color: c.money, weight: FontWeight.w800)),
        Text('Parameter buat upgrade permanen di Lab · MODEL',
            textAlign: TextAlign.center, style: Tokens.ui(size: 11 * sc, color: c.textDim)),
        SizedBox(height: 12 * sc),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            list('DI-RESET', c.danger, [
              'semua chip balik ke 7nm awal',
              'uang jadi ${Fmt.money(_startCashAfter(s))}',
              'jobs & pilihan',
              'build yang jalan',
              'antrean',
            ]),
            SizedBox(width: 8 * sc),
            list('TETAP', c.money, [
              'riset & slot',
              'gem',
              'kartu crew & model',
              'Bench',
              'P & upgrade P',
              'boost yang jalan',
            ]),
          ]),
        ),
        SizedBox(height: 14 * sc),
        HoldButton(
          label: 'TAHAN 2 DETIK BUAT RILIS',
          color: c.hbm,
          onDone: () {
            final g = ref.read(gameProvider.notifier).releaseModel();
            Navigator.of(context).pop(g);
          },
        ),
        SizedBox(height: 8 * sc),
        GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Padding(
            padding: EdgeInsets.all(6 * sc),
            child: Text('BATAL',
                textAlign: TextAlign.center, style: Tokens.mono(size: 11 * sc, color: c.textMuted)),
          ),
        ),
      ]),
    );
  }

  static double _startCashAfter(GameState s) => Prestige.startCash(s);
}

/// Button that fires only after being held for [hold]; the fill shows the progress.
class HoldButton extends StatefulWidget {
  const HoldButton({
    super.key,
    required this.label,
    required this.color,
    required this.onDone,
    this.hold = const Duration(seconds: 2),
  });
  final String label;
  final Color color;
  final VoidCallback onDone;
  final Duration hold;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: widget.hold)
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed) {
        HapticFeedback.heavyImpact();
        widget.onDone();
      }
    });

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  void _down() => _a.forward();
  void _up() {
    if (_a.status != AnimationStatus.completed) _a.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return GestureDetector(
      onTapDown: (_) => _down(),
      onTapUp: (_) => _up(),
      onTapCancel: _up,
      child: AnimatedBuilder(
        animation: _a,
        builder: (_, _) => Container(
          height: 44 * sc,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: widget.color, width: 1.5),
          ),
          child: Stack(fit: StackFit.expand, children: [
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: _a.value,
              child: ColoredBox(color: widget.color.withValues(alpha: 0.45)),
            ),
            Center(
              child: Text(widget.label,
                  style: Tokens.mono(size: 12 * sc, color: c.text, weight: FontWeight.w800, letterSpacing: 1)),
            ),
          ]),
        ),
      ),
    );
  }
}
