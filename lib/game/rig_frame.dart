import '../core/sim/daylight.dart';
import '../core/sim/pipeline.dart';
import '../core/balance.dart';
import '../core/economy/costs.dart';
import '../core/models/chip_state.dart';
import '../core/models/game_state.dart';
import '../core/models/research.dart';
import '../core/models/upgrade.dart';
import '../state/game_controller.dart';

/// One cluster as drawn in the rig.
class ClusterFrame {
  const ClusterFrame({required this.cores, required this.tok, required this.memoryBound, this.hbmShare = 0});
  final int cores;
  final double tok;
  final bool memoryBound;
  final double hbmShare;
}

/// Data Hall building power and chiller (6.18), for the rig's POWER and CHILLER panels.
class HallFrame {
  const HallFrame({
    required this.gridW,
    required this.solarW,
    required this.solarPeakW,
    required this.batteryW,
    required this.batteryFrac,
    required this.charging,
    required this.hour,
    required this.outsideTemp,
    required this.chillerW,
  });

  final double gridW, solarW, solarPeakW, batteryW, batteryFrac;
  final bool charging;
  final double hour, outsideTemp, chillerW;
  bool get day => hour >= 6 && hour < 18;
}

/// Everything the Flame rig draws, taken from one GameView tick. Immutable.
class RigFrame {
  const RigFrame({
    required this.clusters,
    this.unitPrefix = 'C',
    this.maxClusters = 4,
    this.maxCores = 16,
    this.switchTok,
    this.netUsed = 0,
    this.nicLoads = const [],
    this.vramPool,
    this.hall,
    required this.selected,
    required this.nextClusterPrice,
    required this.clockGHz,
    required this.hbmTok,
    required this.watts,
    required this.psuCap,
    required this.temp,
    required this.tempLimit,
    required this.throttled,
    required this.coolingBoost,
    required this.fanCount,
    required this.coolingLabel,
    required this.tokPerReq,
    required this.demand,
    this.uplinkCap = 0,
    required this.admitted,
    required this.rejected,
    required this.queueFill,
    required this.queueCap,
    required this.serviceReq,
    required this.servedTok,
    required this.bufferLoad,
    this.npuLv = 0,
    this.npuBusy = 0,
    this.npuPrice,
  });

  final List<ClusterFrame> clusters;

  /// Letter before cluster numbers (C1, G1, ...).
  final String unitPrefix;

  /// Column count and cells per column (6 servers × 8 GPUs in a rack).
  final int maxClusters;
  final int maxCores;

  /// Rack network: switch capacity (null off a rack), cross-server tok/s now, per-server NIC load 0..1.
  final double? switchTok;
  final double netUsed;
  final List<double> nicLoads;

  /// Shared VRAM pool (GPU Board); null = per-cluster HBM.
  final double? vramPool;

  /// Data Hall power sources + chiller; null elsewhere.
  final HallFrame? hall;

  /// Each cluster's share of the VRAM pool, 0..1.
  List<double> get vramShares {
    final total = clusters.fold(0.0, (a, c) => a + c.hbmShare);
    return [for (final c in clusters) total <= 0 ? 1 / clusters.length : c.hbmShare / total];
  }
  final int selected;

  /// Price of the next cluster slot, null when 4/4.
  final double? nextClusterPrice;
  final double clockGHz;
  final double hbmTok;
  final double watts;
  final double psuCap;
  final double temp;
  final double tempLimit;
  final bool throttled;
  final bool coolingBoost;
  final int fanCount;
  final String coolingLabel;
  final int tokPerReq;
  final double demand;

  /// Requests/s the uplink gate lets in.
  final double uplinkCap;
  final double admitted;
  final double rejected;
  final double queueFill;
  final int queueCap;
  final double serviceReq;
  final double servedTok;

  /// Token demand ÷ token capacity (≥1 means cluster buffers are full).
  final double bufferLoad;

  /// NPU level (0 = not bought yet), busy fraction, and its next price (6.10).
  final int npuLv;
  final double npuBusy;
  final double? npuPrice;
  bool get hasNpuColumn => npuPrice != null || npuLv > 0;

  double get psuLoad => psuCap <= 0 ? 0 : watts / psuCap;
  bool get buffersFull => bufferLoad >= 1;

  /// Seconds until the queue drains (0 if empty or growing).
  double get queueDrainSeconds {
    final net = serviceReq - admitted;
    if (queueFill <= 0 || net <= 0) return 0;
    return queueFill / net;
  }

