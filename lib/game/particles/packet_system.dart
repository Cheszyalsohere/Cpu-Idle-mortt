import 'dart:math' as math;
import 'dart:ui';

import '../../core/balance.dart';
import '../components/rig_paint.dart';
import '../layout.dart';
import '../rig_frame.dart';
import 'polyline.dart';

/// Particle kinds (CLAUDE.md 10, tabel partikel). Color comes from the theme at render time.
enum PacketKind { request, rejected, token, result, output, power, hbm, clock, heat, bubble }

class Emitter {
  Emitter(this.kind, this.path, {required this.radius, required this.speed, this.fadeOutOnly = false});
  final PacketKind kind;
  final Polyline path;
  final double radius;

  /// Travel speed in px/s.
  final double speed;
  final bool fadeOutOnly;

  /// Spawns per second, set every frame from the sim.
  double rate = 0;
  double _acc = 0;
}

class Packet {
  bool active = false;
  int emitter = 0;
  double t = 0;
  double dur = 1;
  double radius = 4;
}

/// Pooled dots moving along rig paths. No allocation in update/render after build.
class PacketSystem {
  PacketSystem({int seed = 7}) : _rng = math.Random(seed);

  static const maxActive = 120;

  final math.Random _rng;
  final List<Packet> pool = List.generate(maxActive, (_) => Packet());
  List<Emitter> emitters = const [];
  int activeCount = 0;
  final _pt = [0.0, 0.0];
  final _glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

  RigLayout? _builtFor;
  int _builtClusters = -1;

  /// Rebuild paths when the layout or cluster count changes.
  void ensurePaths(RigLayout l, int clusters) {
    if (identical(l, _builtFor) && clusters == _builtClusters) return;
    _builtFor = l;
    _builtClusters = clusters;
    emitters = _buildEmitters(l, clusters);
    // Random head start so dots show up right away instead of after a full period.
    for (final e in emitters) {
      e._acc = _rng.nextDouble();
    }
    for (final p in pool) {
      p.active = false;
    }
    activeCount = 0;
  }

  static List<Emitter> _buildEmitters(RigLayout l, int n) {
    final s = l.s;
    final v = 70 * s;
    final list = <Emitter>[];
    final q = l.queueZone;
    final cx = q.center.dx;

    // request: Users → funnel → Tokenizer.
    list.add(
      Emitter(
        PacketKind.request,
        Polyline([l.users.center, Offset(cx, q.bottom - 2 * s), Offset(cx, q.top + 4 * s), l.tokenizer.center]),
        radius: 2.8 * s,
        speed: v,
      ),
    );
    // rejected: Users → up → right to DITOLAK, fades out.
    list.add(
      Emitter(
        PacketKind.rejected,
        Polyline([
          Offset(l.users.center.dx + 20 * s, l.users.top),
          Offset(l.users.center.dx + 20 * s, q.center.dy + 10 * s),
          Offset(q.right - 18 * s, q.top + 26 * s),
        ]),
        radius: 2.5 * s,
        speed: v,
        fadeOutOnly: true,
      ),
    );

    for (var i = 0; i < n; i++) {
      final c = l.clusterSlot(i, n);
      final b = l.bufferSlot(i, n);
      // token: Tokenizer → branch to cluster (through its buffer).
      list.add(
        Emitter(
          PacketKind.token,
          Polyline([
            l.tokenizer.topCenter,
            Offset(l.tokenizer.center.dx, b.bottom + 1 * s),
            Offset(b.center.dx, b.bottom + 1 * s),
            Offset(b.center.dx, c.bottom - 2 * s),
          ]),
          radius: 2 * s,
          speed: v,
        ),
      );
      // result: rises inside the cluster column.
      list.add(
        Emitter(
          PacketKind.result,
          Polyline([Offset(c.left + 3 * s, c.bottom - 14 * s), Offset(c.left + 3 * s, c.top + 4 * s)]),
          radius: 2 * s,
          speed: v * 1.2,
        ),
      );
      // output: top of cluster → merge → Billing (top edge, center).
      list.add(
        Emitter(
          PacketKind.output,
          Polyline([
            Offset(c.center.dx, c.top),
            Offset(c.center.dx, l.clusterLabels.top + 1 * s),
            Offset(l.clusters.center.dx, l.clusterLabels.top + 1 * s),
            Offset(l.clusters.center.dx, 0),
          ]),
          radius: 2.5 * s,
          speed: v,
        ),
      );
    }

    final first = l.clusterSlot(0, n);
    final edge = first.left;
    // power / HBM / clock feed the clusters from the left column.
    list.add(
      Emitter(
        PacketKind.power,
        Polyline([l.psu.centerRight, Offset(edge - 1 * s, l.psu.center.dy), Offset(edge, first.bottom - 20 * s)]),
        radius: 2 * s,
        speed: v,
      ),
    );
    list.add(
      Emitter(
        PacketKind.hbm,
        Polyline([l.hbm.centerRight, Offset(edge, l.hbm.center.dy.clamp(first.top, first.bottom))]),
        radius: 2 * s,
        speed: v * 0.8,
      ),
    );
    list.add(
      Emitter(
        PacketKind.clock,
        Polyline([l.clock.centerRight, Offset(edge, l.clock.center.dy.clamp(first.top, first.bottom))]),
        radius: 1.5 * s,
        speed: v * 0.8,
      ),
    );
    // heat: right side of the clusters → radiator.
    final last = l.clusterSlot(n - 1, n);
    final hx = l.clusters.right;
    list.add(
      Emitter(
        PacketKind.heat,
        Polyline([
          Offset(last.right, last.center.dy),
          Offset(hx, last.center.dy),
          Offset(l.radiator.left + 4 * s, l.radiator.center.dy),
        ]),
        radius: 2 * s,
        speed: v,
      ),
    );
    // bubbles drifting up inside the radiator.
    for (final fx in const [0.25, 0.5, 0.75]) {
      final x = l.radiator.left + l.radiator.width * fx;
      list.add(
        Emitter(
          PacketKind.bubble,
          Polyline([Offset(x, l.radiator.bottom - 4 * s), Offset(x, l.radiator.top + 4 * s)]),
          radius: 1.2 * s,
          speed: v * 0.6,
        ),
      );
    }
    return list;
  }

