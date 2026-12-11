import 'dart:math' as math;
import 'dart:ui';

/// A fixed polygon path with precomputed lengths, so a point at distance d
/// can be found without allocating (CLAUDE.md 10, partikel).
class Polyline {
  Polyline(List<Offset> points)
    : xs = [for (final p in points) p.dx],
      ys = [for (final p in points) p.dy],
      cum = List<double>.filled(points.length, 0) {
    assert(points.length >= 2);
    for (var i = 1; i < points.length; i++) {
      cum[i] = cum[i - 1] + math.sqrt(math.pow(xs[i] - xs[i - 1], 2) + math.pow(ys[i] - ys[i - 1], 2));
    }
  }

  final List<double> xs;
  final List<double> ys;

  /// Cumulative length at each point.
  final List<double> cum;

  double get length => cum.last;

  /// Writes the point at fraction [t] (0..1) of the length into [out] (x, y).
  void pointAt(double t, List<double> out) {
    final d = t.clamp(0.0, 1.0) * length;
    var i = 1;
    while (i < cum.length - 1 && cum[i] < d) {
      i++;
    }
    final seg = cum[i] - cum[i - 1];
    final f = seg <= 0 ? 0.0 : (d - cum[i - 1]) / seg;
    out[0] = xs[i - 1] + (xs[i] - xs[i - 1]) * f;
    out[1] = ys[i - 1] + (ys[i] - ys[i - 1]) * f;
  }
}
