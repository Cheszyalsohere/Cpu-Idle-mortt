import 'package:silicon_rise/core/models/cluster_state.dart';
import 'package:silicon_rise/core/models/game_state.dart';

/// A mid-game 7nm rig: 2 clusters, decent levels, jobs partly done.
GameState midGame7nm() {
  final s = GameState.newGame();
  final c = s.chips[0];
  c.clusters
    ..clear()
    ..addAll([
      ClusterState(cores: 10, clockLv: 6, hbmLv: 4),
      ClusterState(cores: 8, clockLv: 4, hbmLv: 3),
    ]);
  c
    ..uplinkLv = 8
    ..queueLv = 2
    ..fanLv = 2
    ..psuLv = 3
    ..contractIndex = 2
    ..jobChoices[2] = 0
    ..jobChoices[4] = 1;
  s.cash = 5000;
  return s;
}