  /// Spawn rates from the sim (one dot ≈ 50 req / 100 tok, with a visible minimum).
  void setRates(RigFrame f) {
    double r(double value, double unit, {double min = 1.4, double max = 6}) =>
        value <= 0.01 ? 0 : (value / unit).clamp(min, max);
    final n = math.max(1, f.clusters.length);
    final heat = ((f.temp - Balance.tempBase) / (f.tempLimit - Balance.tempBase)).clamp(0.0, 1.5);
    for (final e in emitters) {
      e.rate = switch (e.kind) {
        PacketKind.request => r(f.admitted, 50, min: 2, max: 8),
        PacketKind.rejected => r(f.rejected, 50, min: 1, max: 5),
        PacketKind.token => r(f.servedTok / n, 100, min: 1.6, max: 5),
        PacketKind.result => r(f.servedTok / n, 100, min: 1.2, max: 4),
        PacketKind.output => r(f.servedTok / n, 100, min: 1.2, max: 4),
        PacketKind.power => r(f.psuLoad, 0.3, min: 0.4, max: 3),
        PacketKind.hbm => r(f.servedTok, 100, min: 0.5, max: 3),
        PacketKind.clock => f.clockGHz * 0.8,
        PacketKind.heat => 0.3 + heat * 2.5,
        PacketKind.bubble => 0.2 + heat * 0.8,
      };
    }
  }

  void update(double dt) {
    for (final p in pool) {
      if (!p.active) continue;
      p.t += dt / p.dur;
      if (p.t >= 1) {
        p.active = false;
        activeCount--;
      }
    }
    for (var i = 0; i < emitters.length; i++) {
      final e = emitters[i];
      e._acc = math.min(e._acc + e.rate * dt, 3);
      while (e._acc >= 1) {
        e._acc -= 1;
        _spawn(i, e);
      }
    }
  }

  void _spawn(int index, Emitter e) {
    if (activeCount >= maxActive) return;
    for (final p in pool) {
      if (p.active) continue;
      p
        ..active = true
        ..emitter = index
        ..t = 0
        ..dur = e.path.length / (e.speed * (0.85 + _rng.nextDouble() * 0.3))
        ..radius = e.radius * (0.85 + _rng.nextDouble() * 0.3);
      activeCount++;
      return;
    }
  }

  Color colorOf(PacketKind k, RigPaint p) {
    final c = p.c;
    return switch (k) {
      PacketKind.request => c.request,
      PacketKind.rejected => c.danger,
      PacketKind.token => c.token,
      PacketKind.result => c.money,
      PacketKind.output => c.moneyLine,
      PacketKind.power => c.psuBright,
      PacketKind.hbm => c.hbm,
      PacketKind.clock || PacketKind.heat => c.clock,
      PacketKind.bubble => c.isDark ? const Color(0xFFFFFFFF) : c.heat,
    };
  }

  void render(Canvas canvas, RigPaint p) {
    final dark = p.c.isDark;
    for (final pk in pool) {
      if (!pk.active) continue;
      final e = emitters[pk.emitter];
      e.path.pointAt(pk.t, _pt);
      // Fade in over the first 10%, out over the last 12%.
      var a = 1.0;
      if (!e.fadeOutOnly && pk.t < 0.10) a = pk.t / 0.10;
      final outStart = e.fadeOutOnly ? 0.4 : 0.88;
      if (pk.t > outStart) a = math.min(a, (1 - pk.t) / (1 - outStart));
      if (a <= 0) continue;
      final color = colorOf(e.kind, p);
      final center = Offset(_pt[0], _pt[1]);
      if (dark) {
        _glow.color = color.withValues(alpha: 0.5 * a);
        canvas.drawCircle(center, pk.radius * 2, _glow);
        canvas.drawCircle(center, pk.radius, p.fill(color.withValues(alpha: a)));
      } else {
        canvas.drawCircle(center, pk.radius, p.fill(color.withValues(alpha: a)));
        canvas.drawCircle(center, pk.radius + 0.5, p.stroke(color.withValues(alpha: 0.6 * a), 0.7));
      }
    }
  }
}