  static const empty = RigFrame(
    clusters: [ClusterFrame(cores: 2, tok: 12, memoryBound: false)],
    selected: 0,
    nextClusterPrice: null,
    clockGHz: 1,
    hbmTok: 60,
    watts: 0,
    psuCap: 1000,
    temp: 30,
    tempLimit: 83,
    throttled: false,
    coolingBoost: false,
    fanCount: 2,
    coolingLabel: 'AIR',
    tokPerReq: 7,
    demand: 0,
    admitted: 0,
    rejected: 0,
    queueFill: 0,
    queueCap: 8,
    serviceReq: 0,
    servedTok: 0,
    bufferLoad: 0,
  );

  static String coolingLabelFor(ResearchState r) {
    final lv = r.level(ResearchId.heatsinkDesign);
    if (lv >= 30) return 'IMMERSION';
    if (lv >= 10) return 'LIQUID';
    return 'AIR';
  }

  static List<double> _nicLoads(ChipState chip, ChipCapacity cap, double served) {
    final total = cap.rawComputeTok;
    return [
      for (var i = 0; i < chip.clusters.length; i++)
        total <= 0
            ? 0
            : (served * Balance.crossShare * cap.clusters[i].computeTok / total / Pipeline.nicTok(chip.clusters[i]))
                .clamp(0.0, 1.0),
    ];
  }

  static HallFrame _hall(ChipState chip, ChipCapacity cap, GameState s) {
    final batCap = cap.batteryCapWs;
    return HallFrame(
      gridW: cap.gridW,
      solarW: cap.solarW,
      solarPeakW: Pipeline.solarPeakW(chip),
      batteryW: cap.batteryW,
      batteryFrac: batCap <= 0 ? 0 : (chip.batteryWs / batCap).clamp(0.0, 1.0),
      charging: cap.gridW + cap.solarW > cap.watts && cap.solarW > 0,
      hour: Daylight.hour(s.clockMs),
      outsideTemp: cap.outsideTemp ?? 25,
      chillerW: cap.coolingCap,
    );
  }

  static RigFrame of(GameView v) {
    final a = v.active;
    if (a == null) return empty;
    final chip = v.s.chips[v.s.activeChip];
    final cap = a.capacity;
    final sel = chip.selectedCluster.clamp(0, cap.clusters.length - 1);
    final needTok = a.admitted * cap.tokPerReq;
    return RigFrame(
      clusters: [
        for (var i = 0; i < chip.clusters.length; i++)
          ClusterFrame(
            cores: chip.clusters[i].cores,
            tok: cap.clusters[i].tok,
            memoryBound: cap.clusters[i].memoryBound,
            hbmShare: cap.clusters[i].hbmTok,
          ),
      ],
      selected: sel,
      unitPrefix: chip.node.unitPrefix,
      maxClusters: chip.spec.maxClusters,
      maxCores: chip.spec.maxCores,
      switchTok: chip.node.hasNetwork ? Pipeline.switchTok(chip) : null,
      netUsed: chip.node.hasNetwork ? a.servedTok * Balance.crossShare : 0,
      nicLoads: chip.node.hasNetwork ? _nicLoads(chip, cap, a.servedTok) : const [],
      vramPool: chip.node.sharedVram ? Pipeline.vramTok(chip, v.s) : null,
      hall: chip.node.isHall ? _hall(chip, cap, v.s) : null,
      nextClusterPrice: chip.clusters.length >= chip.spec.maxClusters
          ? null
          : Costs.upgradeCost(chip, UpgradeId.clusterSlot, v.s.research),
      clockGHz: cap.clusters[sel].clockGHz,
      hbmTok: cap.clusters[sel].hbmTok,
      watts: cap.watts,
      psuCap: cap.psuCap,
      temp: cap.temp,
      tempLimit: cap.tempLimit,
      throttled: a.throttled,
      coolingBoost: v.s.boostActive(BoostType.cooling),
      fanCount: cap.fanCount,
      coolingLabel: coolingLabelFor(v.s.research),
      tokPerReq: cap.tokPerReq,
      demand: cap.demand,
      uplinkCap: cap.uplinkCap,
      admitted: a.admitted,
      rejected: a.rejected,
      queueFill: a.queueFill,
      queueCap: a.queueCap,
      serviceReq: cap.serviceReq,
      servedTok: a.servedTok,
      bufferLoad: cap.serviceTok <= 0 ? 1 : needTok / cap.serviceTok,
      npuLv: chip.npuLv,
      npuBusy: a.npuBusy,
      npuPrice: Costs.isAvailable(chip, UpgradeId.npu) && chip.npuLv == 0
          ? Costs.upgradeCost(chip, UpgradeId.npu, v.s.research)
          : null,
    );
  }
}
