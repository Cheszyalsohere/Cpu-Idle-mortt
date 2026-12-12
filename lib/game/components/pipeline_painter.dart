import 'dart:math' as math;
import 'dart:ui';

import '../../core/economy/format.dart';
import '../layout.dart';
import '../rig_frame.dart';
import 'rig_paint.dart';

/// Center bottom: TOKENIZER bar, queue zone (legend, DITOLAK, funnel, status), USERS bar.
abstract final class PipelinePainter {
  static final _shine = Paint();

  static void paint(Canvas canvas, RigLayout l, RigFrame f, RigPaint p, double shownQueue, double t) {
    _tokenizer(canvas, l.tokenizer, f, p, t);
    _queue(canvas, l.queueZone, f, p, shownQueue, t);
    _users(canvas, l.users, f, p, t);
  }

  static void _tokenizer(Canvas canvas, Rect r, RigFrame f, RigPaint p, double t) {
    final s = p.s;
    final c = p.c.token;
    p.panel(canvas, r, c, radius: 6, tint: 0.1);
    // A highlight sweeps across while requests are being split into tokens.
    if (f.servedTok > 0) {
      final k = (t / 1.8) % 1.0;
      final x = r.left - 30 * s + (r.width + 60 * s) * k;
      _shine.shader = Gradient.linear(
        Offset(x - 30 * s, 0),
        Offset(x + 30 * s, 0),
        [c.withValues(alpha: 0), c.withValues(alpha: p.c.isDark ? 0.22 : 0.16), c.withValues(alpha: 0)],
        const [0, 0.5, 1],
      );
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(r.deflate(1.5 * s), Radius.circular(5 * s)));
      canvas.drawRect(r, _shine);
      canvas.restore();
    }
    p.label(canvas, 'TOKENIZER', Offset(r.left + 7 * s, r.center.dy - 5 * s), c);
    p.text(
      canvas,
      '1 req → ${f.tokPerReq} tok',
      Offset(r.right - 7 * s, r.center.dy),
      p.style(9.5, p.c.text),
      align: 1,
      vAlign: 0.5,
    );
  }

  static void _queue(Canvas canvas, Rect r, RigFrame f, RigPaint p, double shownQueue, double t) {
    final s = p.s;
    final green = p.c.moneyLine;

    // Legend (top-left) and DITOLAK (top-right).
    final ly = r.top + 2 * s;
    canvas.drawCircle(Offset(r.left + 4 * s, ly + 5 * s), 3 * s, p.fill(p.c.request));
    p.label(canvas, '50 req', Offset(r.left + 10 * s, ly), p.c.textMuted, size: 7.5);
    canvas.drawCircle(Offset(r.left + 4 * s, ly + 16 * s), 3 * s, p.fill(p.c.token));
    p.label(canvas, '100 tok', Offset(r.left + 10 * s, ly + 11 * s), p.c.textMuted, size: 7.5);

    final rejecting = f.rejected > 0.005;
    p.label(canvas, 'DITOLAK', Offset(r.right, ly), rejecting ? p.c.danger : p.c.textMuted, size: 7.5, align: 1);
    p.text(
      canvas,
      '${Fmt.compact(f.rejected)}/s',
      Offset(r.right, ly + 10 * s),
      p.style(10, rejecting ? p.c.danger : p.c.textMuted),
      align: 1,
    );

    // Queue rack: a server-rack style cabinet with one drive bay per slot (up to 10;
    // with more slots each bay stands for several). Bays light up from the bottom as
    // requests wait; each bay has a status LED on the left.
    final fw = math.min(r.width * 0.40, 84 * s);
    final top = r.top + 4 * s;
    final bottom = r.bottom - 2 * s;
    final cx = r.center.dx;
    final rack = Rect.fromLTRB(cx - fw / 2, top, cx + fw / 2, bottom);
    p.panel(canvas, rack, green, radius: 6, tint: 0.05);
    // Side rails with screw dots.
    final railW = 5 * s;
    for (final x in [rack.left + 3 * s, rack.right - 3 * s - railW]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x, rack.top + 6 * s, x + railW, rack.bottom - 5 * s),
          Radius.circular(1.5 * s),
        ),
        p.fill(green.withValues(alpha: 0.12)),
      );
      for (var y = rack.top + 10 * s; y < rack.bottom - 8 * s; y += 9 * s) {
        canvas.drawCircle(Offset(x + railW / 2, y), 0.9 * s, p.fill(green.withValues(alpha: 0.5)));
      }
    }

    final frac = f.queueCap <= 0 ? 0.0 : (shownQueue / f.queueCap).clamp(0.0, 1.0);
    final rows = math.min(10, math.max(1, f.queueCap));
    final bayL = rack.left + 3 * s + railW + 3 * s;
    final bayR = rack.right - 3 * s - railW - 3 * s;
    final innerTop = rack.top + 6 * s;
    final innerBottom = rack.bottom - 5 * s;
    final rowGap = 2 * s;
    final rowH = (innerBottom - innerTop - (rows - 1) * rowGap) / rows;
    final filled = frac * rows;
    final full = frac >= 0.999;
    for (var k = 0; k < rows; k++) {
      final yb = innerBottom - k * (rowH + rowGap);
      final bay = Rect.fromLTRB(bayL, yb - rowH, bayR, yb);
      final rr = RRect.fromRectAndRadius(bay, Radius.circular(math.min(2 * s, rowH / 3)));
      final amount = (filled - k).clamp(0.0, 1.0);
      final ledR = math.min(1.6 * s, rowH * 0.3);
      final led = Offset(bay.left + 4 * s, bay.center.dy);
      if (amount <= 0) {
        canvas.drawRRect(rr, p.fill(p.c.rigPanelBg));
        canvas.drawRRect(rr, p.stroke(p.c.rigBorder, 1));
        canvas.drawCircle(led, ledR, p.fill(p.c.rigBorder));
        continue;
      }
      final isTop = filled - k < 1;
      final glow = isTop ? 0.75 + 0.25 * math.sin(t * 5) : 1.0;
      canvas.drawRRect(rr, p.fill(p.c.request.withValues(alpha: (0.22 + 0.45 * amount) * glow)));
      canvas.drawRRect(rr, p.stroke(p.c.request.withValues(alpha: 0.9), 1));
      // Activity stripe and LED (red when the queue is full).
      canvas.drawLine(
        Offset(bay.left + 8 * s, bay.center.dy),
        Offset(bay.right - 3 * s, bay.center.dy),
        p.stroke(p.c.usersLight.withValues(alpha: 0.35 * amount), math.min(1.2, rowH / (3 * s))),
      );
      canvas.drawCircle(led, ledR, p.fill(full ? p.c.danger : p.c.money));
    }

    // Status text left of the funnel bottom, rate right.
    final empty = f.queueFill < 0.5;
    final sx = cx - fw / 2 - 4 * s;
    p.text(
      canvas,
      '${f.queueFill.round()} / ${f.queueCap}',
      Offset(sx, bottom - 22 * s),
      p.style(10, p.c.text),
      align: 1,
    );
    p.label(
      canvas,
      full ? 'PENUH' : (empty ? 'KOSONG' : 'ANTRE'),
      Offset(sx, bottom - 10 * s),
      full ? p.c.danger : green,
      size: 7.5,
      align: 1,
    );
    final ex = cx + fw / 2 + 4 * s;
    p.text(canvas, '+${Fmt.compact(f.admitted)}/s', Offset(ex, bottom - 22 * s), p.style(10, p.c.request));
    p.label(
      canvas,
      'next ${f.queueDrainSeconds.toStringAsFixed(1)}s',
      Offset(ex, bottom - 10 * s),
      p.c.textMuted,
      size: 7.5,
    );
  }

  /// Bottom row: users (devices) on the left, the UPLINK gate in the middle where
  /// requests enter the rig, demand on the right.
  static void _users(Canvas canvas, Rect r, RigFrame f, RigPaint p, double t) {
    final s = p.s;
    final c = p.c.users;
    p.panel(canvas, r, c, radius: 6, tint: 0.12);

    // --- gate (centered, where the request particles go up) ---
    final gw = 76 * s;
    final gate = Rect.fromLTRB(r.center.dx - gw / 2, r.top + 3 * s, r.center.dx + gw / 2, r.bottom - 3 * s);
    final load = f.uplinkCap <= 0 ? 0.0 : (f.admitted / f.uplinkCap).clamp(0.0, 1.0);
    final blocking = f.demand > f.uplinkCap + 0.01;
    final gc = blocking ? p.c.danger : p.c.cyan;
    final pillarW = 7 * s;
    final beamH = 11 * s;
    final opening = Rect.fromLTRB(gate.left + pillarW, gate.top + beamH, gate.right - pillarW, gate.bottom);

    // Opening: dark with vertical bars and a scan line rising as requests pass.
    canvas.drawRect(opening, p.fill(Color.alphaBlend(gc.withValues(alpha: 0.08), p.c.rigPanelBg)));
    for (var k = 1; k < 6; k++) {
      final x = opening.left + opening.width * k / 6;
      canvas.drawLine(Offset(x, opening.top), Offset(x, opening.bottom), p.stroke(gc.withValues(alpha: 0.28), 1));
    }
    if (f.admitted > 0) {
      final y = opening.bottom - opening.height * ((t / 0.9) % 1.0);
      canvas.drawLine(Offset(opening.left, y), Offset(opening.right, y), p.stroke(gc.withValues(alpha: 0.7), 1.4));
    }

    // Pillars.
    for (final x in [gate.left, gate.right - pillarW]) {
      final pr = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, gate.top + 3 * s, pillarW, gate.height - 3 * s),
        Radius.circular(2 * s),
      );
      canvas.drawRRect(pr, p.fill(Color.alphaBlend(gc.withValues(alpha: 0.25), p.c.rigPanelBg)));
      canvas.drawRRect(pr, p.stroke(gc, 1.2));
    }

    // Beam with a strip of load LEDs and the UPLINK label.
    final beam = RRect.fromRectAndRadius(
      Rect.fromLTWH(gate.left - 2 * s, gate.top, gw + 4 * s, beamH),
      Radius.circular(3 * s),
    );
    canvas.drawRRect(beam, p.fill(Color.alphaBlend(gc.withValues(alpha: 0.18), p.c.rigPanelBg)));
    canvas.drawRRect(beam, p.stroke(gc, 1.4));
    p.label(canvas, 'UPLINK', Offset(gate.left + 3 * s, gate.top + 2 * s), gc, size: 6.5);
    const leds = 5;
    final lit = (load * leds).ceil();
    for (var k = 0; k < leds; k++) {
      final o = Offset(gate.right - 6 * s - k * 5 * s, gate.top + beamH / 2);
      final on = leds - 1 - k < lit;
      final blink = on && blocking ? 0.55 + 0.45 * (0.5 + 0.5 * math.sin(t * 8)) : 1.0;
      canvas.drawCircle(o, 1.6 * s, p.fill(on ? gc.withValues(alpha: blink) : p.c.rigBorder));
    }
    // Capacity under the beam, inside the opening.
    p.text(
      canvas,
      '${Fmt.compact(f.uplinkCap)}/s',
      Offset(opening.center.dx, opening.bottom - 2 * s),
      p.style(8.5, p.c.text),
      align: 0.5,
      vAlign: 1,
    );

    // --- users (left): label + devices that pulse ---
    final pulse = 0.65 + 0.35 * (0.5 + 0.5 * math.sin(t * 2 * math.pi / 1.4));
    p.label(canvas, 'USERS', Offset(r.left + 7 * s, r.top + 4 * s), p.c.usersLight);
    final y = r.bottom - 11 * s;
    var x = r.left + 7 * s;
    final ic = p.stroke(p.c.usersLight.withValues(alpha: pulse), 1.3);
    final screen = p.fill(p.c.usersLight.withValues(alpha: 0.18 * pulse));
    void phone() {
      final pr = RRect.fromRectAndRadius(Rect.fromLTWH(x, y - 6 * s, 7 * s, 12 * s), Radius.circular(1.5 * s));
      canvas
        ..drawRRect(pr, screen)
        ..drawRRect(pr, ic);
      x += 11 * s;
    }

    phone();
    final lap = Rect.fromLTWH(x, y - 5 * s, 13 * s, 8 * s);
    canvas
      ..drawRect(lap, screen)
      ..drawRect(lap, ic)
      ..drawLine(Offset(x - 2 * s, y + 5 * s), Offset(x + 15 * s, y + 5 * s), ic);
    x += 19 * s;
    phone();

    // --- demand (right) ---
    p.text(canvas, Fmt.compact(f.demand), Offset(r.right - 7 * s, r.top + 4 * s), p.style(11, p.c.text), align: 1);
    p.label(canvas, 'req/s', Offset(r.right - 7 * s, r.bottom - 13 * s), p.c.textMuted, align: 1);
  }
}
