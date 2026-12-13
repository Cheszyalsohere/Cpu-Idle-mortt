// Capacity of each pipeline stage for one chip (CLAUDE.md 6.1, 6.4, 6.10). Pure Dart.

import 'dart:math' as math;

import '../balance.dart';
import 'daylight.dart';
import 'traffic.dart';
import '../models/chip_state.dart';
import '../models/cluster_state.dart';
import '../models/game_state.dart';
import '../economy/cards.dart';
import '../models/collection.dart';
import '../models/research.dart';

enum Bottleneck { none, ingress, compute, memory, power, thermal, network, npu }

class ClusterCapacity {
  const ClusterCapacity({required this.clockGHz, required this.computeTok, required this.hbmTok, required this.watts});
  final double clockGHz;
  final double computeTok;
  final double hbmTok;
  final double watts;
  double get tok => math.min(computeTok, hbmTok);
  bool get memoryBound => hbmTok < computeTok;
}

/// Static capacities of a chip for the current levels (no queue state).
class ChipCapacity {
  const ChipCapacity({
    required this.demand,
    required this.uplinkCap,
    required this.tokPerReq,
    required this.clusters,
    required this.watts,
    required this.psuCap,
    required this.powerFactor,
    required this.coolingCap,
    required this.fanCount,
    required this.temp,
    required this.targetTemp,
    required this.tempLimit,
    required this.thermalFactor,
    required this.clusterTokCap,
    required this.npuTok,
    required this.serviceTok,
    this.netTok = double.infinity,
    this.gridW = 0,
    this.solarW = 0,
    this.batteryW = 0,
    this.batteryCapWs = 0,
    this.outsideTemp,
  });

  final double demand;
  final double uplinkCap;
  final int tokPerReq;
  final List<ClusterCapacity> clusters;
  final double watts;
  final double psuCap;
  final double powerFactor;
  final double coolingCap;
  final int fanCount;
  /// Temperature now (lags [targetTemp]).
  final double temp;

  /// Where the temperature is heading with this load and cooling.
  final double targetTemp;
  final double tempLimit;
  final double thermalFactor;

  /// Tokens/s all clusters can process after power & thermal factors.
  final double clusterTokCap;

  /// NPU tokens/s (0 if no NPU).
  final double npuTok;

  /// Total tokens/s the chip can serve (clusters + NPU on the AI share, capped by the network).
  final double serviceTok;

  /// Tokens/s the rack network can carry (infinite off a Server Rack).
  final double netTok;

  /// Data Hall power sources right now (W): grid, solar, battery discharge available; battery size (W·s).
  final double gridW;
  final double solarW;
  final double batteryW;
  final double batteryCapWs;

  /// Data Hall outside air (°C); null elsewhere.
  final double? outsideTemp;

  double get admitted => math.min(demand, uplinkCap);
  double get serviceReq => serviceTok / tokPerReq;
  double get rawComputeTok => clusters.fold(0.0, (a, c) => a + c.computeTok);
  double get rawHbmTok => clusters.fold(0.0, (a, c) => a + c.hbmTok);
}

abstract final class Pipeline {
  static double clockGHz(ChipState c, int clockLv) => Balance.clockBaseGHz + c.spec.clockStep * clockLv;

  /// Users (req/s): follow the rig's own capacity [rigReq] × ratio, never below the node's base,
  /// times waves and bursts on the sim clock. Jobs no longer raise them.
  static double demandFor(ChipState c, double rigReq, double clockMs, int seed) {
    final fixed = c.fixedDemand;
    if (fixed != null) return fixed * c.demandMult;
    final mean = math.max(c.spec.baseDemand, rigReq * Balance.demandRatio);
    return mean * Traffic.mult(clockMs / 1000, seed) * c.demandMult;
  }

  static double uplinkCap(ChipState c, ResearchState r, [double crew = 1]) =>
      c.spec.uplinkBase *
      math.pow(Balance.uplinkGrowth, c.uplinkLv) *
      (1 + r.effect(ResearchId.admissionControl)) *
      crew;

  /// Queue slots grow with Uplink at the same rate as its req/s, so the two stay in step.
  static int queueCap(ChipState c) => (Balance.queueBase * math.pow(Balance.uplinkGrowth, c.uplinkLv)).round();

  static int fanCount(ChipState c) => math.min(Balance.baseFans + c.fanLv, Balance.maxFans);

