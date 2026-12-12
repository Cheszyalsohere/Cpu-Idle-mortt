import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game/rig_frame.dart';
import '../../game/rig_game.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import '../../core/models/upgrade.dart';
import '../nav.dart';
import 'kamus_sheet.dart';
import 'rig_modals.dart';

/// Hosts the Flame rig inside the Rig screen and feeds it each tick.
class RigView extends ConsumerStatefulWidget {
  const RigView({super.key});

  @override
  ConsumerState<RigView> createState() => _RigViewState();
}

class _RigViewState extends ConsumerState<RigView> {
  late final RigGame _game = RigGame(onTap: _onTap);

  void _onTap(RigTap t) {
    switch (t) {
      case ClusterTap(:final index):
        // First tap selects; tapping the selected cluster again explains it.
        if (index == ref.read(gameProvider).s.chips[ref.read(gameProvider).s.activeChip].selectedCluster) {
          showKamusSheet(context, ref, 'cluster');
        } else {
          ref.read(gameProvider.notifier).selectCluster(index);
        }
      case SocketTap(:final npu):
        ref.read(upgradeFocusProvider.notifier).state = npu ? UpgradeId.npu : UpgradeId.clusterSlot;
      case KamusTap(:final entryId):
        showKamusSheet(context, ref, entryId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(gameProvider);
    final c = context.rig;
    final sc = context.sc;
    _game
      ..frame = RigFrame.of(v)
      ..colors = c;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12 * sc, vertical: 4 * sc),
      decoration: BoxDecoration(
        color: c.rigPanelBg,
        borderRadius: BorderRadius.circular(Tokens.rPanel),
        border: Border.all(color: c.rigBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(child: GameWidget(game: _game)),
          Positioned(top: 18 * sc, right: 78 * sc, child: const BugIcon()),
        ],
      ),
    );
  }
}
