import 'dart:math' as math;
import 'dart:ui';

import '../../core/economy/format.dart';
import '../layout.dart';
import '../rig_frame.dart';
import 'rig_paint.dart';

/// Center top: cluster labels, cluster columns with 2×8 core cells, locked socket, buffers.
abstract final class ClusterPainter {
  static const cols = 2;
  static const bufferCells = 6;

  static void paint(Canvas canvas, RigLayout l, RigFrame f, RigPaint p, double t) {
    final n = f.clusters.length;
    if (f.switchTok != null) _switch(canvas, l.switchBar, f, p, t);

    // Labels "C1 16  C2 16  C3 8", with a dot only on clusters that have a problem.
    final maxTok = f.clusters.fold(0.0, (a, cl) => math.max(a, cl.tok));
    for (var i = 0; i < n; i++) {
      final slot = l.clusterSlot(i, n);
      final prob = _problem(f, f.clusters[i], maxTok, p);
      final label = '${f.unitPrefix}${i + 1} ${f.clusters[i].cores}';
      p.text(
        canvas,
        label,
        Offset(slot.center.dx - (prob == null ? 0 : 4 * p.s), l.clusterLabels.top),
        p.style(9.5, i == f.selected ? p.c.selected : p.c.textDim),
        align: 0.5,
      );
      if (prob != null) {
        final pulse = 0.6 + 0.4 * math.sin(t * 5 + i);
        final o = Offset(slot.center.dx + label.length * 2.9 * p.s, l.clusterLabels.top + 6 * p.s);
        canvas.drawCircle(o, 4.5 * p.s, p.fill(prob.withValues(alpha: 0.25 * pulse)));
        canvas.drawCircle(o, 2.6 * p.s, p.fill(prob.withValues(alpha: pulse)));
      }
    }

    for (var i = 0; i < n; i++) {
      _cluster(canvas, l.clusterSlot(i, n), f.clusters[i], i, i == f.selected, p, t, f.maxCores ~/ cols);
      if (i < f.nicLoads.length) _nic(canvas, l.clusterSlot(i, n), f.nicLoads[i], p, t, i);
      _buffer(canvas, l.bufferSlot(i, n), f, p, _problem(f, f.clusters[i], maxTok, p));
    }

    if (f.hasNpuColumn) {
      _npu(canvas, l.clusterSlot(n, n), f, p);
    } else if (f.nextClusterPrice != null) {
      final r = l.clusterSlot(n, n);
      p.panel(canvas, r, p.c.cluster, dashed: true, tint: 0.03);
      canvas.save();
      canvas.translate(r.center.dx, r.center.dy);
      canvas.rotate(-math.pi / 2);
      p.text(
        canvas,
        '${f.unitPrefix}${n + 1}  ${Fmt.money(f.nextClusterPrice!)}',
        Offset.zero,
        p.style(9, p.c.textDim),
        align: 0.5,
        vAlign: 0.5,
      );
      canvas.restore();
    }
  }

  /// Rack SWITCH: one bar across the servers, filled by cross-server traffic.
  static void _switch(Canvas canvas, Rect r, RigFrame f, RigPaint p, double t) {
    final s = p.s;
    final cap = f.switchTok!;
    final load = cap <= 0 ? 0.0 : (f.netUsed / cap).clamp(0.0, 1.0);
    final c = load >= 0.98 ? p.c.bottleneck : p.c.cyanAlt;
    p.panel(canvas, r, c, tint: 0.06);
    p.label(canvas, 'SWITCH', Offset(r.left + 5 * s, r.top + 2 * s), c, size: 7);
    final bar = Rect.fromLTRB(r.left + 42 * s, r.center.dy - 2 * s, r.right - 52 * s, r.center.dy + 2 * s);
    canvas.drawRRect(RRect.fromRectAndRadius(bar, Radius.circular(2 * s)), p.fill(c.withValues(alpha: 0.15)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(bar.left, bar.top, bar.width * load, bar.height), Radius.circular(2 * s)),
      p.fill(c),
    );
    // A packet sliding across the switch while traffic flows.
    if (f.netUsed > 0) {
      final x = bar.left + bar.width * ((t * 0.8) % 1.0);
      canvas.drawCircle(Offset(x, bar.center.dy), 2.5 * s, p.fill(p.c.text.withValues(alpha: 0.8)));
    }
    p.text(canvas, '${Fmt.compact(f.netUsed)}/${Fmt.compact(cap)}', Offset(r.right - 4 * s, r.top + 2 * s),
        p.style(7.5, p.c.textDim), align: 1);
  }

  /// NIC light on top of a server column: blinks faster with load, orange when saturated.
  static void _nic(Canvas canvas, Rect r, double load, RigPaint p, double t, int i) {
    final s = p.s;
    final on = load > 0 && math.sin((t * (2 + 10 * load) + i) * math.pi) > 0;
    final c = load >= 0.98 ? p.c.bottleneck : p.c.cyanAlt;
    final o = Offset(r.right - 5 * s, r.top + 5 * s);
    canvas.drawCircle(o, 2.2 * s, p.fill(c.withValues(alpha: on ? 1 : 0.25)));
  }

