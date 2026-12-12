import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/build_status.dart';
import '../../core/economy/format.dart';
import '../../core/economy/prestige.dart';
import '../../core/models/chip_state.dart';
import '../../state/game_controller.dart';
import '../nav.dart';
import '../theme/tokens.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/build_panel.dart';
import '../widgets/common.dart';
import '../widgets/release_card.dart';
import '../widgets/screen_header.dart';

/// Board (CLAUDE.md 8.2): 4 sockets 2×2 on a bus, one total income, next-chip panel.
class BoardScreen extends ConsumerWidget {
  const BoardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(gameProvider);
    final c = context.rig;
    final sc = context.sc;
    final status = BuildStatus.of(v.s, v.snap.incomePerMin);

    void open(int i) {
      ref.read(gameProvider.notifier).setActiveChip(i);
      ref.read(navProvider.notifier).state = NavTab.rig;
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ScreenHeader(title: 'BOARD', subtitle: 'semua chip jalan paralel · satu dompet'),
      Expanded(
        child: ListView(padding: EdgeInsets.fromLTRB(16 * sc, 4 * sc, 16 * sc, 24 * sc), children: [
          Row(children: [
            const Caps('INCOME TOTAL / MNT'),
            const Spacer(),
            Text(Fmt.money(v.snap.incomePerMin),
                style: Tokens.mono(size: 16 * sc, color: c.money, weight: FontWeight.w800)),
          ]),
          SizedBox(height: 10 * sc),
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
                  for (var i = 0; i < v.s.chips.length; i++)
                    _Socket(
                      index: i,
                      state: BuildStatus.socket(v.s, i),
                      chip: v.s.chips[i],
                      prevLabel: i > 0 ? v.s.chips[i - 1].node.label : '',
                      active: i == v.s.activeChip,
                      outTok: v.snap.forChip(i)?.servedTok ?? 0,
                      status: status?.chip == i ? status : null,
                      onTap: () => open(i),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(height: 12 * sc),
          if (status != null)
            Container(
              padding: EdgeInsets.all(12 * sc),
              decoration: c.panel(status.building ? c.clock : c.cyan, radius: 10, glow: false)
                  .copyWith(color: c.cardBg),
              child: BuildPanel(status: status),
            )
          else
            GestureDetector(
              onTap: () => showSoon(context, 'Lokasi BOARD'),
              child: Container(
                padding: EdgeInsets.all(12 * sc),
                decoration: c.panel(c.textMuted, radius: 10, glow: false),
                child: Row(children: [
                  Icon(Icons.dns_outlined, size: 18 * sc, color: c.textDim),
                  SizedBox(width: 8 * sc),
                  Expanded(
                    child: Text('Semua socket kepake. Lokasi berikutnya (BOARD): segera.',
                        style: Tokens.ui(size: 12 * sc, color: c.textDim)),
                  ),
                ]),
              ),
            ),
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
      const n = Balance.maxClusters;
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
