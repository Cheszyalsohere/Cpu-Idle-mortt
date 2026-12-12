import 'dart:ui';

import '../layout.dart';
import 'rig_paint.dart';

/// Static circuit-board background: a faint dot grid plus copper-like traces with vias
/// that join the side panels, the cluster area, the tokenizer and the radiator. Recorded
/// once per layout/theme into a [Picture].
abstract final class BoardPainter {
  static Picture record(RigLayout l, RigPaint p) {
    final rec = PictureRecorder();
    final canvas = Canvas(rec);
    _paint(canvas, l, p);
    return rec.endRecording();
  }

  static void _paint(Canvas canvas, RigLayout l, RigPaint p) {
    final s = p.s;
    final c = p.c;
    final size = l.size;

    // Dot grid.
    final dot = Paint()..color = c.rigBorder.withValues(alpha: c.isDark ? 0.55 : 0.7);
    final step = 9 * s;
    for (var y = step / 2; y < size.height; y += step) {
      for (var x = step / 2; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 0.6 * s, dot);
      }
    }

    final trace = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final via = Paint();

    void run(List<Offset> pts, Color color) {
      trace.color = color.withValues(alpha: c.isDark ? 0.35 : 0.45);
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final q in pts.skip(1)) {
        path.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(path, trace);
      via.color = color.withValues(alpha: c.isDark ? 0.7 : 0.8);
      for (final q in [pts.first, pts.last]) {
        canvas.drawCircle(q, 1.9 * s, via);
        canvas.drawCircle(q, 0.8 * s, Paint()..color = c.rigPanelBg);
      }
    }

    final cl = l.clusters;
    final gapL = (l.clock.right + cl.left) / 2;

    // Side panels → cluster area: two parallel traces each.
    for (final (r, color) in [(l.clock, c.clock), (l.hbm, c.hbm), (l.psu, c.psu)]) {
      for (final dy in [-6.0, 6.0]) {
        final y = (r.center.dy + dy * s).clamp(cl.top + 8 * s, cl.bottom - 8 * s);
        run([Offset(r.right, r.center.dy + dy * s), Offset(gapL, r.center.dy + dy * s), Offset(gapL, y),
          Offset(cl.left + 1 * s, y)], color);
      }
    }

    // Cluster area → radiator (heat).
    final gapR = (cl.right + l.radiator.left) / 2;
    for (final f in [0.3, 0.55, 0.8]) {
      final y = cl.top + cl.height * f;
      final ry = l.radiator.top + l.radiator.height * f;
      run([Offset(cl.right, y), Offset(gapR, y), Offset(gapR, ry), Offset(l.radiator.left, ry)], c.heat);
    }

    // Tokenizer ↔ buffers and users ↔ queue: short vertical bus.
    final tk = l.tokenizer;
    for (final fx in [0.15, 0.85]) {
      final x = tk.left + tk.width * fx;
      run([Offset(x, tk.top), Offset(x, l.buffers.top + 2 * s)], c.token);
      run([Offset(x, l.users.top), Offset(x, l.queueZone.top + 18 * s)], c.request);
    }
  }
}
