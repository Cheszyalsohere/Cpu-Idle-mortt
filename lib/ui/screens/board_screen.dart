import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/build_status.dart';
import '../../core/economy/format.dart';
import '../../core/economy/prestige.dart';
import '../../core/models/chip_state.dart';
import '../../core/sim/pipeline.dart';
import '../../core/models/game_state.dart';
import '../../core/sim/daylight.dart';
import '../../state/game_controller.dart';
import '../nav.dart';
import '../theme/tokens.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/build_panel.dart';
import '../widgets/common.dart';
import '../widgets/release_card.dart';
import '../widgets/screen_header.dart';

/// Board (CLAUDE.md 8.2, 6.18): location tabs CHIP · GPU · RACK · HALL. CHIP = 4 sockets 2×2 on a bus.
class BoardScreen extends ConsumerStatefulWidget {
  const BoardScreen({super.key});

  @override
  ConsumerState<BoardScreen> createState() => _BoardScreenState();
}

enum _Loc { chip, gpu, rack, hall }

class _BoardScreenState extends ConsumerState<BoardScreen> {
  _Loc? _loc;

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(gameProvider);
    final c = context.rig;
    final sc = context.sc;
    final status = BuildStatus.of(v.s, v.snap.incomePerMin);
    final gpu = v.s.chips[NodeType.gpu.index];
    final rack = v.s.chips[NodeType.rack.index];
    final hall = v.s.chips[NodeType.hall.index];
    final loc = _loc ??
        switch (v.s.chips[v.s.activeChip].node) {
          NodeType.gpu => _Loc.gpu,
          NodeType.rack => _Loc.rack,
          NodeType.hall => _Loc.hall,
          _ => _Loc.chip,
        };

    void open(int i) {
      ref.read(gameProvider.notifier).setActiveChip(i);
      ref.read(navProvider.notifier).state = NavTab.rig;
    }

