// Stress Test scenarios and saved progress (CLAUDE.md 6.17). Pure Dart.

import '../balance.dart';
import 'chip_state.dart';
import 'cluster_state.dart';
import 'upgrade.dart';

enum StressDifficulty { easy, normal, hard }

extension StressDifficultyLabel on StressDifficulty {
  String get label => const ['MUDAH', 'NORMAL', 'SULIT'][index];
}

/// What has to happen for a win.
enum StressTargetKind {
  /// Serve at least [StressTarget.value] req/s (held for a few seconds).
  serveReq,

  /// Serve at least [StressTarget.value] tok/s (held for a few seconds).
  serveTok,

  /// At the end of the time, less than [StressTarget.value] (fraction) of all requests rejected.
  rejectBelow,
}

class StressTarget {
  const StressTarget(this.kind, this.value, {this.noThrottle = false});

  factory StressTarget.fromJson(Map<String, dynamic> j) => StressTarget(
        StressTargetKind.values.byName(j['kind'] as String),
        (j['value'] as num).toDouble(),
        noThrottle: j['noThrottle'] as bool? ?? false,
      );

  final StressTargetKind kind;
  final double value;

  /// Lose as soon as the chip throttles.
  final bool noThrottle;
}

/// Demand that steps up over time: × [mult] every [every] seconds, at most [steps] times.
class StressSurge {
  const StressSurge(this.every, this.mult, this.steps);

  factory StressSurge.fromJson(Map<String, dynamic> j) =>
      StressSurge((j['every'] as num).toDouble(), (j['mult'] as num).toDouble(), (j['steps'] as num).toInt());

  final double every;
  final double mult;
  final int steps;

  double multAt(double seconds) {
    var m = 1.0;
    final n = (seconds / every).floor().clamp(0, steps);
    for (var i = 0; i < n; i++) {
      m *= mult;
    }
    return m;
  }
}

class StressScenario {
  const StressScenario({
    required this.id,
    required this.name,
    required this.difficulty,
    required this.desc,
    required this.hint,
    required this.node,
    required this.budget,
    required this.seconds,
    required this.rig,
    required this.locked,
    required this.target,
    this.surge,
  });

  factory StressScenario.fromJson(Map<String, dynamic> j) => StressScenario(
        id: j['id'] as String,
        name: j['name'] as String,
        difficulty: StressDifficulty.values.byName(j['difficulty'] as String),
        desc: j['desc'] as String,
        hint: j['hint'] as String? ?? '',
        node: NodeType.values.byName(j['node'] as String),
        budget: (j['budget'] as num).toDouble(),
        seconds: (j['seconds'] as num).toDouble(),
        rig: j['rig'] as Map<String, dynamic>,
        locked: {for (final l in (j['locked'] as List? ?? const [])) UpgradeId.values.byName(l as String)},
        target: StressTarget.fromJson(j['target'] as Map<String, dynamic>),
        surge: j['surge'] == null ? null : StressSurge.fromJson(j['surge'] as Map<String, dynamic>),
      );

  final String id;
  final String name;
  final StressDifficulty difficulty;
  final String desc;
  final String hint;
  final NodeType node;

  /// Sandbox money; income does not add to it.
  final double budget;

  /// Real seconds the run lasts (the sim runs faster, see Balance.stressSimSpeed).
  final double seconds;
  final Map<String, dynamic> rig;
  final Set<UpgradeId> locked;
  final StressTarget target;
  final StressSurge? surge;

  /// Users at the start (req/s).
  double get demand => (rig['demand'] as num? ?? 0).toDouble();

  /// The chip as the scenario starts.
  ChipState buildChip() {
    int lv(String k) => (rig[k] as num? ?? 0).toInt();
    return ChipState(
      node: node,
      unlocked: true,
      clusters: [
        for (final c in (rig['clusters'] as List? ?? const [{}]))
          ClusterState(
            cores: ((c as Map)['cores'] as num? ?? Balance.startCores).toInt(),
            clockLv: (c['clockLv'] as num? ?? 0).toInt(),
            hbmLv: (c['hbmLv'] as num? ?? 0).toInt(),
          ),
      ],
      uplinkLv: lv('uplinkLv'),
      queueLv: lv('queueLv'),
      fanLv: lv('fanLv'),
      radiatorLv: lv('radiatorLv'),
      psuLv: lv('psuLv'),
      contractIndex: lv('contracts'),
    );
  }
}

/// Saved Stress Test progress (part of GameState).
class StressState {
  StressState({Map<String, int>? best, Map<String, int>? rewardDay, Set<String>? pGiven})
      : best = best ?? {},
        rewardDay = rewardDay ?? {},
        pGiven = pGiven ?? {};

  /// Best stars per scenario (a scenario with >0 stays playable).
  final Map<String, int> best;

  /// Day (yyyymmdd) the gem reward was last paid per scenario.
  final Map<String, int> rewardDay;

  /// Hard scenarios whose 3-star Parameter was already paid.
  final Set<String> pGiven;

  StressState copy() => StressState(best: Map.of(best), rewardDay: Map.of(rewardDay), pGiven: Set.of(pGiven));

  Map<String, dynamic> toJson() => {'best': best, 'rewardDay': rewardDay, 'pGiven': pGiven.toList()};

  static StressState fromJson(Map<String, dynamic> j) {
    Map<String, int> ints(String k) => {
          for (final e in (j[k] as Map<String, dynamic>? ?? const {}).entries) e.key: (e.value as num).toInt(),
        };
    return StressState(
      best: ints('best'),
      rewardDay: ints('rewardDay'),
      pGiven: {for (final p in (j['pGiven'] as List? ?? const [])) p as String},
    );
  }
}
