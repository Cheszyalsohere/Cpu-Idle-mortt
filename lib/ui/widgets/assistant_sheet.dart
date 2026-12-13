import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/quiz.dart';
import '../../core/sim/advisor.dart';
import '../../core/sim/status.dart';
import '../../data/kamus.dart';
import '../../state/game_controller.dart';
import '../nav.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'goal_strip.dart';
import 'kamus_sheet.dart';

/// Asisten Rig: offline helper that reads the rig, explains what's happening and quizzes
/// you on the Kamus. Counts as a modal (no Bug Bounty while open).
Future<void> showAssistantSheet(BuildContext context, WidgetRef ref) async {
  final ctl = ref.read(gameProvider.notifier)..modalOpened();
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.rig.cardBg,
      barrierColor: context.rig.scrim,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => const AssistantSheet(),
    );
  } finally {
    ctl.modalClosed();
  }
}

class AssistantSheet extends ConsumerStatefulWidget {
  const AssistantSheet({super.key});

  @override
  ConsumerState<AssistantSheet> createState() => _AssistantSheetState();
}

class _AssistantSheetState extends ConsumerState<AssistantSheet> {
  int _tab = 0; // 0 = cek rig, 1 = kuis
  final _rng = math.Random();
  QuizQuestion? _q;
  int? _picked;
  int _streak = 0;

  void _newQuestion(Kamus k) {
    final src = [
      for (final e in k.entries) QuizSource(id: e.id, name: e.name, text: e.game),
    ];
    setState(() {
      _q = Quiz.next(src, _rng);
      _picked = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final maxH = MediaQuery.sizeOf(context).height * 0.82;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16 * sc, 12 * sc, 16 * sc, 16 * sc),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 36 * sc,
                  height: 4 * sc,
                  decoration: BoxDecoration(color: c.divider, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              SizedBox(height: 12 * sc),
              Row(children: [
                const _Avatar(size: 30),
                SizedBox(width: 10 * sc),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('ASISTEN RIG',
                        style: Tokens.mono(size: 14 * sc, color: c.text, weight: FontWeight.w800, letterSpacing: 1.5)),
                    Text('offline · baca rig lu & ngajarin', style: Tokens.ui(size: 11 * sc, color: c.textMuted)),
                  ]),
                ),
              ]),
              SizedBox(height: 12 * sc),
              Row(children: [
                _TabPill(label: 'CEK RIG', on: _tab == 0, onTap: () => setState(() => _tab = 0)),
                SizedBox(width: 8 * sc),
                _TabPill(label: 'KUIS', on: _tab == 1, onTap: () => setState(() => _tab = 1)),
              ]),
              SizedBox(height: 14 * sc),
              if (_tab == 0) _diagnosis(context) else _quiz(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _diagnosis(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final v = ref.watch(gameProvider);
    final snap = v.snap.forChip(v.s.activeChip);
    final kamus = ref.watch(kamusProvider).valueOrNull;
    if (snap == null) return const SizedBox.shrink();
    final chip = v.s.chips[v.s.activeChip];
    final d = Advisor.diagnose(snap, chip, v.status);
    final col = statusColor(context, v.status);
    final real = kamus?.byId(d.kamusId);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: EdgeInsets.all(12 * sc),
        decoration: BoxDecoration(
          color: col.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10 * sc),
          border: Border.all(color: col, width: 1.4),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(statusIcon(v.status), size: 16 * sc, color: col),
            SizedBox(width: 6 * sc),
            Caps('${chip.node.label} · ${Status.label(v.status, chip.node)}', color: col),
          ]),
          SizedBox(height: 6 * sc),
          Text(d.headline, style: Tokens.ui(size: 15 * sc, color: c.text, weight: FontWeight.w700)),
          SizedBox(height: 8 * sc),
          for (final f in d.facts)
            Padding(
              padding: EdgeInsets.only(bottom: 5 * sc),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: EdgeInsets.only(top: 6 * sc, right: 8 * sc),
                  child: Container(width: 4 * sc, height: 4 * sc, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
                ),
                Expanded(child: Text(f, style: Tokens.ui(size: 12.5 * sc, color: c.textDim))),
              ]),
            ),
        ]),
      ),
      if (real != null) ...[
        SizedBox(height: 12 * sc),
        Container(
          padding: EdgeInsets.fromLTRB(12 * sc, 10 * sc, 12 * sc, 10 * sc),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: c.usersLight, width: 3)),
            color: c.usersLight.withValues(alpha: 0.06),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Caps('DI DUNIA NYATA · ${real.name.toUpperCase()}', color: c.usersLight),
            SizedBox(height: 4 * sc),
            Text(real.real, style: Tokens.ui(size: 12.5 * sc, color: c.textDim)),
          ]),
        ),
      ],
      SizedBox(height: 14 * sc),
      Row(children: [
        if (d.fix != null)
          Expanded(
            child: BuyButton(
              label: 'BENERIN',
              icon: Icons.build_rounded,
              height: 36,
              enabled: true,
              onTap: () {
                Navigator.of(context).pop();
                ref.read(upgradeFocusProvider.notifier).state = null;
                ref.read(upgradeFocusProvider.notifier).state = d.fix;
                return true;
              },
            ),
          ),
        if (d.fix != null) SizedBox(width: 8 * sc),
        Expanded(
          child: _GhostButton(
            label: 'BACA KAMUS',
            onTap: () {
              Navigator.of(context).pop();
              showKamusSheet(context, ref, d.kamusId);
            },
          ),
        ),
      ]),
    ]);
  }

  Widget _quiz(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final kamus = ref.watch(kamusProvider).valueOrNull;
    if (kamus == null || kamus.entries.length < Quiz.optionCount) {
      return SizedBox(height: 120 * sc, child: Center(child: CircularProgressIndicator(color: c.cyan)));
    }
    final q = _q;
    if (q == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _q == null) _newQuestion(kamus);
      });
      return SizedBox(height: 120 * sc);
    }
    final answered = _picked != null;
    final right = _picked == q.answer;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Caps('KOMPONEN APA INI?', color: c.cyan),
        const Spacer(),
        Icon(Icons.local_fire_department_rounded, size: 14 * sc, color: c.clock),
        SizedBox(width: 3 * sc),
        Text('$_streak', style: Tokens.mono(size: 12 * sc, color: c.clock, weight: FontWeight.w800)),
        SizedBox(width: 10 * sc),
        Icon(Icons.diamond_outlined, size: 13 * sc, color: c.usersLight),
        SizedBox(width: 3 * sc),
        Text('+${Balance.quizGems} / benar', style: Tokens.mono(size: 11 * sc, color: c.usersLight)),
      ]),
      SizedBox(height: 8 * sc),
      Container(
        padding: EdgeInsets.all(12 * sc),
        decoration: c.panel(c.cyan, glow: false),
        child: Text(q.prompt, style: Tokens.ui(size: 13 * sc, color: c.text)),
      ),
      SizedBox(height: 10 * sc),
      for (var i = 0; i < q.options.length; i++)
        Padding(
          padding: EdgeInsets.only(bottom: 8 * sc),
          child: _Option(
            key: ValueKey('quiz-opt-$i'),
            label: q.options[i],
            state: !answered
                ? _OptState.idle
                : i == q.answer
                    ? _OptState.right
                    : i == _picked
                        ? _OptState.wrong
                        : _OptState.dim,
            onTap: answered
                ? null
                : () {
                    setState(() {
                      _picked = i;
                      if (i == q.answer) {
                        _streak++;
                        ref.read(gameProvider.notifier).quizReward();
                      } else {
                        _streak = 0;
                      }
                    });
                  },
          ),
        ),
      if (answered) ...[
        SizedBox(height: 4 * sc),
        Text(
          right ? 'Bener! +${Balance.quizGems} gem.' : 'Salah, jawabannya ${q.options[q.answer]}.',
          style: Tokens.ui(size: 12.5 * sc, color: right ? c.money : c.danger, weight: FontWeight.w700),
        ),
        SizedBox(height: 10 * sc),
        Row(children: [
          Expanded(
            child: _GhostButton(
              label: 'BACA KAMUS',
              onTap: () {
                Navigator.of(context).pop();
                showKamusSheet(context, ref, q.id);
              },
            ),
          ),
          SizedBox(width: 8 * sc),
          Expanded(
            child: BuyButton(
              label: 'SOAL BERIKUTNYA',
              height: 36,
              enabled: true,
              onTap: () {
                _newQuestion(kamus);
                return true;
              },
            ),
          ),
        ]),
      ],
    ]);
  }
}

