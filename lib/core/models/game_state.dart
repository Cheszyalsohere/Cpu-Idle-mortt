import '../balance.dart';
import 'chip_state.dart';
import 'cluster_state.dart';
import 'collection.dart';
import 'prestige.dart';
import 'stress.dart';
import 'research.dart';

enum BoostType { income, jobs, cooling }

/// A chip being built (CLAUDE.md 6.8).
class BuildState {
  BuildState(this.chip, this.remainingSeconds);
  final int chip;
  double remainingSeconds;

  Map<String, dynamic> toJson() => {'chip': chip, 'remaining': remainingSeconds};
  static BuildState fromJson(Map<String, dynamic> j) =>
      BuildState((j['chip'] as num).toInt(), (j['remaining'] as num).toDouble());
}

/// Root game state. Timers are stored as remaining seconds so that one
/// simulation step advances everything, online and offline alike.
class GameState {
  GameState({
    this.cash = Balance.startCash,
    this.lifetimeEarned = 0,
    this.gems = 0,
    required this.chips,
    this.activeChip = 0,
    Map<BoostType, double>? boostRemaining,
    ResearchState? research,
    CollectionState? collection,
    PrestigeState? prestige,
    StressState? stress,
    this.building,
    this.bestMinuteTok = 0,
    this.bestMinuteChip = 0,
    this.bestMinuteAtMs = 0,
    this.goalIndex = 0,
    this.goalProgress = 0,
    this.pendingOffline = 0,
    this.pendingOfflineSeconds = 0,
    this.pendingOfflineTokens = 0,
    this.lastSeenMs = 0,
    this.unlimitedLeft = 0,
    this.unlimitedStash = 0,
    this.unlimitedLifeStart = 0,
    double? clockMs,
    this.saveVersion = currentSaveVersion,
  }) : boostRemaining = boostRemaining ?? {},
       research = research ?? ResearchState(),
       collection = collection ?? CollectionState(),
       prestige = prestige ?? PrestigeState(),
       stress = stress ?? StressState(),
       clockMs = clockMs ?? lastSeenMs.toDouble();

  static const currentSaveVersion = 1;

  factory GameState.newGame({int nowMs = 0}) => GameState(
    chips: [
      for (final n in NodeType.values) ChipState(node: n, unlocked: n == NodeType.n7, clusters: [ClusterState()]),
    ],
    lastSeenMs: nowMs,
    clockMs: nowMs.toDouble(),
  );

  double cash;
  double lifetimeEarned;
  int gems;
  final List<ChipState> chips;
  int activeChip;
  final Map<BoostType, double> boostRemaining;
  final ResearchState research;
  final CollectionState collection;
  final PrestigeState prestige;
  final StressState stress;
  BuildState? building;

  /// Best tokens served in one minute (Bench, 6.13).
  double bestMinuteTok;

  /// Chip that served the most tokens in the best minute, and when (ms since epoch).
  int bestMinuteChip;
  int bestMinuteAtMs;

  /// Current goal and its counter (CLAUDE.md 4, "Goal").
  int goalIndex;
  double goalProgress;

  /// Offline earnings waiting for the Welcome back claim.
  double pendingOffline;

  /// Seconds away that [pendingOffline] covers (for the Welcome back sheet).
  double pendingOfflineSeconds;

  /// Tokens served during the unclaimed offline time (shown in Welcome back).
  double pendingOfflineTokens;

  int lastSeenMs;

  /// Simulated wall clock (ms since epoch). Advances by dt in every Simulator.step, so the
  /// Data Hall's sun and outside temperature follow the right hour online and offline.
  double clockMs;
  int saveVersion;

  /// Unlimited money (Toko): seconds left, real cash parked while it runs, and
  /// lifetimeEarned when it started (income earned meanwhile is kept).
  double unlimitedLeft;
  double unlimitedStash;
  double unlimitedLifeStart;

  bool get unlimitedActive => unlimitedLeft > 0;

  bool boostActive(BoostType t) => (boostRemaining[t] ?? 0) > 0;

  /// Money that counts as earned (lifetime and this run, for model release P).
  void earn(double v) {
    lifetimeEarned += v;
    prestige.runEarned += v;
  }

  GameState copy() => GameState(
    cash: cash,
    lifetimeEarned: lifetimeEarned,
    gems: gems,
    chips: [for (final c in chips) c.copy()],
    activeChip: activeChip,
    boostRemaining: Map.of(boostRemaining),
    research: research.copy(),
    collection: collection.copy(),
    prestige: prestige.copy(),
    stress: stress.copy(),
    building: building == null ? null : BuildState(building!.chip, building!.remainingSeconds),
    bestMinuteTok: bestMinuteTok,
    bestMinuteChip: bestMinuteChip,
    bestMinuteAtMs: bestMinuteAtMs,
    goalIndex: goalIndex,
    goalProgress: goalProgress,
    pendingOffline: pendingOffline,
    pendingOfflineSeconds: pendingOfflineSeconds,
    pendingOfflineTokens: pendingOfflineTokens,
    lastSeenMs: lastSeenMs,
    unlimitedLeft: unlimitedLeft,
    unlimitedStash: unlimitedStash,
    unlimitedLifeStart: unlimitedLifeStart,
    clockMs: clockMs,
    saveVersion: saveVersion,
  );