  static void _cluster(
      Canvas canvas, Rect r, ClusterFrame cl, int index, bool selected, RigPaint p, double t, int rows) {
    final s = p.s;
    final color = selected ? p.c.selected : p.c.cluster;
    p.panel(canvas, r, color, tint: selected ? 0.08 : 0.06);

    final grid = r.deflate(5 * s);
    final gridBottom = grid.bottom - 12 * s;
    final cw = (grid.width - (cols - 1) * 3 * s) / cols;
    final ch = (gridBottom - grid.top - (rows - 1) * 3 * s) / rows;
    final cell = math.min(cw, ch * 1.6);
    final x0 = grid.center.dx - (cols * cell + (cols - 1) * 3 * s) / 2;

    // Cores fill from the bottom; the slot after the last core shows "+".
    for (var k = 0; k < rows * cols; k++) {
      final row = rows - 1 - k ~/ cols;
      final col = k % cols;
      final rect = Rect.fromLTWH(x0 + col * (cell + 3 * s), grid.top + row * (ch + 3 * s), cell, ch);
      final rr = RRect.fromRectAndRadius(rect, Radius.circular(2 * s));
      if (k < cl.cores) {
        // Random-looking blink per core: opacity 1 ↔ 0.45 (light: 0.55), period 0.9–2 s.
        final period = 0.9 + ((index * 16 + k) * 0.37 % 1.1);
        final phase = (index * 7 + k * 13) * 0.61;
        final wave = 0.5 + 0.5 * math.sin((t / period + phase) * 2 * math.pi);
        final lo = p.c.isDark ? 0.45 : 0.55;
        final a = lo + (1 - lo) * wave;
        canvas.drawRRect(rr, p.fill(Color.lerp(p.c.coreFill, p.c.coreBorder, 0.25 * wave)!.withValues(alpha: a)));
        canvas.drawRRect(rr, p.stroke(p.c.coreBorder.withValues(alpha: a), 1));
        // Die highlight: small bright corner, like light on silicon.
        canvas.drawLine(rect.topLeft + Offset(2 * s, 2 * s), rect.topLeft + Offset(rect.width * 0.45, 2 * s),
            p.stroke(p.c.coreBorder.withValues(alpha: 0.5 * a), 1));
      } else if (k == cl.cores) {
        canvas.drawRRect(rr, p.stroke(p.c.coreBorder.withValues(alpha: 0.5), 1));
        final m = rect.center;
        final h = math.min(rect.width, rect.height) * 0.22;
        final pl = p.stroke(p.c.coreBorder, 1.2);
        canvas
          ..drawLine(m.translate(-h, 0), m.translate(h, 0), pl)
          ..drawLine(m.translate(0, -h), m.translate(0, h), pl);
      } else {
        // Empty core slot: dark cell with a faint border so all 16 slots read as a grid.
        canvas.drawRRect(rr, p.fill(p.c.coreFill.withValues(alpha: p.c.isDark ? 0.25 : 0.35)));
        canvas.drawRRect(rr, p.stroke(p.c.coreBorder.withValues(alpha: 0.18), 1));
      }
    }

    p.text(
      canvas,
      '${Fmt.compact(cl.tok)} tok/s',
      Offset(r.center.dx, r.bottom - 14 * s),
      p.style(8, cl.memoryBound ? p.c.hbm : p.c.textDim, weight: FontWeight.w600),
      align: 0.5,
      maxWidth: r.width - 4 * s,
    );
  }

  /// A cluster's problem colour, or null when it is fine: memory-bound (HBM colour), or
  /// buffers full and this cluster is the weak one (danger). Equal clusters all share it.
  static Color? _problem(RigFrame f, ClusterFrame cl, double maxTok, RigPaint p) {
    if (cl.memoryBound && f.bufferLoad >= 0.98) return p.c.hbm;
    if (f.buffersFull && cl.tok <= maxTok * 0.8 + 1e-9) return p.c.danger;
    if (f.buffersFull && maxTok > 0 && f.clusters.every((c) => c.tok >= maxTok * 0.8)) return p.c.danger;
    return null;
  }

  static void _buffer(Canvas canvas, Rect r, RigFrame f, RigPaint p, Color? problem) {
    final s = p.s;
    final g = 2 * s;
    final row = Rect.fromLTWH(r.left + 2 * s, r.top, r.width - 4 * s, 7 * s);
    final w = (row.width - (bufferCells - 1) * g) / bufferCells;
    for (var i = 0; i < bufferCells; i++) {
      final cell = RRect.fromRectAndRadius(
        Rect.fromLTWH(row.left + i * (w + g), row.top, w, row.height),
        Radius.circular(1.5 * s),
      );
      // Cells light only when this cluster has a problem; healthy clusters stay dark.
      canvas.drawRRect(cell, p.fill(problem ?? p.c.divider));
    }
    if (problem != null) {
      p.label(canvas, problem == p.c.hbm ? 'HBM' : 'PENUH', Offset(r.center.dx, row.bottom + 2 * s), problem,
          size: 7.5, align: 0.5);
    }
  }

  /// NPU column (6.10): dashed with its price until bought, then a busy gauge.
  static void _npu(Canvas canvas, Rect r, RigFrame f, RigPaint p) {
    final s = p.s;
    final color = p.c.bottleneck;
    final owned = f.npuLv > 0;
    p.panel(canvas, r, color, dashed: !owned, tint: owned ? 0.06 : 0.03);
    if (owned) {
      final inner = r.deflate(3 * s);
      final h = inner.height * f.npuBusy.clamp(0.0, 1.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(inner.left, inner.bottom - h, inner.right, inner.bottom),
            Radius.circular(2 * s)),
        p.fill(color.withValues(alpha: 0.28)),
      );
    }
    final text = owned
        ? 'NPU  ${(f.npuBusy * 100).round()}% BUSY'
        : 'NPU  ${f.npuPrice == null ? '' : Fmt.money(f.npuPrice!)}';
    canvas.save();
    canvas.translate(r.center.dx, r.center.dy);
    canvas.rotate(-math.pi / 2);
    p.text(canvas, text, Offset.zero, p.style(9, owned ? color : p.c.textDim, weight: FontWeight.w700),
        align: 0.5, vAlign: 0.5);
    canvas.restore();
  }
}
