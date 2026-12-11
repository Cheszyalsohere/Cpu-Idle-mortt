import 'dart:math' as math;
import 'dart:ui';

import '../../core/balance.dart';
import '../layout.dart';
import '../rig_frame.dart';
import 'rig_paint.dart';

/// Right column: HEAT OUT, radiator stripes, 2×4 fan grid, cooling label + temperature.
abstract final class CoolingPainter {
  static final _blade = Path();

  static void paint(Canvas canvas, RigLayout l, RigFrame f, RigPaint p, double fanAngle) {
    _radiator(canvas, l, f, p);
    _fans(canvas, l.fans, f, p, fanAngle);
    _temp(canvas, l.temp, f, p);
  }

  static void _radiator(Canvas canvas, RigLayout l, RigFrame f, RigPaint p) {
    final s = p.s;
    final c = p.c.heat;
    p.label(canvas, 'HEAT OUT', Offset(l.heatLabel.center.dx, l.heatLabel.top), c, align: 0.5);
    final r = l.radiator;
    p.panel(canvas, r, c);
    // Horizontal fins; brighter when hotter.
    final heat = ((f.temp - Balance.tempBase) / (f.tempLimit - Balance.tempBase)).clamp(0.15, 1.0);
    final fins = math.max(4, (r.height / (7 * s)).floor());
    final step = (r.height - 10 * s) / fins;
    final paint = p.stroke(c.withValues(alpha: 0.35 + 0.6 * heat), 1.4);
    for (var i = 0; i <= fins; i++) {
      final y = r.top + 5 * s + i * step;
      canvas.drawLine(Offset(r.left + 6 * s, y), Offset(r.right - 6 * s, y), paint);
    }
  }

  static void _fans(Canvas canvas, Rect r, RigFrame f, RigPaint p, double angle) {
    final s = p.s;
    const cols = 2;
    const rows = 4;
    final g = 4 * s;
    final cell = math.min((r.width - g) / cols, (r.height - (rows - 1) * g) / rows);
    final x0 = r.center.dx - (cols * cell + g) / 2;
    final y0 = r.bottom - (rows * cell + (rows - 1) * g);
    for (var i = 0; i < cols * rows; i++) {
      final row = rows - 1 - i ~/ cols;
      final rect = Rect.fromLTWH(x0 + (i % cols) * (cell + g), y0 + row * (cell + g), cell, cell);
      final on = i < f.fanCount;
      final color = on ? p.c.temp : p.c.divider;
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(3 * s)), p.stroke(color, 1.1));
      if (!on) continue;
      // 3 blades, rotating.
      final ctr = rect.center;
      final rad = cell * 0.36;
      canvas.save();
      canvas.translate(ctr.dx, ctr.dy);
      canvas.rotate(angle + i * 0.7);
      for (var b = 0; b < 3; b++) {
        _blade
          ..reset()
          ..moveTo(0, 0)
          ..quadraticBezierTo(rad * 0.9, -rad * 0.5, rad, 0)
          ..quadraticBezierTo(rad * 0.5, rad * 0.25, 0, 0);
        canvas.drawPath(_blade, p.fill(color.withValues(alpha: 0.75)));
        canvas.rotate(2 * math.pi / 3);
      }
      canvas.restore();
      canvas.drawCircle(ctr, 1.6 * s, p.fill(p.c.rigPanelBg));
    }
  }

  static void _temp(Canvas canvas, Rect r, RigFrame f, RigPaint p) {
    final s = p.s;
    final hot = f.throttled;
    final c = hot ? p.c.danger : p.c.temp;
    p.panel(canvas, r, c);
    p.label(
      canvas,
      f.coolingBoost ? 'BOOST' : f.coolingLabel,
      Offset(r.left + 6 * s, r.top + 5 * s),
      c,
      maxWidth: r.width - 12 * s,
    );
    p.text(canvas, '${f.temp.round()}°', Offset(r.left + 6 * s, r.top + 18 * s), p.style(16, hot ? c : p.c.text));
    p.text(
      canvas,
      '${f.tempLimit.round()}°',
      Offset(r.right - 6 * s, r.top + 22 * s),
      p.style(9.5, p.c.danger),
      align: 1,
    );

    // Bar with limit marker: scale up to limit + 20%.
    final maxT = f.tempLimit * 1.2;
    final bar = Rect.fromLTWH(r.left + 6 * s, r.bottom - 14 * s, r.width - 12 * s, 4 * s);
    p.bar(canvas, bar, (f.temp / maxT).clamp(0.0, 1.0), c);
    final mx = bar.left + bar.width * (f.tempLimit / maxT);
    canvas.drawLine(Offset(mx, bar.top - 3 * s), Offset(mx, bar.bottom + 3 * s), p.stroke(p.c.danger, 1.5));
    if (hot) p.label(canvas, 'THROTTLE', Offset(r.center.dx, r.bottom - 8 * s), p.c.danger, size: 6.5, align: 0.5);
  }
}
