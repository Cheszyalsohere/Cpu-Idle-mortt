import 'dart:math' as math;
import 'dart:ui';

import '../../core/economy/format.dart';
import '../layout.dart';
import '../rig_frame.dart';
import 'rig_paint.dart';

/// Left column: CLOCK (sine wave), HBM (memory stack), PSU (8 slots + load bar).
abstract final class SidePanels {
  static final _wave = Path();

  static void paint(Canvas canvas, RigLayout l, RigFrame f, RigPaint p, double t) {
    _clock(canvas, l.clock, f, p, t);
    _hbm(canvas, l.hbm, f, p);
    _psu(canvas, l.psu, f, p);
  }

  static void _clock(Canvas canvas, Rect r, RigFrame f, RigPaint p, double t) {
    final c = p.c.clock;
    final s = p.s;
    p.panel(canvas, r, c);
    p.label(canvas, 'CLOCK', r.topLeft + Offset(6 * s, 5 * s), c);

    // Wave: frequency follows GHz, scrolls with time.
    final wave = Rect.fromLTRB(r.left + 6 * s, r.top + 22 * s, r.right - 6 * s, r.bottom - 32 * s);
    if (wave.height > 6 * s) {
      _wave.reset();
      final cycles = 1.2 + f.clockGHz * 0.8;
      for (var x = 0.0; x <= wave.width; x += 2 * s) {
        final y = wave.center.dy + math.sin((x / wave.width * cycles + t * 0.8) * 2 * math.pi) * wave.height * 0.38;
        if (x == 0) {
          _wave.moveTo(wave.left + x, y);
        } else {
          _wave.lineTo(wave.left + x, y);
        }
      }
      canvas.drawPath(_wave, p.stroke(c, 1.6));
    }
    p.label(canvas, 'C${f.selected + 1}', Offset(r.left + 6 * s, r.bottom - 30 * s), p.c.textMuted);
    p.text(canvas, f.clockGHz.toStringAsFixed(2), Offset(r.left + 6 * s, r.bottom - 21 * s), p.style(13, p.c.text));
    p.label(canvas, 'GHz', Offset(r.right - 6 * s, r.bottom - 17 * s), p.c.textMuted, align: 1);
  }

  static void _hbm(Canvas canvas, Rect r, RigFrame f, RigPaint p) {
    final c = p.c.hbm;
    final s = p.s;
    p.panel(canvas, r, c);
    p.label(canvas, 'HBM', r.topLeft + Offset(6 * s, 5 * s), c);

    // Memory stack: 4 layered dies.
    final stack = Rect.fromLTRB(r.left + 10 * s, r.top + 22 * s, r.right - 10 * s, r.bottom - 32 * s);
    if (stack.height > 8 * s) {
      const layers = 4;
      final lh = stack.height / layers;
      for (var i = 0; i < layers; i++) {
        final lr = Rect.fromLTWH(stack.left + i * 1.5 * s, stack.top + i * lh, stack.width - 3 * s, lh - 2 * s);
        canvas.drawRRect(
          RRect.fromRectAndRadius(lr, Radius.circular(2 * s)),
          p.fill(c.withValues(alpha: 0.18 + 0.12 * i)),
        );
        canvas.drawRRect(RRect.fromRectAndRadius(lr, Radius.circular(2 * s)), p.stroke(c, 1));
      }
    }
    p.label(canvas, 'C${f.selected + 1}', Offset(r.left + 6 * s, r.bottom - 30 * s), p.c.textMuted);
    p.text(canvas, Fmt.compact(f.hbmTok), Offset(r.left + 6 * s, r.bottom - 21 * s), p.style(13, p.c.text));
    p.label(canvas, 'tok/s', Offset(r.right - 6 * s, r.bottom - 17 * s), p.c.textMuted, align: 1);
  }

  static void _psu(Canvas canvas, Rect r, RigFrame f, RigPaint p) {
    final over = f.watts > f.psuCap;
    final c = over ? p.c.danger : p.c.psu;
    final s = p.s;
    p.panel(canvas, r, c);
    p.label(canvas, 'PSU', r.topLeft + Offset(6 * s, 5 * s), over ? c : p.c.psuBright);

    // 8 power slots (2×4), lit by load.
    final grid = Rect.fromLTRB(r.left + 8 * s, r.top + 22 * s, r.right - 8 * s, r.bottom - 46 * s);
    if (grid.height > 10 * s) {
      final lit = (f.psuLoad * 8).ceil().clamp(0, 8);
      final cw = (grid.width - 4 * s) / 2;
      final ch = math.min((grid.height - 9 * s) / 4, cw * 0.7);
      for (var i = 0; i < 8; i++) {
        final col = i % 2;
        final row = 3 - i ~/ 2;
        final cell = Rect.fromLTWH(grid.left + col * (cw + 4 * s), grid.top + row * (ch + 3 * s), cw, ch);
        final rr = RRect.fromRectAndRadius(cell, Radius.circular(2 * s));
        if (i < lit) canvas.drawRRect(rr, p.fill(p.c.psuBright.withValues(alpha: 0.75)));
        canvas.drawRRect(rr, p.stroke(i < lit ? p.c.psuBright : p.c.divider, 1));
      }
    }

    p.text(canvas, Fmt.watts(f.watts), Offset(r.left + 6 * s, r.bottom - 42 * s), p.style(12, p.c.text));
    p.label(
      canvas,
      'dari ${Fmt.watts(f.psuCap)}',
      Offset(r.left + 6 * s, r.bottom - 26 * s),
      p.c.textMuted,
      maxWidth: r.width - 12 * s,
    );
    p.bar(
      canvas,
      Rect.fromLTWH(r.left + 6 * s, r.bottom - 11 * s, r.width - 12 * s, 4 * s),
      f.psuLoad,
      over ? p.c.danger : p.c.psuBright,
    );
  }
}