    final Widget page = switch (loc) {
      _Loc.chip => _chipPage(context, v, status, open),
      _Loc.gpu || _Loc.rack || _Loc.hall => () {
          final node = switch (loc) {
            _Loc.gpu => NodeType.gpu,
            _Loc.rack => NodeType.rack,
            _ => NodeType.hall,
          };
          final i = node.index;
          return _UnitPage(
            chip: v.s.chips[i],
            index: i,
            outTok: v.snap.forChip(i)?.servedTok ?? 0,
            status: status?.chip == i ? status : null,
            onOpen: () => open(i),
          );
        }(),
    };

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ScreenHeader(title: 'BOARD', subtitle: 'semua chip jalan paralel · satu dompet'),
      Padding(
        padding: EdgeInsets.fromLTRB(16 * sc, 0, 16 * sc, 6 * sc),
        child: Row(children: [
          for (final l in _Loc.values) ...[
            if (l != _Loc.chip) SizedBox(width: 6 * sc),
            Expanded(
              child: _LocTab(
                label: const ['CHIP', 'GPU', 'RACK', 'HALL'][l.index],
                active: l == loc,
                locked: switch (l) {
                  _Loc.chip => false,
                  _Loc.gpu => !gpu.unlocked && status?.chip != NodeType.gpu.index,
                  _Loc.rack => !rack.unlocked && status?.chip != NodeType.rack.index,
                  _Loc.hall => !hall.unlocked && status?.chip != NodeType.hall.index,
                },
                onTap: () => setState(() => _loc = l),
              ),
            ),
          ],
        ]),
      ),
      Expanded(
        child: ListView(padding: EdgeInsets.fromLTRB(16 * sc, 4 * sc, 16 * sc, 24 * sc), children: [
          Row(children: [
            const Caps('INCOME TOTAL / MNT'),
            const Spacer(),
            Text(Fmt.money(v.snap.incomePerMin),
                style: Tokens.mono(size: 16 * sc, color: c.money, weight: FontWeight.w800)),
          ]),
          SizedBox(height: 10 * sc),
          page,
          if (Prestige.reached3nm(v.s)) ...[
            SizedBox(height: 12 * sc),
            const ReleaseCard(),
          ],
          SizedBox(height: 12 * sc),
          Container(
            padding: EdgeInsets.fromLTRB(10 * sc, 8 * sc, 8 * sc, 8 * sc),
            decoration: BoxDecoration(border: Border(left: BorderSide(color: c.cyan, width: 3))),
            child: Text(
              'Semua chip tetap jalan waktu app ditutup (maks ${Fmt.duration(Prestige.offlineCapSeconds(v.s))}). '
              'Build juga tetap jalan.',
              style: Tokens.ui(size: 12 * sc, color: c.textDim),
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _chipPage(BuildContext context, GameView v, BuildStatus? status, void Function(int) open) {
    final c = context.rig;
    final sc = context.sc;
    final chipStatus = status != null && status.chip < Balance.chipSockets ? status : null;
    final locStatus = status != null && status.chip >= Balance.chipSockets ? status : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: EdgeInsets.all(10 * sc),
        decoration: c.panel(c.cyan, radius: 12, glow: false),
        child: CustomPaint(
          painter: _BusPainter(c.cyan.withValues(alpha: 0.35), 1.5 * sc),
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 14 * sc,
            crossAxisSpacing: 14 * sc,
            childAspectRatio: 1.05,
            children: [
              for (var i = 0; i < Balance.chipSockets; i++)
                _Socket(
                  index: i,
                  state: BuildStatus.socket(v.s, i),
                  chip: v.s.chips[i],
                  prevLabel: i > 0 ? v.s.chips[i - 1].node.label : '',
                  active: i == v.s.activeChip,
                  outTok: v.snap.forChip(i)?.servedTok ?? 0,
                  status: chipStatus?.chip == i ? chipStatus : null,
                  onTap: () => open(i),
                ),
            ],
          ),
        ),
      ),
      SizedBox(height: 12 * sc),
      if (chipStatus != null || locStatus != null)
        Container(
          padding: EdgeInsets.all(12 * sc),
          decoration: c.panel((chipStatus ?? locStatus)!.building ? c.clock : c.cyan, radius: 10, glow: false)
              .copyWith(color: c.cardBg),
          child: BuildPanel(status: (chipStatus ?? locStatus)!),
        )
      else
        Container(
          padding: EdgeInsets.all(12 * sc),
          decoration: c.panel(c.textMuted, radius: 10, glow: false),
          child: Row(children: [
            Icon(Icons.dns_outlined, size: 18 * sc, color: c.textDim),
            SizedBox(width: 8 * sc),
            Expanded(
              child: Text('Semua socket kepake. Lanjut ke lokasi lewat tab GPU di atas.',
                  style: Tokens.ui(size: 12 * sc, color: c.textDim)),
            ),
          ]),
        ),
    ]);
  }
}

class _LocTab extends StatelessWidget {
  const _LocTab({required this.label, required this.active, required this.locked, required this.onTap});
  final String label;
  final bool active;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 30 * sc,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? c.cyan : c.cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? c.cyan : c.cardBorder, width: 1.5),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (locked) ...[
            Icon(Icons.lock_outline, size: 11 * sc, color: active ? c.bg : c.textMuted),
            SizedBox(width: 3 * sc),
          ],
          Text(label,
              style: Tokens.mono(
                  size: 11 * sc, color: active ? c.bg : (locked ? c.textMuted : c.text), weight: FontWeight.w800)),
        ]),
      ),
    );
  }
}