  /// Fan cooling multiplier: +25% per fan up to 8, then ×1.10 per extra level (faster fans).
  static double fanMult(ChipState c) =>
      (1 + Balance.coolingPerFan * fanCount(c)) *
      math.pow(Balance.fanSpeedGrowth, math.max(0, Balance.baseFans + c.fanLv - Balance.maxFans));

  static double tempLimit(ChipState c) =>
      c.spec.tempLimit;

  static double npuTok(ChipState c) => c.npuLv <= 0 ? 0 : c.spec.npuBase * math.pow(Balance.npuGrowth, c.npuLv - 1);

  /// Total shared VRAM bandwidth of a GPU Board (tok/s).
  static double vramTok(ChipState c, GameState s) =>
      Balance.vramBase *
      math.pow(Balance.vramGrowth, c.vramLv) *
      (1 + s.research.effect(ResearchId.quantization)) *
      Cards.slotMult(s, s.chips.indexOf(c), CrewSlot.memory);

  /// Tokens/s a Server Rack's network can carry: min(Σ NIC, switch) / crossShare (6.18).
  static double netTok(ChipState c, GameState s) {
    if (!c.node.hasNetwork) return double.infinity;
    final crew = Cards.slotMult(s, s.chips.indexOf(c), CrewSlot.uplink);
    final nic = c.clusters.fold(0.0, (a, cl) => a + nicTok(cl)) * crew;
    return math.min(nic, switchTok(c) * crew) / Balance.crossShare;
  }

  static double nicTok(ClusterState cl) => Balance.nicBase * math.pow(Balance.nicGrowth, cl.nicLv);
  static double switchTok(ChipState c) => Balance.switchBase * math.pow(Balance.switchGrowth, c.switchLv);

  static double gridW(ChipState c) => c.spec.psuBase * math.pow(Balance.psuGrowth, c.psuLv);
  static double solarPeakW(ChipState c) => Balance.solarBaseW * math.pow(Balance.solarGrowth, c.solarLv);
  static double batteryCapWs(ChipState c) =>
      Balance.batteryBaseWh * 3600 * math.pow(Balance.batteryGrowth, c.batteryLv);
  static double chillerW(ChipState c) => c.spec.coolBase * math.pow(Balance.chillerGrowth, c.chillerLv);

