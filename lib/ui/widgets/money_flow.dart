import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/economy/format.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';

/// "$" particles from the billing pill to the wallet plus a floating "+$x"
/// under the wallet each second (CLAUDE.md 8.1, 10). Draws over the top bar
/// and billing row, ignores touches.
class MoneyFlow extends ConsumerStatefulWidget {
  const MoneyFlow({super.key});

  @override
  ConsumerState<MoneyFlow> createState() => _MoneyFlowState();
}

class _Dollar {
  bool active = false;
  double t = 0;
  double dur = 1;
  double bend = 0;
}

class _Floater {
  String text = '';
  double t = 1; // 1 = finished
}

class _MoneyFlowState extends ConsumerState<MoneyFlow> with SingleTickerProviderStateMixin {
  static const _maxDollars = 14;
  late final Ticker _ticker = createTicker(_tick);
  final _repaint = ValueNotifier<int>(0);
  final _dollars = List.generate(_maxDollars, (_) => _Dollar());
  final _floaters = List.generate(3, (_) => _Floater());
  final _rng = math.Random(3);
  Duration _last = Duration.zero;
  double _acc = 0;
  double _sinceFloat = 0;
  double _income = 0;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = now;
    for (final d in _dollars) {
      if (!d.active) continue;
      d.t += dt / d.dur;
      if (d.t >= 1) d.active = false;
    }
    for (final f in _floaters) {
      if (f.t < 1) f.t = math.min(1, f.t + dt / 1.1);
    }
    if (_income > 0) {
      // More income → more "$", on a log scale so it stays readable.
      final rate = (0.8 + math.log(1 + _income) / math.ln10 * 0.7).clamp(0.8, 5.0);
      _acc = math.min(_acc + rate * dt, 2);
      while (_acc >= 1) {
        _acc -= 1;
        final d = _dollars.where((d) => !d.active).firstOrNull;
        if (d == null) break;
        d
          ..active = true
          ..t = 0
          ..dur = 0.9 + _rng.nextDouble() * 0.3
          ..bend = -10 - _rng.nextDouble() * 14;
      }
      _sinceFloat += dt;
      if (_sinceFloat >= 1) {
        _sinceFloat = 0;
        final f = _floaters.reduce((a, b) => a.t >= b.t ? a : b);
        f
          ..text = '+${Fmt.money(_income)}'
          ..t = 0;
      }
    }
    _repaint.value++;
  }

  @override
  Widget build(BuildContext context) {
    _income = ref.watch(gameProvider.select((v) => v.incomePerSec));
    return IgnorePointer(
      child: CustomPaint(
        painter: _MoneyPainter(_repaint, _dollars, _floaters, context.rig, context.sc),
        size: Size.infinite,
      ),
    );
  }
}

class _MoneyPainter extends CustomPainter {
  _MoneyPainter(Listenable repaint, this.dollars, this.floaters, this.c, this.sc) : super(repaint: repaint);

  final List<_Dollar> dollars;
  final List<_Floater> floaters;
  final RigColors c;
  final double sc;

  @override
  void paint(Canvas canvas, Size size) {
    // Billing pill center → wallet center (390 base: pill ≈ x 190, y 75; wallet ≈ x 318, y 26).
    final start = Offset(190 * sc, 75 * sc);
    final end = Offset(size.width - 72 * sc, 27 * sc);
    final style = Tokens.mono(size: 10 * sc, color: c.money, weight: FontWeight.w800);
    for (final d in dollars) {
      if (!d.active) continue;
      final t = d.t;
      final ctrl = Offset((start.dx + end.dx) / 2, math.min(start.dy, end.dy) + d.bend * sc);
      final a = (1 - t) * (1 - t);
      final b = 2 * (1 - t) * t;
      final cc = t * t;
      final pos = Offset(a * start.dx + b * ctrl.dx + cc * end.dx, a * start.dy + b * ctrl.dy + cc * end.dy);
      final alpha = t < 0.1 ? t / 0.1 : (t > 0.85 ? (1 - t) / 0.15 : 1.0);
      _text(canvas, '\$', pos, style.copyWith(color: c.money.withValues(alpha: alpha)));
    }
    final fStyle = Tokens.mono(size: 10 * sc, color: c.money, weight: FontWeight.w700);
    for (final f in floaters) {
      if (f.t >= 1) continue;
      final pos = Offset(size.width - 60 * sc, (52 - 14 * f.t) * sc);
      _text(canvas, f.text, pos, fStyle.copyWith(color: c.money.withValues(alpha: 1 - f.t)));
    }
  }

  void _text(Canvas canvas, String s, Offset center, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_MoneyPainter old) => old.c != c || old.sc != sc;
}