/// A location page (GPU Board, Server Rack): the unit and its special stage, or what it takes to build it.
class _UnitPage extends ConsumerWidget {
  const _UnitPage({
    required this.chip,
    required this.index,
    required this.outTok,
    required this.status,
    required this.onOpen,
  });
  final ChipState chip;
  final int index;
  final double outTok;
  final BuildStatus? status;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rig;
    final sc = context.sc;
    final s = ref.watch(gameProvider).s;
    final isRack = chip.node == NodeType.rack;
    final isHall = chip.node.isHall;
    final name = chip.node.longName;
    final color = isHall ? c.psu : (isRack ? c.cyanAlt : c.hbm);
    final intro = Text(
      isHall
          ? 'Sampai 8 row × 8 rack. Listrik dari Grid + Solar (cuma siang) + Battery buat malam. '
              'Chiller makin lemah kalau udara luar panas. Income ikut jam HP lu.'
          : isRack
          ? 'Sampai 6 server × 8 GPU. 35% token harus pindah antar-server lewat NIC tiap server dan satu Switch. '
              'Jaringan yang sempit bikin GPU nganggur.'
          : 'Satu papan, sampai 4 GPU. Semua GPU berbagi satu pool VRAM: nambah GPU tanpa nambah VRAM '
              'bikin tiap GPU kebagian lebih sedikit.',
      style: Tokens.ui(size: 12 * sc, color: c.textDim),
    );
    if (!chip.unlocked) {
      final st = status;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: EdgeInsets.all(12 * sc),
          decoration: c.panel(color, radius: 12, glow: false).copyWith(color: c.cardBg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(isHall ? Icons.apartment : (isRack ? Icons.dns_outlined : Icons.developer_board), size: 20 * sc, color: color),
              SizedBox(width: 6 * sc),
              Text(name, style: Tokens.mono(size: 15 * sc, color: c.text, weight: FontWeight.w800)),
            ]),
            SizedBox(height: 6 * sc),
            intro,
          ]),
        ),
        SizedBox(height: 12 * sc),
        if (st != null)
          Container(
            padding: EdgeInsets.all(12 * sc),
            decoration: c.panel(st.building ? c.clock : c.cyan, radius: 10, glow: false).copyWith(color: c.cardBg),
            child: BuildPanel(status: st),
          )
        else
          Container(
            padding: EdgeInsets.all(12 * sc),
            decoration: c.panel(c.textMuted, radius: 10, glow: false),
            child: Row(children: [
              Icon(Icons.lock_outline, size: 18 * sc, color: c.textMuted),
              SizedBox(width: 8 * sc),
              Expanded(
                child: Text(
                    isHall
                        ? 'Kebuka setelah Server Rack jadi.'
                        : (isRack ? 'Kebuka setelah GPU Board jadi.' : 'Kebuka setelah 2NM jadi.'),
                    style: Tokens.ui(size: 12 * sc, color: c.textDim)),
              ),
            ]),
          ),
      ]);
    }

    final cap = Pipeline.capacity(chip, s, throttled: false);
    if (isHall) return _hallCard(context, s, cap, color, name, intro);
    final need = cap.clusters.fold(0.0, (a, cl) => a + cl.computeTok);
    // GPU: VRAM pool vs what the GPUs want. Rack: network cap vs what the servers can compute.
    final pool = isRack ? cap.netTok : Pipeline.vramTok(chip, s);
    final shares = [
      for (final cl in cap.clusters) isRack ? (need <= 0 ? 0.0 : cl.computeTok / need) : cl.hbmTok / pool,
    ];
    final active = s.activeChip == index;
    return GestureDetector(
      onTap: onOpen,
      child: Container(
        padding: EdgeInsets.all(12 * sc),
        decoration: c.panel(active ? c.selected : color, radius: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Text(name, style: Tokens.mono(size: 15 * sc, color: c.text, weight: FontWeight.w800)),
            const Spacer(),
            if (active) Caps('AKTIF', color: c.selected, size: 8.5) else Caps('BUKA RIG', color: c.cyan, size: 8.5),
          ]),
          SizedBox(height: 10 * sc),
          SizedBox(height: 90 * sc, child: _MiniCores(chip: chip)),
          SizedBox(height: 10 * sc),
          Row(children: [
            Caps(isRack ? 'NETWORK' : 'VRAM POOL', color: color),
            const Spacer(),
            Text('${Fmt.compact(math.min(need, pool))} / ${Fmt.compact(pool)} tok/s',
                style: Tokens.mono(size: 11 * sc, color: c.text)),
          ]),
          SizedBox(height: 4 * sc),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Row(children: [
              for (var k = 0; k < cap.clusters.length; k++)
                Expanded(
                  flex: math.max(1, (shares[k] * 1000).round()),
                  child: Container(
                    height: 8 * sc,
                    margin: EdgeInsets.only(right: k == cap.clusters.length - 1 ? 0 : 2),
                    color: color.withValues(alpha: 1 - 0.12 * k),
                  ),
                ),
            ]),
          ),
          SizedBox(height: 4 * sc),
          Text(
            need > pool
                ? (isRack
                    ? 'Server sanggup ${Fmt.compact(need)} tok/s, jaringan cuma ${Fmt.compact(pool)}. Upgrade NIC atau Switch.'
                    : 'GPU butuh ${Fmt.compact(need)} tok/s data, VRAM cuma ${Fmt.compact(pool)}. Upgrade VRAM.')
                : (isRack ? 'Jaringan cukup buat semua server.' : 'VRAM cukup buat semua GPU.'),
            style: Tokens.ui(size: 11 * sc, color: need > pool ? c.bottleneck : c.textMuted),
          ),
          SizedBox(height: 8 * sc),
          Text('${Fmt.compact(outTok)} tok/s', style: Tokens.mono(size: 12 * sc, color: c.textDim, weight: FontWeight.w600)),
          SizedBox(height: 6 * sc),
          intro,
        ]),
      ),
    );
  }

  Widget _hallCard(BuildContext context, GameState s, ChipCapacity cap, Color color, String name, Widget intro) {
    final c = context.rig;
    final sc = context.sc;
    final active = s.activeChip == index;
    final hour = Daylight.hour(s.clockMs);
    final supply = cap.gridW + cap.solarW + cap.batteryW;
    final parts = [(cap.gridW, c.cyan, 'GRID'), (cap.solarW, c.psuBright, 'SOLAR'), (cap.batteryW, c.money, 'BATTERY')];
    final batFrac = cap.batteryCapWs <= 0 ? 0.0 : (chip.batteryWs / cap.batteryCapWs).clamp(0.0, 1.0);
    final short = cap.watts > supply;
    return GestureDetector(
      onTap: onOpen,
      child: Container(
        padding: EdgeInsets.all(12 * sc),
        decoration: c.panel(active ? c.selected : color, radius: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Text(name, style: Tokens.mono(size: 15 * sc, color: c.text, weight: FontWeight.w800)),
            const Spacer(),
            if (active) Caps('AKTIF', color: c.selected, size: 8.5) else Caps('BUKA RIG', color: c.cyan, size: 8.5),
          ]),
          SizedBox(height: 10 * sc),
          SizedBox(height: 90 * sc, child: _MiniCores(chip: chip)),
          SizedBox(height: 10 * sc),
          Row(children: [
            Caps('LISTRIK · ${hour.floor().toString().padLeft(2, '0')}:00', color: color),
            const Spacer(),
            Text('${Fmt.watts(cap.watts)} / ${Fmt.watts(supply)}', style: Tokens.mono(size: 11 * sc, color: c.text)),
          ]),
          SizedBox(height: 4 * sc),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Row(children: [
              for (final (w, col, _) in parts)
                if (w > 0)
                  Expanded(
                    flex: math.max(1, (w / math.max(supply, 1) * 1000).round()),
                    child: Container(height: 8 * sc, margin: const EdgeInsets.only(right: 2), color: col),
                  ),
            ]),
          ),
          SizedBox(height: 4 * sc),
          Wrap(spacing: 10 * sc, children: [
            for (final (w, col, label) in parts)
              Text('$label ${Fmt.watts(w)}', style: Tokens.mono(size: 10 * sc, color: col)),
            Text('BATT ${(batFrac * 100).round()}%', style: Tokens.mono(size: 10 * sc, color: c.money)),
          ]),
          SizedBox(height: 4 * sc),
          Text(
            short
                ? (cap.solarW > 0
                    ? 'Rack butuh ${Fmt.watts(cap.watts)}, listrik cuma ${Fmt.watts(supply)}. Upgrade Grid atau Solar.'
                    : 'Malam: solar mati. Upgrade Battery biar malam tetap kuat.')
                : 'Listrik cukup. Chiller ${Fmt.watts(cap.coolingCap)}, udara luar ${(cap.outsideTemp ?? 25).round()}°.',
            style: Tokens.ui(size: 11 * sc, color: short ? c.bottleneck : c.textMuted),
          ),
          SizedBox(height: 8 * sc),
          Text('${Fmt.compact(outTok)} tok/s', style: Tokens.mono(size: 12 * sc, color: c.textDim, weight: FontWeight.w600)),
          SizedBox(height: 6 * sc),
          intro,
        ]),
      ),
    );
  }
}