/// Small round robot face used for the assistant.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final d = size * context.sc;
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.cyan, c.hbm],
        ),
        boxShadow: c.isDark ? [BoxShadow(color: c.cyan.withValues(alpha: 0.35), blurRadius: 8)] : null,
      ),
      child: Icon(Icons.smart_toy_rounded, size: d * 0.6, color: c.isDark ? c.bg : Colors.white),
    );
  }
}

/// Button that opens the assistant (goal strip).
class AssistantButton extends ConsumerWidget {
  const AssistantButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
        button: true,
        label: 'Asisten Rig',
        child: GestureDetector(onTap: () => showAssistantSheet(context, ref), child: const _Avatar(size: 22)),
      );
}

class _TabPill extends StatelessWidget {
  const _TabPill({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 28 * sc,
        padding: EdgeInsets.symmetric(horizontal: 14 * sc),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? c.cyan : Colors.transparent,
          borderRadius: BorderRadius.circular(Tokens.rPill),
          border: Border.all(color: on ? c.cyan : c.cardBorder, width: 1.2),
        ),
        child: Text(label,
            style: Tokens.mono(size: 11 * sc, weight: FontWeight.w800, color: on ? (c.isDark ? c.bg : Colors.white) : c.textDim)),
      ),
    );
  }
}

class _GhostButton extends StatelessWidget {
  const _GhostButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 36 * sc,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8 * sc),
          border: Border.all(color: c.cyan, width: 1.4),
        ),
        child: Text(label, style: Tokens.mono(size: 11.5 * sc, color: c.cyan, weight: FontWeight.w800)),
      ),
    );
  }
}

enum _OptState { idle, right, wrong, dim }

class _Option extends StatelessWidget {
  const _Option({super.key, required this.label, required this.state, required this.onTap});
  final String label;
  final _OptState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final col = switch (state) {
      _OptState.right => c.money,
      _OptState.wrong => c.danger,
      _OptState.idle => c.cardBorder,
      _OptState.dim => c.divider,
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 40 * sc,
        padding: EdgeInsets.symmetric(horizontal: 12 * sc),
        decoration: BoxDecoration(
          color: state == _OptState.right || state == _OptState.wrong ? col.withValues(alpha: 0.12) : null,
          borderRadius: BorderRadius.circular(8 * sc),
          border: Border.all(color: col, width: 1.4),
        ),
        child: Row(children: [
          Expanded(
            child: Text(label,
                style: Tokens.ui(
                    size: 13 * sc,
                    weight: FontWeight.w600,
                    color: state == _OptState.dim ? c.textMuted : c.text)),
          ),
          if (state == _OptState.right) Icon(Icons.check_circle_rounded, size: 18 * sc, color: c.money),
          if (state == _OptState.wrong) Icon(Icons.cancel_rounded, size: 18 * sc, color: c.danger),
        ]),
      ),
    );
  }
}
