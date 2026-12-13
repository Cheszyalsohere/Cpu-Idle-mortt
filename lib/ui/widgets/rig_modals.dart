import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/cards.dart';
import '../../core/economy/format.dart';
import '../../core/economy/prestige.dart';
import '../../core/models/collection.dart';
import '../../core/models/game_state.dart';
import '../../core/sim/bench.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'rig_dialog.dart';

// --- Boost (6.14) ---

Future<void> showBoostModal(BuildContext context, WidgetRef ref) =>
    showRigDialog<void>(context, ref, (_) => const _BoostModal());

class _BoostModal extends ConsumerWidget {
  const _BoostModal();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remaining = ref.watch(gameProvider.select((v) => Map.of(v.s.boostRemaining)));
    final c = context.rig;
    final sc = context.sc;

    Widget row(BoostType t, IconData icon, Color color, String name, String tag, String desc) {
      final left = remaining[t] ?? 0;
      final full = left >= Balance.boostMaxSeconds - 1;
      return Padding(
        padding: EdgeInsets.only(bottom: 10 * sc),
        child: Container(
          padding: EdgeInsets.all(10 * sc),
          decoration: c.panel(left > 0 ? color : c.cardBorder, glow: false),
          child: Row(
            children: [
              Container(
                width: 38 * sc,
                height: 38 * sc,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 1.5),
                ),
                child: Icon(icon, size: 20 * sc, color: color),
              ),
              SizedBox(width: 10 * sc),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          name,
                          style: Tokens.mono(size: 12 * sc, color: c.text, weight: FontWeight.w800),
                        ),
                        SizedBox(width: 6 * sc),
                        Caps(tag, color: color, size: 9),
                      ],
                    ),
                    SizedBox(height: 2 * sc),
                    Text(
                      desc,
                      style: Tokens.ui(size: 10.5 * sc, color: c.textDim),
                    ),
                    SizedBox(height: 5 * sc),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: (left / Balance.boostMaxSeconds).clamp(0.0, 1.0),
                              minHeight: 4 * sc,
                              color: color,
                              backgroundColor: c.divider,
                            ),
                          ),
                        ),
                        SizedBox(width: 6 * sc),
                        Text(
                          left > 0 ? Fmt.duration(left) : '0m',
                          style: Tokens.mono(size: 10 * sc, color: c.textDim),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8 * sc),
              SizedBox(
                width: 68 * sc,
                child: BuyButton(
                  label: full ? 'MAX' : '+5 MNT',
                  enabled: !full,
                  height: 32,
                  onTap: () {
                    ref.read(gameProvider.notifier).addBoost(t);
                    return false;
                  },
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RigModal(
      title: 'BOOST',
      icon: Icons.bolt,
      color: c.cyan,
      child: Column(
        children: [
          row(BoostType.income, Icons.payments_outlined, c.money, 'INCOME', '×2', 'Token dibayar dobel.'),
          row(BoostType.jobs, Icons.flag_outlined, c.clock, 'JOBS', '×2', 'Progres job dua kali lebih cepat.'),
          row(BoostType.cooling, Icons.ac_unit, c.temp, 'COOLING', 'NO THROTTLE', 'Chip nggak bakal throttle.'),
          Text(
            'Gratis. Tiap tap +5 menit, maks 60 menit. Tetap jalan waktu app ditutup.',
            textAlign: TextAlign.center,
            style: Tokens.ui(size: 11 * sc, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

// --- Bench (6.13) ---

Future<void> showBenchModal(BuildContext context, WidgetRef ref) =>
    showRigDialog<void>(context, ref, (_) => const _BenchModal());

class _BenchModal extends ConsumerWidget {
  const _BenchModal();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(gameProvider);
    final s = v.s;
    final c = context.rig;
    final sc = context.sc;
    final best = s.bestMinuteTok;
    final lab = Bench.labPricingMult(s);
    final at = s.bestMinuteAtMs > 0 ? DateTime.fromMillisecondsSinceEpoch(s.bestMinuteAtMs) : null;
    String two(int n) => n.toString().padLeft(2, '0');
    final when = at == null ? '' : ' · ${two(at.day)}/${two(at.month)} ${two(at.hour)}:${two(at.minute)}';

    Widget line(String label, String value, {Color? color, String? sub}) => Padding(
      padding: EdgeInsets.symmetric(vertical: 4 * sc),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Caps(label, color: color ?? c.textDim),
                if (sub != null)
                  Text(
                    sub,
                    style: Tokens.ui(size: 10 * sc, color: c.textMuted),
                  ),
              ],
            ),
          ),
          Text(
            value,
            style: Tokens.mono(size: 12 * sc, color: color ?? c.text, weight: FontWeight.w700),
          ),
        ],
      ),
    );

    return RigModal(
      title: 'BENCH',
      icon: Icons.speed,
      color: c.clock,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.speed, size: 26 * sc, color: c.clock),
              SizedBox(width: 6 * sc),
              Text(
                Fmt.compact(Bench.value(s)),
                style: Tokens.mono(size: 32 * sc, color: c.text, weight: FontWeight.w800),
              ),
            ],
          ),
          Text(
            'benchmark rig lu · nggak pernah turun',
            textAlign: TextAlign.center,
            style: Tokens.ui(size: 11.5 * sc, color: c.textDim),
          ),
          SizedBox(height: 8 * sc),
          Text(
            'Dihitung dari token terlayani terbanyak dalam satu menit (semua chip, waktu app kebuka), '
            'dikali bonus. Rumusnya 10 × √(token × bonus).',
            style: Tokens.ui(size: 11 * sc, color: c.textDim),
          ),
          SizedBox(height: 8 * sc),
          Divider(color: c.divider, height: 1),
          line(
            'MENIT TERBAIK',
            Fmt.compact(best),
            sub: best > 0 ? '${s.chips[s.bestMinuteChip.clamp(0, s.chips.length - 1)].node.label}$when' : 'belum ada',
          ),
          line('LAB PRICING', '×${lab.toStringAsFixed(2)}'),
          line(
            'MODEL v${s.prestige.modelVersion}',
            '×${Prestige.incomeMult(s).toStringAsFixed(2)}',
            sub: 'Model Scale',
          ),
          line(
            'MODEL CARDS',
            '×${Cards.modelCardMult(s).toStringAsFixed(2)}',
            sub: '${Cards.ownedIn(s, CardCatalog.models)}/${CardCatalog.models.length} kartu',
          ),
          line(
            'KOLEKSI',
            '×${Cards.collectionMult(s).toStringAsFixed(2)}',
            sub: '${Cards.completeSets(s)}/4 set lengkap',
          ),
          Divider(color: c.divider, height: 1),
          line('BENCH', Fmt.compact(Bench.value(s)), color: c.clock),
          SizedBox(height: 8 * sc),
          Row(
            children: [
              const Caps('MENIT INI'),
              const Spacer(),
              Text(
                '${Fmt.compact(v.minuteTok)} tok · ${v.minuteSeconds.floor()}s',
                style: Tokens.mono(size: 11 * sc, color: c.text),
              ),
            ],
          ),
          SizedBox(height: 4 * sc),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: best <= 0
                  ? (v.minuteSeconds / Balance.benchWindowSeconds).clamp(0.0, 1.0)
                  : (v.minuteTok / best).clamp(0.0, 1.0),
              minHeight: 5 * sc,
              color: c.clock,
              backgroundColor: c.divider,
            ),
          ),
          SizedBox(height: 6 * sc),
          Text(
            best <= 0
                ? 'Rekor pertama kecatat setelah satu menit penuh.'
                : 'Layani ${Fmt.compact(best)} tok menit ini buat naikin. Upgrade BOTTLENECK.',
            style: Tokens.ui(size: 11 * sc, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

// --- Bug Bounty (6.11) ---

/// Red outline bug icon in the top-right of the rig; blinks slowly (6.11).
class BugIcon extends ConsumerWidget {
  const BugIcon({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(gameProvider.select((v) => v.bugVisible));
    return visible ? const _BlinkingBug() : const SizedBox.shrink();
  }
}

class _BlinkingBug extends ConsumerStatefulWidget {
  const _BlinkingBug();

  @override
  ConsumerState<_BlinkingBug> createState() => _BlinkingBugState();
}

class _BlinkingBugState extends ConsumerState<_BlinkingBug> with SingleTickerProviderStateMixin {
  late final AnimationController _blink;
  bool _tapped = false;

  @override
  void initState() {
    super.initState();
    _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Semantics(
      button: true,
      label: 'Bug ketemu',
      child: GestureDetector(
        onTap: () {
          if (_tapped) return; // one popup per bug, even on a fast double tap
          _tapped = true;
          final bounty = ref.read(gameProvider.notifier).tapBug();
          showBugModal(context, ref, bounty);
        },
        child: AnimatedBuilder(
          animation: _blink,
          builder: (_, child) =>
              Opacity(opacity: 0.55 + 0.45 * (0.5 + 0.5 * math.cos(_blink.value * 2 * math.pi)), child: child),
          child: Container(
            width: 34 * sc,
            height: 34 * sc,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.danger.withValues(alpha: 0.12),
              border: Border.all(color: c.danger, width: 1.8),
            ),
            child: Icon(Icons.bug_report_outlined, size: 20 * sc, color: c.danger),
          ),
        ),
      ),
    );
  }
}

/// The bug icon is gone from the tree as soon as it is tapped, so its `ref` dies with it:
/// grab the controller now and use that inside the dialog.
Future<void> showBugModal(BuildContext context, WidgetRef ref, double bounty) {
  final ctl = ref.read(gameProvider.notifier);
  return showRigDialog<void>(context, ref, (ctx) {
    final c = ctx.rig;
    final sc = ctx.sc;
    return RigModal(
      title: 'BUG KETEMU',
      color: c.danger,
      showOk: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 72 * sc,
              height: 72 * sc,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.danger.withValues(alpha: 0.18),
                border: Border.all(color: c.danger, width: 2),
              ),
              child: Icon(Icons.bug_report_outlined, size: 38 * sc, color: c.danger),
            ),
          ),
          SizedBox(height: 10 * sc),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '+${Fmt.money(bounty)}',
              style: Tokens.mono(size: 34 * sc, color: c.money, weight: FontWeight.w800),
            ),
          ),
          const Center(child: Caps('BOUNTY')),
          SizedBox(height: 4 * sc),
          Text(
            '15 menit income semua chip.',
            textAlign: TextAlign.center,
            style: Tokens.ui(size: 11 * sc, color: c.textMuted),
          ),
          SizedBox(height: 14 * sc),
          BuyButton(
            label: 'FIX',
            icon: Icons.build_outlined,
            enabled: true,
            height: 44,
            onTap: () {
              ctl.claimBug(bounty);
              showToast(ctx, '+${Fmt.money(bounty)} bounty masuk', accent: c.money);
              Navigator.of(ctx).pop();
              return false;
            },
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'ABAIKAN',
              style: Tokens.mono(size: 11 * sc, color: c.textMuted, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  });
}