  Map<String, dynamic> toJson() => {
    'saveVersion': saveVersion,
    'cash': cash,
    'lifetimeEarned': lifetimeEarned,
    'gems': gems,
    'chips': [for (final c in chips) c.toJson()],
    'activeChip': activeChip,
    'boostRemaining': {for (final e in boostRemaining.entries) e.key.name: e.value},
    'research': research.toJson(),
    'collection': collection.toJson(),
    'prestige': prestige.toJson(),
    'stress': stress.toJson(),
    'building': building?.toJson(),
    'bestMinuteTok': bestMinuteTok,
    'bestMinuteChip': bestMinuteChip,
    'bestMinuteAtMs': bestMinuteAtMs,
    'goalIndex': goalIndex,
    'goalProgress': goalProgress,
    'pendingOffline': pendingOffline,
    'pendingOfflineSeconds': pendingOfflineSeconds,
    'pendingOfflineTokens': pendingOfflineTokens,
    'lastSeenMs': lastSeenMs,
    'clockMs': clockMs,
    'unlimitedLeft': unlimitedLeft,
    'unlimitedStash': unlimitedStash,
    'unlimitedLifeStart': unlimitedLifeStart,
  };

  /// Parses a save of any known version (migrating first).
  static GameState fromJson(Map<String, dynamic> raw) {
    final j = migrateSave(raw);
    double d(String k, [double def = 0]) => (j[k] as num? ?? def).toDouble();
    final chips = [for (final c in (j['chips'] as List<dynamic>)) ChipState.fromJson(c as Map<String, dynamic>)];
    final boosts = j['boostRemaining'] as Map<String, dynamic>? ?? const {};
    return GameState(
      cash: d('cash', Balance.startCash),
      lifetimeEarned: d('lifetimeEarned'),
      gems: (j['gems'] as num? ?? 0).toInt(),
      chips: chips,
      activeChip: (j['activeChip'] as num? ?? 0).toInt().clamp(0, chips.length - 1),
      boostRemaining: {
        for (final e in boosts.entries)
          if (BoostType.values.any((b) => b.name == e.key)) BoostType.values.byName(e.key): (e.value as num).toDouble(),
      },
      research: ResearchState.fromJson(j['research'] as Map<String, dynamic>? ?? const {}),
      collection: CollectionState.fromJson(j['collection'] as Map<String, dynamic>? ?? const {}),
      prestige: PrestigeState.fromJson(j['prestige'] as Map<String, dynamic>? ?? const {}),
      stress: StressState.fromJson(j['stress'] as Map<String, dynamic>? ?? const {}),
      building: j['building'] == null ? null : BuildState.fromJson(j['building'] as Map<String, dynamic>),
      bestMinuteTok: d('bestMinuteTok'),
      bestMinuteChip: d('bestMinuteChip').toInt(),
      bestMinuteAtMs: d('bestMinuteAtMs').toInt(),
      goalIndex: d('goalIndex').toInt(),
      goalProgress: d('goalProgress'),
      pendingOffline: d('pendingOffline'),
      pendingOfflineSeconds: d('pendingOfflineSeconds'),
      pendingOfflineTokens: d('pendingOfflineTokens'),
      lastSeenMs: (j['lastSeenMs'] as num? ?? 0).toInt(),
      unlimitedLeft: d('unlimitedLeft'),
      unlimitedStash: d('unlimitedStash'),
      unlimitedLifeStart: d('unlimitedLifeStart'),
      clockMs: (j['clockMs'] as num? ?? j['lastSeenMs'] as num? ?? 0).toDouble(),
      saveVersion: GameState.currentSaveVersion,
    );
  }
}

/// Upgrades an old save map to [GameState.currentSaveVersion].
///
/// Version 0 (pre-release prototype): chips had a single `cores` field instead
/// of `clusters`, no research, no boosts, and `lastSeen` was an ISO string.
Map<String, dynamic> migrateSave(Map<String, dynamic> raw) {
  final j = Map<String, dynamic>.of(raw);
  var v = (j['saveVersion'] as num? ?? 0).toInt();

  if (v == 0) {
    final chips = <Map<String, dynamic>>[];
    for (final c in (j['chips'] as List<dynamic>? ?? const [])) {
      final m = Map<String, dynamic>.of(c as Map<String, dynamic>);
      if (!m.containsKey('clusters')) {
        m['clusters'] = [
          {'cores': (m.remove('cores') as num? ?? Balance.startCores).toInt(), 'clockLv': 0, 'hbmLv': 0},
        ];
      }
      chips.add(m);
    }
    // Make sure all 4 nodes exist.
    for (final n in NodeType.values) {
      if (!chips.any((c) => c['node'] == n.name)) {
        chips.add(ChipState(node: n, unlocked: n == NodeType.n7).toJson());
      }
    }
    chips.sort(
      (a, b) => NodeType.values.byName(a['node'] as String).index - NodeType.values.byName(b['node'] as String).index,
    );
    j['chips'] = chips;
    final lastSeen = j.remove('lastSeen');
    if (lastSeen is String) {
      j['lastSeenMs'] = DateTime.tryParse(lastSeen)?.millisecondsSinceEpoch ?? 0;
    }
    j['research'] ??= ResearchState().toJson();
    j['boostRemaining'] ??= <String, dynamic>{};
    v = 1;
  }

  // Nodes added later (e.g. GPU Board in M14) are appended locked.
  final chips = [for (final c in (j['chips'] as List<dynamic>? ?? const [])) Map<String, dynamic>.of(c as Map<String, dynamic>)];
  for (final n in NodeType.values) {
    if (!chips.any((c) => c['node'] == n.name)) {
      chips.add(ChipState(node: n, unlocked: n == NodeType.n7).toJson());
    }
  }
  chips.sort(
    (a, b) => NodeType.values.byName(a['node'] as String).index - NodeType.values.byName(b['node'] as String).index,
  );
  j['chips'] = chips;

  j['saveVersion'] = v;
  return j;
}
