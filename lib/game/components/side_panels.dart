import 'dart:math' as math;
import 'dart:ui';

import '../../core/economy/format.dart';
import '../layout.dart';
import '../rig_frame.dart';
import 'rig_paint.dart';

/// Left column: CLOCK (sine wave), HBM (memory stack), PSU (8 slots + load bar).
abstract final class SidePanels {
  static final _wave = Path();
  static final _bolt = Path();
  static final _waveGlow = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

  static void paint(Canvas canvas, RigLayout l, RigFrame f, RigPaint p, double t) {
    _clock(canvas, l.clock, f, p, t);
    _hbm(canvas, l.hbm, f, p, t);
    _psu(canvas, l.psu, f, p, t);
  }

  static void _clock(Canvas canvas, Rect r, RigFrame f, RigPaint p, double t) {
    final c = p.c.clock;
    final s = p.s;
    p.panel(canvas, r, c);
    p.label(canvas, 'CLOCK', r.topLeft + Offset(6 * s, 5 * s), c);

    // Wave: frequency follows GHz, scrolls with time.
    final wave = Rect.fromLTRB(r.left + 6 * s, r.top + 22 * s, r.right - 6 * s, r.bottom - 32 * s);
    if (wave.height > 6 * s) {
      // Oscilloscope grid.
      final grid = p.stroke(c.withValues(alpha: 0.12), 0.7);
      for (var i = 1; i < 4; i++) {
        final x = wave.left + wave.width * i / 4;
        canvas.drawLine(Offset(x, wave.top), Offset(x, wave.bottom), grid);
      }
      canvas.drawLine(Offset(wave.left, wave.center.dy), Offset(wave.right, wave.center.dy), grid);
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
      if (p.c.isDark) {
        _waveGlow
          ..color = c.withValues(alpha: 0.55)
          ..strokeWidth = 3.5 * s;
        canvas.drawPath(_wave, _waveGlow);
      }
      canvas.drawPath(_wave, p.stroke(c, 1.6));
    }
    p.label(canvas, '${f.unitPrefix}${f.selected + 1}', Offset(r.left + 6 * s, r.bottom - 30 * s), p.c.textMuted);
    p.text(canvas, f.clockGHz.toStringAsFixed(2), Offset(r.left + 6 * s, r.bottom - 21 * s), p.style(13, p.c.text));
    p.label(canvas, 'GHz', Offset(r.right - 6 * s, r.bottom - 17 * s), p.c.textMuted, align: 1);
  }

  static void _hbm(Canvas canvas, Rect r, RigFrame f, RigPaint p, double t) {
    final c = p.c.hbm;
    final s = p.s;
    p.panel(canvas, r, c);
    final vram = f.vramPool != null;
    p.label(canvas, vram ? 'VRAM' : 'HBM', r.topLeft + Offset(6 * s, 5 * s), c);

    // Memory stack: 4 dies seen from slightly above (top face + front face), with a
    // data pulse running down through the layers.
    final stack = Rect.fromLTRB(r.left + 9 * s, r.top + 22 * s, r.right - 9 * s, r.bottom - 32 * s);
    if (stack.height > 8 * s) {
      const layers = 4;
      final lh = stack.height / layers;
      final depth = math.min(5 * s, lh * 0.35);
      final pulse = (t / 1.2) % 1.0;
      for (var i = layers - 1; i >= 0; i--) {
        final front = Rect.fromLTWH(stack.left, stack.top + i * lh + depth, stack.width - depth, lh - depth - 1.5 * s);
        final topFace = Path()
          ..moveTo(front.left, front.top)
          ..lineTo(front.left + depth, front.top - depth)
          ..lineTo(front.right + depth, front.top - depth)
          ..lineTo(front.right, front.top)
          ..close();
        final lit = (1 - ((pulse * layers - i).abs()).clamp(0.0, 1.0)) * (f.hbmTok > 0 ? 1 : 0);
        canvas.drawPath(topFace, p.fill(c.withValues(alpha: 0.35 + 0.35 * lit)));
        canvas.drawRRect(
          RRect.fromRectAndRadius(front, Radius.circular(1.5 * s)),
          p.fill(c.withValues(alpha: 0.16 + 0.1 * i + 0.3 * lit)),
        );
        canvas.drawRRect(RRect.fromRectAndRadius(front, Radius.circular(1.5 * s)), p.stroke(c, 1));
        // Through-silicon vias.
        for (var v = 1; v < 4; v++) {
          final x = front.left + front.width * v / 4;
          canvas.drawLine(Offset(x, front.top + 2 * s), Offset(x, front.bottom - 2 * s),
              p.stroke(c.withValues(alpha: 0.35 + 0.4 * lit), 0.8));
        }
      }
    }
    if (vram) {
      // One pool bar split by GPU share; the selected GPU's slice is brighter.
      final bar = Rect.fromLTWH(r.left + 6 * s, r.bottom - 38 * s, r.width - 12 * s, 4 * s);
      var x = bar.left;
      final shares = f.vramShares;
      for (var k = 0; k < shares.length; k++) {
        final w = bar.width * shares[k];
        canvas.drawRect(Rect.fromLTWH(x, bar.top, math.max(0, w - 1 * s), bar.height),
            p.fill(c.withValues(alpha: k == f.selected ? 1 : 0.35)));
        x += w;
      }
    }
    p.label(canvas, vram ? 'POOL' : '${f.unitPrefix}${f.selected + 1}', Offset(r.left + 6 * s, r.bottom - 30 * s),
        p.c.textMuted);
    p.text(canvas, Fmt.compact(vram ? f.vramPool! : f.hbmTok), Offset(r.left + 6 * s, r.bottom - 21 * s),
        p.style(13, p.c.text));
    p.label(canvas, 'tok/s', Offset(r.right - 6 * s, r.bottom - 17 * s), p.c.textMuted, align: 1);
  }