class _Socket extends StatelessWidget {
  const _Socket({
    required this.index,
    required this.state,
    required this.chip,
    required this.prevLabel,
    required this.active,
    required this.outTok,
    required this.status,
    required this.onTap,
  });

  final int index;
  final SocketState state;
  final ChipState chip;
  final String prevLabel;
  final bool active;
  final double outTok;
  final BuildStatus? status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final node = chip.node.label;

    final Color color;
    final Widget body;
    switch (state) {
      case SocketState.built:
        color = active ? c.selected : c.cluster;
        body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Text(node, style: Tokens.mono(size: 15 * sc, color: c.text, weight: FontWeight.w800)),
            const Spacer(),
            if (active) Caps('AKTIF', color: c.selected, size: 8.5),
          ]),
          SizedBox(height: 6 * sc),
          Expanded(child: _MiniCores(chip: chip)),
          SizedBox(height: 6 * sc),
          Text('${Fmt.compact(outTok)} tok/s',
              style: Tokens.mono(size: 11 * sc, color: c.textDim, weight: FontWeight.w600)),
        ]);
      case SocketState.building:
        color = c.clock;
        body = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.precision_manufacturing_outlined, size: 22 * sc, color: c.clock),
          SizedBox(height: 4 * sc),
          Text(node, style: Tokens.mono(size: 15 * sc, color: c.text, weight: FontWeight.w800)),
          const Caps('LAGI DI-BUILD', size: 8.5),
          SizedBox(height: 6 * sc),
          if (status != null) ...[
            Text(Fmt.duration(status!.remainingSeconds!),
                style: Tokens.mono(size: 12 * sc, color: c.clock, weight: FontWeight.w700)),
            SizedBox(height: 4 * sc),
            LinearProgressIndicator(
              value: status!.buildFrac,
              minHeight: 4 * sc,
              color: c.clock,
              backgroundColor: c.divider,
            ),
          ],
        ]);
      case SocketState.next:
        color = c.cyan;
        final s = status;
        body = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('+ $node', style: Tokens.mono(size: 18 * sc, color: c.cyan, weight: FontWeight.w800)),
          SizedBox(height: 6 * sc),
          if (s != null) ...[
            Caps('JOBS ${s.jobsDone}/${Balance.jobsPerChip}', color: s.jobsOk ? c.money : c.textDim, size: 8.5),
            SizedBox(height: 3 * sc),
            Caps('INCOME ${(s.incomeFrac * 100).floor()}%', color: s.incomeOk ? c.money : c.textDim, size: 8.5),
            SizedBox(height: 3 * sc),
            Caps(Fmt.money(s.price), color: s.cashOk ? c.money : c.textDim, size: 8.5),
          ],
        ]);
      case SocketState.locked:
        color = c.textMuted;
        body = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.lock_outline, size: 22 * sc, color: c.textMuted),
          SizedBox(height: 4 * sc),
          Text(node, style: Tokens.mono(size: 14 * sc, color: c.textDim, weight: FontWeight.w700)),
          Caps('Setelah $prevLabel', size: 8.5),
        ]);
    }

    return Semantics(
      button: state == SocketState.built,
      label: 'Socket $node',
      child: GestureDetector(
        onTap: state == SocketState.built ? onTap : null,
        child: Container(
          padding: EdgeInsets.all(10 * sc),
          decoration: c.panel(
            state == SocketState.locked ? color.withValues(alpha: 0.5) : color,
            radius: 10,
            glow: state != SocketState.locked,
          ),
          child: body,
        ),
      ),
    );
  }
}

