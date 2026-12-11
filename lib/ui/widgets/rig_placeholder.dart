import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/economy/format.dart';
import '../../core/models/game_state.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// Temporary rig area with live numbers (M2). The Flame rig replaces it in M3.
/// Same 3-column layout: CLOCK/HBM/PSU · clusters + pipeline · heat/cooling.
class RigPlaceholder extends ConsumerWidget {
  const RigPlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(gameProvider);
    final a = v.active;
    final c = context.rig;
    final sc = context.sc;
    if (a == null) return const SizedBox.shrink();
    final chip = v.s.chips[v.s.activeChip];
    final cap = a.capacity;
    final sel = chip.selectedCluster.clamp(0, cap.clusters.length - 1);
    final selCap = cap.clusters[sel];

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12 * sc, vertical: 4 * sc),
      padding: EdgeInsets.all(8 * sc),
      decoration: BoxDecoration(
        color: c.rigPanelBg,
        borderRadius: BorderRadius.circular(Tokens.rPanel),
        border: Border.all(color: c.rigBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 70 * sc,
            child: Column(
              children: [
                Expanded(child: _Stat('CLOCK', 'C${sel + 1}', selCap.clockGHz.toStringAsFixed(2), 'GHz', c.clock)),
                SizedBox(height: 6 * sc),
                Expanded(child: _Stat('HBM', 'C${sel + 1}', Fmt.compact(selCap.hbmTok), 'tok/s', c.hbm)),
                SizedBox(height: 6 * sc),
                Expanded(
                  child: _Stat(
                    'PSU',
                    Fmt.watts(cap.watts),
                    Fmt.watts(cap.psuCap),
                    'kapasitas',
                    cap.powerFactor < 1 ? c.danger : c.psuBright,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8 * sc),
          Expanded(
            child: Column(
              children: [
                Expanded(
                  flex: 5,
                  child: Row(
                    children: [
                      for (var i = 0; i < chip.clusters.length; i++) ...[
                        if (i > 0) SizedBox(width: 5 * sc),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => ref.read(gameProvider.notifier).selectCluster(i),
                            child: _Cluster(
                              index: i,
                              cores: chip.clusters[i].cores,
                              tok: cap.clusters[i].tok,
                              selected: i == sel,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: 6 * sc),
                _Line('TOKENIZER', '1 req → ${cap.tokPerReq} tok', c.token),
                _Line('ANTREAN', '${a.queueFill.round()} / ${a.queueCap}', c.moneyLine),
                _Line('DITOLAK', '${Fmt.compact(a.rejected)}/s', a.rejected > 0.01 ? c.danger : c.textMuted),
                _Line('USERS', '${Fmt.compact(cap.demand)} req/s', c.usersLight),
                _Line('UPLINK', '${Fmt.compact(cap.uplinkCap)} req/s', c.request),
              ],
            ),
          ),
          SizedBox(width: 8 * sc),
          SizedBox(
            width: 64 * sc,
            child: Column(
              children: [
                Expanded(child: _Stat('HEAT', 'OUT', '${cap.fanCount}', 'kipas', c.heat)),
                SizedBox(height: 6 * sc),
                Expanded(
                  child: _Stat(
                    v.s.boostActive(BoostType.cooling) ? 'BOOST' : 'COOLING',
                    'limit ${cap.tempLimit.round()}°',
                    '${cap.temp.round()}°',
                    a.throttled ? 'THROTTLE' : 'suhu',
                    a.throttled ? c.danger : c.temp,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.title, this.sub, this.value, this.unit, this.color);
  final String title, sub, value, unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Container(
      padding: EdgeInsets.all(6 * sc),
      decoration: c.panel(color, radius: 8 * sc),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Caps(title, color: color, size: 9),
          if (sub.isNotEmpty) Caps(sub, size: 8),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: Tokens.mono(size: 15 * sc, color: c.text, weight: FontWeight.w700),
            ),
          ),
          Caps(unit, size: 8),
        ],
      ),
    );
  }
}

class _Cluster extends StatelessWidget {
  const _Cluster({required this.index, required this.cores, required this.tok, required this.selected});
  final int index, cores;
  final double tok;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Container(
      padding: EdgeInsets.all(4 * sc),
      decoration: c.panel(selected ? c.selected : c.cluster, radius: 8 * sc),
      child: Column(
        children: [
          Text(
            'C${index + 1} $cores',
            style: Tokens.mono(size: 10 * sc, color: selected ? c.selected : c.text),
          ),
          SizedBox(height: 3 * sc),
          Expanded(
            child: Column(
              children: [
                for (var row = 7; row >= 0; row--)
                  Expanded(
                    child: Row(
                      children: [for (var col = 0; col < 2; col++) Expanded(child: _Core(on: row * 2 + col < cores))],
                    ),
                  ),
              ],
            ),
          ),
          Text(
            Fmt.compact(tok),
            style: Tokens.mono(size: 9 * sc, color: c.textDim),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, this.color);
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 1.5 * sc),
      child: Row(
        children: [
          Container(
            width: 6 * sc,
            height: 6 * sc,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          SizedBox(width: 6 * sc),
          Expanded(child: Caps(label, size: 9)),
          Text(
            value,
            style: Tokens.mono(size: 11 * sc, color: color),
          ),
        ],
      ),
    );
  }
}

class _Core extends StatelessWidget {
  const _Core({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    return Container(
      margin: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        color: on ? c.coreFill : Colors.transparent,
        border: Border.all(color: on ? c.coreBorder : c.divider),
        borderRadius: BorderRadius.circular(Tokens.rCore),
      ),
    );
  }
}