  /// Data Hall power sources stacked top → bottom: SOLAR (sun or moon), BATTERY (fill), GRID.
  static void _hallSources(Canvas canvas, Rect r, HallFrame h, RigPaint p, double t) {
    final s = p.s;
    final rowH = r.height / 3;
    final sun = p.c.psuBright, bat = p.c.money, grid = p.c.cyan;
    // SOLAR
    final r0 = Rect.fromLTWH(r.left, r.top, r.width, rowH - 2 * s);
    final ic = Offset(r0.left + 7 * s, r0.top + 8 * s);
    if (h.day) {
      final glow = 0.6 + 0.4 * math.sin(t * 2);
      canvas.drawCircle(ic, 4 * s, p.fill(sun.withValues(alpha: glow)));
      for (var k = 0; k < 8; k++) {
        final a = k * math.pi / 4 + t * 0.4;
        canvas.drawLine(ic + Offset(math.cos(a), math.sin(a)) * 5.5 * s, ic + Offset(math.cos(a), math.sin(a)) * 7.5 * s,
            p.stroke(sun, 1));
      }
    } else {
      canvas.drawCircle(ic, 4.5 * s, p.fill(p.c.textMuted));
      canvas.drawCircle(ic + Offset(2.2 * s, -1.6 * s), 4 * s, p.fill(p.c.rigPanelBg));
    }
    p.label(canvas, 'SOLAR', Offset(r0.left + 17 * s, r0.top + 2 * s), h.day ? sun : p.c.textMuted, size: 6.5);
    p.text(canvas, Fmt.watts(h.solarW), Offset(r0.left + 17 * s, r0.top + 10 * s), p.style(8.5, p.c.text));
    // BATTERY
    final r1 = Rect.fromLTWH(r.left, r.top + rowH, r.width, rowH - 2 * s);
    p.label(canvas, h.charging ? 'BATTERY +' : 'BATTERY', Offset(r1.left + 2 * s, r1.top + 2 * s), bat, size: 6.5);
    final cell = Rect.fromLTWH(r1.left + 2 * s, r1.top + 11 * s, r1.width - 8 * s, math.max(6 * s, r1.height - 14 * s));
    final rr = RRect.fromRectAndRadius(cell, Radius.circular(2 * s));
    canvas.drawRRect(rr, p.stroke(bat.withValues(alpha: 0.7), 1));
    canvas.drawRect(Rect.fromLTWH(cell.right, cell.center.dy - 2 * s, 2.5 * s, 4 * s), p.fill(bat.withValues(alpha: 0.7)));
    final fill = Rect.fromLTWH(cell.left + 1.5 * s, cell.top + 1.5 * s, (cell.width - 3 * s) * h.batteryFrac, cell.height - 3 * s);
    canvas.drawRRect(RRect.fromRectAndRadius(fill, Radius.circular(1.5 * s)),
        p.fill(bat.withValues(alpha: h.charging ? 0.55 + 0.3 * math.sin(t * 3) : 0.7)));
    // GRID
    final r2 = Rect.fromLTWH(r.left, r.top + 2 * rowH, r.width, rowH - 2 * s);
    final pole = Offset(r2.left + 7 * s, r2.top + 3 * s);
    canvas.drawLine(pole, pole + Offset(0, 11 * s), p.stroke(grid, 1.2));
    canvas.drawLine(pole + Offset(-4 * s, 3 * s), pole + Offset(4 * s, 3 * s), p.stroke(grid, 1.2));
    canvas.drawLine(pole + Offset(-3 * s, 6 * s), pole + Offset(3 * s, 6 * s), p.stroke(grid, 1.2));
    p.label(canvas, 'GRID', Offset(r2.left + 17 * s, r2.top + 2 * s), grid, size: 6.5);
    p.text(canvas, Fmt.watts(h.gridW), Offset(r2.left + 17 * s, r2.top + 10 * s), p.style(8.5, p.c.text));
  }