/// Tiny core grid: one column per cluster, lit cells = cores.
class _MiniCores extends StatelessWidget {
  const _MiniCores({required this.chip});
  final ChipState chip;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    return LayoutBuilder(builder: (context, box) {
      const rows = 8, cols = 2, g = 2.0;
      final n = chip.spec.maxClusters;
      final colW = (box.maxWidth - (n - 1) * 4) / n;
      final cell = ((colW - g) / cols).clamp(2.0, 10.0);
      final cellH = ((box.maxHeight - (rows - 1) * g) / rows).clamp(2.0, 8.0);
      return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var k = 0; k < n; k++) ...[
          if (k > 0) const SizedBox(width: 4),
          SizedBox(
            width: colW,
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              for (var r = rows - 1; r >= 0; r--)
                Padding(
                  padding: const EdgeInsets.only(top: g),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var col = 0; col < cols; col++)
                      Container(
                        width: cell,
                        height: cellH,
                        margin: EdgeInsets.only(left: col == 0 ? 0 : g),
                        decoration: BoxDecoration(
                          color: k < chip.clusters.length && r * cols + col < chip.clusters[k].cores
                              ? c.coreBorder
                              : c.divider,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                  ]),
                ),
            ]),
          ),
        ],
      ]);
    });
  }
}

/// Bus lines between the 4 sockets.
class _BusPainter extends CustomPainter {
  _BusPainter(this.color, this.width);
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = width
      ..style = PaintingStyle.stroke;
    final cx = size.width / 2, cy = size.height / 2;
    for (final dy in [-4.0, 0.0, 4.0]) {
      canvas.drawLine(Offset(0, cy + dy), Offset(size.width, cy + dy), p);
    }
    for (final dx in [-4.0, 0.0, 4.0]) {
      canvas.drawLine(Offset(cx + dx, 0), Offset(cx + dx, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_BusPainter old) => old.color != color || old.width != width;
}
