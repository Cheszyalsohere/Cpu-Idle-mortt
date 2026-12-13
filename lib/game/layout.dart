import 'dart:math' as math;
import 'dart:ui';

/// Rects of every rig part for a given canvas size (CLAUDE.md 8.1).
/// Columns `66 | flexible | 62` on a 366-wide base (390 minus 12 px margins).
/// The particle paths in M4 are built from these rects too.
class RigLayout {
  RigLayout._({
    required this.size,
    required this.s,
    required this.clock,
    required this.hbm,
    required this.psu,
    required this.center,
    required this.clusterLabels,
    required this.clusters,
    required this.buffers,
    required this.tokenizer,
    required this.queueZone,
    required this.users,
    required this.heatLabel,
    required this.radiator,
    required this.fans,
    required this.temp,
  });

  static const baseWidth = 366.0;

  final Size size;

  /// Scale from the 366 base.
  final double s;
  final Rect clock, hbm, psu;
  final Rect center, clusterLabels, clusters, buffers, tokenizer, queueZone, users;
  final Rect heatLabel, radiator, fans, temp;

  factory RigLayout.of(Size size) {
    final s = size.width / baseWidth;
    final h = size.height;
    final pad = 6 * s;
    final gap = 6 * s;
    final leftW = 66 * s;
    final rightW = 62 * s;
    final top = pad;
    final bottom = h - pad;
    final inner = bottom - top;

    // Left: CLOCK 30% · HBM 30% · PSU 40%.
    final lx = pad;
    final clockH = inner * 0.29;
    final hbmH = inner * 0.29;
    final clock = Rect.fromLTWH(lx, top, leftW, clockH);
    final hbm = Rect.fromLTWH(lx, clock.bottom + gap, leftW, hbmH);
    final psu = Rect.fromLTRB(lx, hbm.bottom + gap, lx + leftW, bottom);

    // Right: heat label · radiator · fans · temp.
    final rx = size.width - pad - rightW;
    final heatLabel = Rect.fromLTWH(rx, top, rightW, 14 * s);
    final tempH = 64 * s;
    final temp = Rect.fromLTRB(rx, bottom - tempH, rx + rightW, bottom);
    final fansH = math.min(rightW * 2 + 6 * s, inner * 0.36);
    final fans = Rect.fromLTRB(rx, temp.top - gap - fansH, rx + rightW, temp.top - gap);
    final radiator = Rect.fromLTRB(rx, heatLabel.bottom + 2 * s, rx + rightW, fans.top - gap);

    // Center column.
    final cx = clock.right + gap;
    final cr = rx - gap;
    final center = Rect.fromLTRB(cx, top, cr, bottom);
    final usersH = 42 * s;
    final users = Rect.fromLTRB(cx, bottom - usersH, cr, bottom);
    final queueH = math.max(70 * s, inner * 0.24);
    final queueZone = Rect.fromLTRB(cx, users.top - 4 * s - queueH, cr, users.top - 4 * s);
    final tokH = 22 * s;
    final tokenizer = Rect.fromLTRB(cx, queueZone.top - 4 * s - tokH, cr, queueZone.top - 4 * s);
    final bufH = 20 * s;
    final buffers = Rect.fromLTRB(cx, tokenizer.top - 4 * s - bufH, cr, tokenizer.top - 4 * s);
    final labels = Rect.fromLTWH(cx, top, cr - cx, 14 * s);
    final clusters = Rect.fromLTRB(cx, labels.bottom + 2 * s, cr, buffers.top - 3 * s);

    return RigLayout._(
      size: size,
      s: s,
      clock: clock,
      hbm: hbm,
      psu: psu,
      center: center,
      clusterLabels: labels,
      clusters: clusters,
      buffers: buffers,
      tokenizer: tokenizer,
      queueZone: queueZone,
      users: users,
      heatLabel: heatLabel,
      radiator: radiator,
      fans: fans,
      temp: temp,
    );
  }

  /// Column rect of cluster [i] when [owned] clusters exist. Columns keep the width they
  /// have at 4/4, starting from the left, so buying a cluster adds a column next to the
  /// last one. Index == owned is a narrow dashed column right after the last cluster: the
  /// next socket, or the NPU once all 4 clusters exist.
  Rect clusterSlot(int i, int owned) {
    final narrowW = (slots > 4 ? 14 : 20) * s;
    final g = (slots > 4 ? 3 : 5) * s;
    final w = (clusters.width - narrowW - slots * g) / slots;
    final top = clusters.top + topInset;
    final h = clusters.height - topInset;
    if (i < owned) return Rect.fromLTWH(clusters.left + i * (w + g), top, w, h);
    return Rect.fromLTWH(clusters.left + owned * (w + g), top, narrowW, h);
  }

  /// Column count the cluster area is laid out for (4 on chips, 6 servers in a rack).
  int slots = 4;

  /// Space reserved above the columns (the rack SWITCH bar).
  double topInset = 0;

  /// SWITCH bar above the server columns (Server Rack only).
  Rect get switchBar => Rect.fromLTWH(clusters.left, clusters.top, clusters.width, topInset - 3 * s);

  /// Buffer strip under cluster [i].
  Rect bufferSlot(int i, int owned) {
    final c = clusterSlot(i, owned);
    return Rect.fromLTRB(c.left, buffers.top, c.right, buffers.bottom);
  }
}
