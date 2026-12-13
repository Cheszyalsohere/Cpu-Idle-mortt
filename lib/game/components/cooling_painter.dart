import 'dart:math' as math;
import 'dart:ui';

import '../../core/balance.dart';
import '../layout.dart';
import '../rig_frame.dart';
import 'rig_paint.dart';

/// Right column: HEAT OUT, radiator stripes, 2×4 fan grid, cooling label + temperature.
abstract final class CoolingPainter {
  static final _blade = Path();

  static final _flow = Paint();

  static void paint(Canvas canvas, RigLayout l, RigFrame f, RigPaint p, double fanAngle, double t) {
    _radiator(canvas, l, f, p, t);
    if (f.hall != null) {
      _chiller(canvas, l.fans, f.hall!, p, fanAngle, t);
    } else {
      _fans(canvas, l.fans, f, p, fanAngle);
    }
    _temp(canvas, l.temp, f, p);
  }

  static void _radiator(Canvas canvas, RigLayout l, RigFrame f, RigPaint p, double t) {
    final s = p.s;
    final c = p.c.heat;
    p.label(canvas, 'HEAT OUT', Offset(l.heatLabel.center.dx, l.heatLabel.top), c, align: 0.5);
    final r = l.radiator;
    p.panel(canvas, r, c);
    final heat = ((f.temp - Balance.tempBase) / (f.tempLimit - Balance.tempBase)).clamp(0.15, 1.0);
    final inner = r.deflate(5 * s);

    // Coolant pipes on both sides.
    final pipe = p.stroke(c.withValues(alpha: 0.55), 2.2);
    canvas
      ..drawLine(Offset(inner.left + 1 * s, inner.top), Offset(inner.left + 1 * s, inner.bottom), pipe)
      ..drawLine(Offset(inner.right - 1 * s, inner.top), Offset(inner.right - 1 * s, inner.bottom), pipe);

    // Fins: thin rounded bars between the pipes, hotter (brighter) toward the bottom.
    final fins = math.max(4, (inner.height / (6 * s)).floor());
    final step = inner.height / fins;
    final fx0 = inner.left + 4 * s;
    final fx1 = inner.right - 4 * s;
    for (var i = 0; i < fins; i++) {
      final y = inner.top + (i + 0.5) * step;
      final warm = 0.25 + 0.6 * heat * (0.4 + 0.6 * i / fins);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(fx0, y - 1 * s, fx1, y + 1 * s), Radius.circular(1 * s)),
        p.fill(c.withValues(alpha: warm)),
      );
    }

    // Heat flow: a bright band rising through the fins, faster when hot.
    final period = 2.6 - 1.6 * heat;
    final k = (t / period) % 1.0;
    final by = inner.bottom - inner.height * k;
    final band = 22 * s;
    _flow.shader = Gradient.linear(Offset(0, by - band), Offset(0, by + band), [
      c.withValues(alpha: 0),
      c.withValues(alpha: 0.45 * heat),
      c.withValues(alpha: 0),
    ], const [0, 0.5, 1]);
    canvas.drawRect(Rect.fromLTRB(fx0, math.max(inner.top, by - band), fx1, math.min(inner.bottom, by + band)), _flow);
  }

  /// Data Hall chiller: a cabinet with a coil and one big fan; outside air at the bottom.
  static void _chiller(Canvas canvas, Rect r, HallFrame h, RigPaint p, double angle, double t) {
    final s = p.s;
    final c = p.c.temp;
    p.panel(canvas, r, c);
    // Coil zig-zag across the top half.
    final coil = Rect.fromLTRB(r.left + 6 * s, r.top + 6 * s, r.right - 6 * s, r.center.dy - 6 * s);
    final path = Path()..moveTo(coil.left, coil.top);
    const n = 6;
    for (var i = 1; i <= n; i++) {
      path.lineTo(i.isOdd ? coil.right : coil.left, coil.top + coil.height * i / n);
    }
    canvas.drawPath(path, p.stroke(c.withValues(alpha: 0.75), 1.4));
    // Big fan in the lower half.
    final ctr = Offset(r.center.dx, r.center.dy + r.height * 0.14);
    final rad = math.min(r.width * 0.38, r.height * 0.2);
    canvas.drawCircle(ctr, rad, p.stroke(c, 1.2));
    canvas.save();
    canvas.translate(ctr.dx, ctr.dy);
    canvas.rotate(angle);
    for (var b = 0; b < 4; b++) {
      _blade
        ..reset()
        ..moveTo(0, 0)
        ..quadraticBezierTo(rad * 0.5, -rad * 0.5, rad * 0.9, -rad * 0.1)
        ..quadraticBezierTo(rad * 0.55, rad * 0.1, 0, 0);
      canvas.drawPath(_blade, p.fill(c.withValues(alpha: 0.75)));
      canvas.rotate(math.pi / 2);
    }
    canvas.restore();
    canvas.drawCircle(ctr, rad * 0.2, p.fill(p.c.rigPanelBg));
    // Outside air temperature.
    final hot = h.outsideTemp > 30;
    p.label(canvas, 'LUAR ${h.outsideTemp.round()}°', Offset(r.center.dx, r.bottom - 10 * s),
        hot ? p.c.clock : p.c.textMuted, size: 6.5, align: 0.5);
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
      final ctr = rect.center;
      final rad = cell * 0.44;
      if (!on) {
        // Empty fan bay: faint dashed ring.
        p.dashedRRect(
          canvas,
          RRect.fromRectAndRadius(Rect.fromCircle(center: ctr, radius: rad), Radius.circular(rad)),
          p.c.rigBorder,
        );
        continue;
      }
      final color = p.c.temp;
      // Housing: square frame with screw dots and a ring.
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(3 * s)),
          p.fill(Color.alphaBlend(color.withValues(alpha: 0.06), p.c.rigPanelBg)));
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(3 * s)), p.stroke(color.withValues(alpha: 0.5), 1));
      canvas.drawCircle(ctr, rad, p.stroke(color, 1.1));
      for (final d in [rect.topLeft, rect.topRight, rect.bottomLeft, rect.bottomRight]) {
        canvas.drawCircle(Offset.lerp(d, ctr, 0.14)!, 0.9 * s, p.fill(color.withValues(alpha: 0.6)));
      }
      // 5 curved blades with a faint motion-blur ghost.
      final bladeR = rad * 0.86;
      canvas.save();
      canvas.translate(ctr.dx, ctr.dy);
      for (final (offset, alpha) in [(-0.35, 0.22), (0.0, 0.8)]) {
        canvas.save();
        canvas.rotate(angle + i * 0.7 + offset);
        for (var b = 0; b < 5; b++) {
          _blade
            ..reset()
            ..moveTo(0, 0)
            ..quadraticBezierTo(bladeR * 0.55, -bladeR * 0.55, bladeR, -bladeR * 0.12)
            ..quadraticBezierTo(bladeR * 0.6, bladeR * 0.1, 0, 0);
          canvas.drawPath(_blade, p.fill(color.withValues(alpha: alpha)));
          canvas.rotate(2 * math.pi / 5);
        }
        canvas.restore();
      }
      canvas.restore();
      canvas.drawCircle(ctr, rad * 0.22, p.fill(p.c.rigPanelBg));
      canvas.drawCircle(ctr, rad * 0.22, p.stroke(color, 1));
    }
  }

  static void _temp(Canvas canvas, Rect r, RigFrame f, RigPaint p) {
    final s = p.s;
    final hot = f.throttled;
    final c = hot ? p.c.danger : p.c.temp;
    p.panel(canvas, r, c);
    p.label(
      canvas,
      f.coolingBoost ? 'BOOST' : (f.hall != null ? 'CHILLER' : f.coolingLabel),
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