  static void _psu(Canvas canvas, Rect r, RigFrame f, RigPaint p, double t) {
    final over = f.watts > f.psuCap;
    final c = over ? p.c.danger : p.c.psu;
    final s = p.s;
    p.panel(canvas, r, c);
    p.label(canvas, f.hall != null ? 'POWER' : 'PSU', r.topLeft + Offset(6 * s, 5 * s), over ? c : p.c.psuBright);
    // Lightning bolt next to the label.
    final b = Offset(r.right - 13 * s, r.top + 5 * s);
    _bolt
      ..reset()
      ..moveTo(b.dx + 5 * s, b.dy)
      ..lineTo(b.dx + 1 * s, b.dy + 6 * s)
      ..lineTo(b.dx + 4 * s, b.dy + 6 * s)
      ..lineTo(b.dx + 2 * s, b.dy + 11 * s)
      ..lineTo(b.dx + 7.5 * s, b.dy + 4.5 * s)
      ..lineTo(b.dx + 4.5 * s, b.dy + 4.5 * s)
      ..close();
    canvas.drawPath(_bolt, p.fill(over ? c : p.c.psuBright));

    // 8 power slots (2×4), lit by load. Data Hall: SOLAR / BATTERY / GRID rows instead.
    final grid = Rect.fromLTRB(r.left + 8 * s, r.top + 22 * s, r.right - 8 * s, r.bottom - 46 * s);
    final hall = f.hall;
    if (hall != null) {
      _hallSources(canvas, Rect.fromLTRB(r.left + 5 * s, r.top + 20 * s, r.right - 5 * s, r.bottom - 46 * s), hall, p, t);
    } else if (grid.height > 10 * s) {
      final lit = (f.psuLoad * 8).ceil().clamp(0, 8);
      final cw = (grid.width - 4 * s) / 2;
      final ch = math.min((grid.height - 9 * s) / 4, cw * 0.7);
      for (var i = 0; i < 8; i++) {
        final col = i % 2;
        final row = 3 - i ~/ 2;
        final cell = Rect.fromLTWH(grid.left + col * (cw + 4 * s), grid.top + row * (ch + 3 * s), cw, ch);
        final rr = RRect.fromRectAndRadius(cell, Radius.circular(2 * s));
        if (i < lit) {
          // Charge wave runs bottom → top through the lit cells.
          final w = 0.5 + 0.5 * math.sin((t * 1.6 - (i ~/ 2) * 0.22) * 2 * math.pi);
          canvas.drawRRect(rr, p.fill(p.c.psuBright.withValues(alpha: 0.5 + 0.4 * w)));
          canvas.drawRRect(rr, p.stroke(p.c.psuBright, 1));
        } else {
          p.dashedRRect(canvas, rr, p.c.rigBorder);
        }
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
