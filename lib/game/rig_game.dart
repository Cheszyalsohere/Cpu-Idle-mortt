import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';

import '../core/balance.dart';
import '../ui/theme/tokens.dart';
import 'components/board_painter.dart';
import 'components/cluster_painter.dart';
import 'components/cooling_painter.dart';
import 'components/pipeline_painter.dart';
import 'components/rig_paint.dart';
import 'components/side_panels.dart';
import 'layout.dart';
import 'particles/packet_system.dart';
import 'rig_frame.dart';

/// What a tap on the rig hit. Clusters select; everything else opens the Kamus entry.
sealed class RigTap {
  const RigTap();
}

class ClusterTap extends RigTap {
  const ClusterTap(this.index);
  final int index;
}

/// The dashed column right of the clusters: next cluster socket, or the NPU at 4/4.
class SocketTap extends RigTap {
  const SocketTap({required this.npu});
  final bool npu;
}

class KamusTap extends RigTap {
  const KamusTap(this.entryId);
  final String entryId;
}

/// Flame game for the rig area (CLAUDE.md 8.1). The widget pushes a new [RigFrame]
/// every sim tick and the active [RigColors] on every build.
class RigGame extends FlameGame {
  RigGame({required this.onTap, RigColors colors = RigColors.dark}) : _colors = colors;

  final void Function(RigTap tap) onTap;
  RigFrame frame = RigFrame.empty;
  RigColors _colors;
  RigLayout? _layout;
  RigPaint? _paint;
  double time = 0;
  double fanAngle = 0;

  /// Queue fill shown on screen, eased toward the sim value.
  double shownQueue = 0;
  final packets = PacketSystem();

  RigColors get colors => _colors;
  set colors(RigColors c) {
    if (identical(c, _colors)) return;
    _colors = c;
    _paint = null; // rebuild cached paints & text styles for the new theme
    _board = null;
  }

  RigLayout get layout => _layout ??= RigLayout.of(Size(size.x, size.y));
  RigPaint get paint => _paint ??= RigPaint(_colors, layout.s);

  /// Circuit-board background, recorded once per layout and theme.
  Picture? _board;
  Picture get board => _board ??= BoardPainter.record(layout, paint);

  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  Future<void> onLoad() async {
    await add(_RigBoard());
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    // GameWidget calls this on every rebuild; only drop cached layout when the size changes.
    final l = _layout;
    if (l != null && l.size.width == size.x && l.size.height == size.y) return;
    _layout = null;
    _paint = null;
    _board = null;
  }

  @override
  void update(double dt) {
    super.update(dt);
    time += dt;
    // Fan speed follows heat load (temp relative to limit).
    final load = ((frame.temp - Balance.tempBase) / (frame.tempLimit - Balance.tempBase)).clamp(0.1, 1.5);
    fanAngle = (fanAngle + dt * (2 + 10 * load)) % (2 * math.pi);
    shownQueue += (frame.queueFill - shownQueue) * math.min(1, dt * 6);
    if (size.x <= 0 || size.y <= 0) return;
    _syncSlots();
    packets
      ..ensurePaths(layout, frame.clusters.length)
      ..setRates(frame)
      ..update(dt);
  }

  /// Column count and SWITCH space follow the active unit (4 clusters, or 6 servers).
  void _syncSlots() {
    final l = layout;
    l.slots = frame.maxClusters;
    l.topInset = frame.switchTok != null ? 16 * l.s : 0;
  }

  /// Hit-test a point in game coordinates.
  RigTap? hit(Offset pt) {
    _syncSlots();
    final l = layout;
    if (frame.switchTok != null && l.switchBar.contains(pt)) return const KamusTap('switch');
    final n = frame.clusters.length;
    for (var i = 0; i < n; i++) {
      if (l.clusterSlot(i, n).contains(pt) || l.bufferSlot(i, n).contains(pt)) return ClusterTap(i);
    }
    if (l.clusterSlot(n, n).contains(pt)) return SocketTap(npu: n >= 4 && frame.hasNpuColumn);
    final targets = <(Rect, String)>[
      (l.clock, 'clock'),
      (l.hbm, frame.vramPool != null ? 'vram' : 'hbm'),
      (l.psu, frame.hall != null ? 'battery' : 'psu'),
      (l.tokenizer, 'tokenizer'),
      (l.queueZone, 'queue'),
      (Rect.fromCenter(center: l.users.center, width: 80 * l.s, height: l.users.height), 'uplink'),
      (l.users, 'users'),
      (l.heatLabel, 'radiator'),
      (l.radiator, 'radiator'),
      (l.fans, frame.hall != null ? 'chiller' : 'fan'),
      (l.temp, frame.hall != null ? 'chiller' : 'radiator'),
    ];
    for (final (r, id) in targets) {
      if (r.contains(pt)) return KamusTap(id);
    }
    return null;
  }
}

class _RigBoard extends PositionComponent with HasGameReference<RigGame>, TapCallbacks {
  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    this.size = size;
  }

  @override
  bool containsLocalPoint(Vector2 point) => true;

  @override
  void onTapUp(TapUpEvent event) {
    final p = event.localPosition;
    final t = game.hit(Offset(p.x, p.y));
    if (t != null) game.onTap(t);
  }

  @override
  void render(Canvas canvas) {
    final g = game;
    final l = g.layout;
    final p = g.paint;
    final f = g.frame;
    canvas.drawPicture(g.board);
    SidePanels.paint(canvas, l, f, p, g.time);
    ClusterPainter.paint(canvas, l, f, p, g.time);
    PipelinePainter.paint(canvas, l, f, p, g.shownQueue, g.time);
    CoolingPainter.paint(canvas, l, f, p, g.fanAngle, g.time);
    g.packets.render(canvas, p);
  }
}