  /// [dt] caps battery discharge to what the charge can supply over the step.
  static ChipCapacity capacity(ChipState c, GameState s, {required bool throttled, double dt = 1}) {
    final spec = c.spec;
    final r = s.research;
    final kernel = 1 + r.effect(ResearchId.kernelFusion);
    final quant = 1 + r.effect(ResearchId.quantization);
    final underVolt = (1 - r.effect(ResearchId.undervolting)).clamp(0.2, 1.0);
    // Crew placed in this chip's slots (6.15).
    final ci = s.chips.indexOf(c);
    double crew(CrewSlot slot) => Cards.slotMult(s, ci, slot);
    final crewCompute = crew(CrewSlot.cores) * crew(CrewSlot.clock);
    final crewHbm = crew(CrewSlot.memory);

    final clusters = <ClusterCapacity>[];
    var watts = 0.0;
    for (final cl in c.clusters) {
      final ghz = clockGHz(c, cl.clockLv);
      final w = cl.cores * spec.wPerCore * ghz * ghz * underVolt;
      clusters.add(
        ClusterCapacity(
          clockGHz: ghz,
          computeTok: cl.cores * ghz * spec.tokPerCoreGHz * kernel * crewCompute,
          hbmTok: spec.hbmBase * math.pow(Balance.hbmGrowth, cl.hbmLv) * quant * crewHbm,
          watts: w,
        ),
      );
      watts += w;
    }
    // GPU Board: one VRAM pool split by each GPU's compute share (6.18).
    if (spec.hbmBase <= 0 && c.node.sharedVram) {
      final pool = vramTok(c, s);
      final total = clusters.fold(0.0, (a, cl) => a + cl.computeTok);
      for (var k = 0; k < clusters.length; k++) {
        final cl = clusters[k];
        clusters[k] = ClusterCapacity(
          clockGHz: cl.clockGHz,
          computeTok: cl.computeTok,
          hbmTok: total <= 0 ? pool / clusters.length : pool * cl.computeTok / total,
          watts: cl.watts,
        );
      }
    }

    // Data Hall: power = grid + solar(hour) + battery; cooling = chiller derated by outside heat.
    final hall = c.node.isHall;
    final hour = hall ? Daylight.hour(s.clockMs) : 12.0;
    final grid = hall ? gridW(c) * crew(CrewSlot.power) : 0.0;
    final solar = hall ? solarPeakW(c) * Daylight.sun(hour) * crew(CrewSlot.power) : 0.0;
    final batCap = hall ? batteryCapWs(c) : 0.0;
    final batMax = batCap / (Balance.batteryHours * 3600);
    final battery = hall ? math.min(batMax, c.batteryWs / math.max(dt, 1)) : 0.0;
    final outside = hall ? Daylight.outsideTemp(hour) : null;
    final psuCap = hall
        ? grid + solar + battery
        : spec.psuBase * math.pow(Balance.psuGrowth, c.psuLv) * crew(CrewSlot.power);
    final powerFactor = watts <= psuCap ? 1.0 : psuCap / watts;
    final drawn = math.min(watts, psuCap);

    final fans = hall ? 0 : fanCount(c);
    final coolingCap = hall
        ? chillerW(c) *
            math.max(0.2, 1 - Balance.chillerPerDegree * (outside! - Balance.chillerRefTemp)) *
            (1 + r.effect(ResearchId.heatsinkDesign)) *
            crew(CrewSlot.cooling)
        : spec.coolBase *
            fanMult(c) *
            (1 + r.effect(ResearchId.heatsinkDesign)) *
            crew(CrewSlot.cooling);
    final targetTemp = Balance.tempBase + (drawn / coolingCap) * Balance.tempScale;
    final temp = c.tempNow ?? targetTemp;
    final coolingBoost = s.boostActive(BoostType.cooling);
    final thermalFactor = (throttled && !coolingBoost) ? Balance.throttleFactor : 1.0;

    final clusterTokCap = clusters.fold(0.0, (a, cl) => a + cl.tok) * powerFactor * thermalFactor;
    final npu = npuTok(c);
    // NPU only handles the AI share of tokens: T = min(C / (1 - a), C + npu).
    final computeServe =
        npu <= 0 ? clusterTokCap : math.min(clusterTokCap / (1 - Balance.aiShare), clusterTokCap + npu);
    final net = netTok(c, s);
    final serviceTok = math.min(computeServe, net);
    // Users scale with what the rig could serve at full power and cool (no brownout/throttle).
    final rawTok = clusters.fold(0.0, (a, cl) => a + cl.tok);
    final rawServe = math.min(npu <= 0 ? rawTok : math.min(rawTok / (1 - Balance.aiShare), rawTok + npu), net);
    final users = demandFor(c, rawServe / spec.tokPerReq, s.clockMs, ci);

    return ChipCapacity(
      demand: users,
      uplinkCap: uplinkCap(c, r, crew(CrewSlot.uplink)),
      tokPerReq: spec.tokPerReq,
      clusters: clusters,
      watts: watts,
      psuCap: psuCap,
      powerFactor: powerFactor,
      coolingCap: coolingCap,
      fanCount: fans,
      temp: temp,
      targetTemp: targetTemp,
      tempLimit: tempLimit(c),
      thermalFactor: thermalFactor,
      clusterTokCap: clusterTokCap,
      npuTok: npu,
      serviceTok: serviceTok,
      netTok: net,
      gridW: grid,
      solarW: solar,
      batteryW: battery,
      batteryCapWs: batCap,
      outsideTemp: outside,
    );
  }

  /// Which stage limits throughput right now (6.4). [none] when demand is fully served.
  static Bottleneck bottleneck(ChipCapacity cap) {
    const eps = 1e-9;
    final serviceReq = cap.serviceReq;
    // Everything users send gets through and served → no bottleneck.
    if (cap.demand <= cap.uplinkCap + eps && cap.demand <= serviceReq + eps) return Bottleneck.none;
    // Uplink is the tightest stage.
    if (cap.uplinkCap < cap.demand && cap.uplinkCap <= serviceReq + eps) return Bottleneck.ingress;
    // Service side is limiting: find out why.
    if (cap.powerFactor < 1) return Bottleneck.power;
    if (cap.thermalFactor < 1) return Bottleneck.thermal;
    if (cap.netTok < cap.clusterTokCap - eps) return Bottleneck.network;
    if (cap.rawHbmTok < cap.rawComputeTok) return Bottleneck.memory;
    if (cap.npuTok > 0 && cap.serviceTok >= cap.clusterTokCap + cap.npuTok - eps) return Bottleneck.npu;
    return Bottleneck.compute;
  }
}
