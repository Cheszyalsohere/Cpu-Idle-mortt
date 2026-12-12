// What the Board and Jobs screens show about the next chip (CLAUDE.md 6.8). Pure Dart.

import '../balance.dart';
import '../models/game_state.dart';
import '../sim/perks.dart';
import 'actions.dart';
import 'prestige.dart';

enum SocketState { built, building, next, locked }

class BuildStatus {
  const BuildStatus({
    required this.chip,
    required this.node,
    required this.jobsDone,
    required this.jobsOk,
    required this.incomePerMin,
    required this.targetPerMin,
    required this.price,
    required this.buildSeconds,
    required this.cash,
    this.remainingSeconds,
  });

  /// Index of the chip being built or next to build.
  final int chip;
  final NodeType node;

  /// Jobs finished on the chip before it (prerequisite 1).
  final int jobsDone;
  final bool jobsOk;

  /// Total income of all chips vs the target (prerequisite 2).
  final double incomePerMin;
  final double targetPerMin;

  /// Socket price and build time after the buildTime perk (prerequisite 3).
  final double price;
  final double buildSeconds;
  final double cash;

  /// Set while this chip is building.
  final double? remainingSeconds;

  bool get building => remainingSeconds != null;
  bool get incomeOk => incomePerMin >= targetPerMin;
  bool get cashOk => cash >= price;
  bool get canBuild => !building && jobsOk && incomeOk && cashOk;
  double get incomeFrac => targetPerMin <= 0 ? 1 : (incomePerMin / targetPerMin).clamp(0.0, 1.0);
  double get buildFrac =>
      remainingSeconds == null || buildSeconds <= 0 ? 0 : (1 - remainingSeconds! / buildSeconds).clamp(0.0, 1.0);

  /// Null when every chip is built.
  static BuildStatus? of(GameState s, double incomePerMin) {
    final b = s.building;
    final idx = b?.chip ?? Actions.nextChip(s);
    if (idx == null || idx == 0) return null;
    final prev = s.chips[idx - 1];
    final spec = s.chips[idx].spec;
    return BuildStatus(
      chip: idx,
      node: s.chips[idx].node,
      jobsDone: prev.contractIndex.clamp(0, Balance.jobsPerChip),
      jobsOk: prev.jobsDone,
      incomePerMin: incomePerMin,
      targetPerMin: spec.unlockIncomePerMin,
      price: spec.socketPrice,
      buildSeconds: spec.buildSeconds * JobPerks.of(s).buildTimeMult * Prestige.buildTimeMult(s),
      cash: s.cash,
      remainingSeconds: b?.remainingSeconds,
    );
  }

  static SocketState socket(GameState s, int i) {
    if (s.chips[i].unlocked) return SocketState.built;
    if (s.building?.chip == i) return SocketState.building;
    if (s.building == null && Actions.nextChip(s) == i) return SocketState.next;
    return SocketState.locked;
  }
}
