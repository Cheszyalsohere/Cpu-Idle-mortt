import '../balance.dart';
import 'cluster_state.dart';

/// One chip (node) on the board. Each chip runs its own pipeline.
class ChipState {
  ChipState({
    required this.node,
    this.unlocked = false,
    List<ClusterState>? clusters,
    this.selectedCluster = 0,
    this.uplinkLv = 0,
    this.queueLv = 0,
    this.fanLv = 0,
    this.radiatorLv = 0,
    this.psuLv = 0,
    this.npuLv = 0,
    this.vramLv = 0,
    this.switchLv = 0,
    this.chillerLv = 0,
    this.solarLv = 0,
    this.batteryLv = 0,
    this.batteryWs = 0,
    this.contractIndex = 0,
    this.contractProgress = 0,
    List<int?>? jobChoices,
    this.queueFill = 0,
    this.throttled = false,
  })  : clusters = clusters ?? [ClusterState()],
        jobChoices = jobChoices ?? List<int?>.filled(Balance.jobsPerChip, null);

  final NodeType node;
  bool unlocked;
  final List<ClusterState> clusters;
  int selectedCluster;

  int uplinkLv, queueLv, fanLv, radiatorLv, psuLv;

  /// 0 = no NPU installed.
  int npuLv;

  /// Shared VRAM pool level (GPU Board only).
  int vramLv;

  /// Top-of-rack switch level (Server Rack only).
  int switchLv;

  /// Data Hall: chiller, solar and battery levels, and the battery charge in W·s.
  int chillerLv;
  int solarLv;
  int batteryLv;
  double batteryWs;

  /// 0..9 = active job step, 10 = all jobs done.
  int contractIndex;

  /// Requests served toward the active job.
  double contractProgress;

  /// Choice per step (0 = left, 1 = right); null = not chosen (only matters on choice steps).
  final List<int?> jobChoices;

  /// Requests waiting in the queue (continuous).
  double queueFill;

  /// Thermal throttle hysteresis state.
  bool throttled;

  /// Chip temperature now (°C). Moves toward the heat balance slowly (thermal mass). Not saved: snaps on load.
  double? tempNow;

  /// Extra demand factor (Stress Test surges only; not saved).
  double demandMult = 1;

  /// Stress Test sandbox: users fixed at this req/s (× demandMult) instead of following the rig. Not saved.
  double? fixedDemand;

  NodeSpec get spec => Balance.spec(node);
  int get clusterSlotLv => clusters.length - 1;
  bool get jobsDone => contractIndex >= Balance.jobsPerChip;
  ClusterState get selected => clusters[selectedCluster.clamp(0, clusters.length - 1)];

  ChipState copy() => ChipState(
        node: node,
        unlocked: unlocked,
        clusters: [for (final c in clusters) c.copy()],
        selectedCluster: selectedCluster,
        uplinkLv: uplinkLv,
        queueLv: queueLv,
        fanLv: fanLv,
        radiatorLv: radiatorLv,
        psuLv: psuLv,
        npuLv: npuLv,
        vramLv: vramLv,
        switchLv: switchLv,
        chillerLv: chillerLv,
        solarLv: solarLv,
        batteryLv: batteryLv,
        batteryWs: batteryWs,
        contractIndex: contractIndex,
        contractProgress: contractProgress,
        jobChoices: List.of(jobChoices),
        queueFill: queueFill,
        throttled: throttled,
      );

  Map<String, dynamic> toJson() => {
        'node': node.name,
        'unlocked': unlocked,
        'clusters': [for (final c in clusters) c.toJson()],
        'selectedCluster': selectedCluster,
        'uplinkLv': uplinkLv,
        'queueLv': queueLv,
        'fanLv': fanLv,
        'radiatorLv': radiatorLv,
        'psuLv': psuLv,
        'npuLv': npuLv,
        'vramLv': vramLv,
        'switchLv': switchLv,
        'chillerLv': chillerLv,
        'solarLv': solarLv,
        'batteryLv': batteryLv,
        'batteryWs': batteryWs,
        'contractIndex': contractIndex,
        'contractProgress': contractProgress,
        'jobChoices': jobChoices,
        'queueFill': queueFill,
        'throttled': throttled,
      };

  static ChipState fromJson(Map<String, dynamic> j) {
    int i(String k) => (j[k] as num? ?? 0).toInt();
    final choices = (j['jobChoices'] as List<dynamic>?)?.map((e) => (e as num?)?.toInt()).toList();
    return ChipState(
      node: NodeType.values.byName(j['node'] as String),
      unlocked: j['unlocked'] as bool? ?? false,
      clusters: [
        for (final c in (j['clusters'] as List<dynamic>? ?? const [])) ClusterState.fromJson(c as Map<String, dynamic>),
      ],
      selectedCluster: i('selectedCluster'),
      uplinkLv: i('uplinkLv'),
      queueLv: i('queueLv'),
      fanLv: i('fanLv') + i('radiatorLv'),
      radiatorLv: 0, // Radiator is gone: its levels moved to Fan
      psuLv: i('psuLv'),
      npuLv: i('npuLv'),
      vramLv: i('vramLv'),
      switchLv: i('switchLv'),
      chillerLv: i('chillerLv'),
      solarLv: i('solarLv'),
      batteryLv: i('batteryLv'),
      batteryWs: (j['batteryWs'] as num? ?? 0).toDouble(),
      contractIndex: i('contractIndex'),
      contractProgress: (j['contractProgress'] as num? ?? 0).toDouble(),
      jobChoices: (choices != null && choices.length == Balance.jobsPerChip) ? choices : null,
      queueFill: (j['queueFill'] as num? ?? 0).toDouble(),
      throttled: j['throttled'] as bool? ?? false,
    );
  }
}
