// Leveled research (CLAUDE.md 6.7). Pure Dart.

import '../balance.dart';

enum ResearchCategory { general, compute, thermal, ingress }

enum ResearchId {
  jobPipeline,
  tokenPricing,
  researchSpeed,
  offlineWindow,
  kernelFusion,
  quantization,
  computeDiscount,
  heatsinkDesign,
  undervolting,
  thermalDiscount,
  admissionControl,
  promptCache,
  ingressDiscount,
}

class ResearchDef {
  const ResearchDef(this.id, this.category, this.effectPerLevel, this.cost0, this.t0Seconds);
  final ResearchId id;
  final ResearchCategory category;

  /// Fractional effect per level (0.05 = +5%; discounts are positive reductions).
  final double effectPerLevel;
  final double cost0;
  final double t0Seconds;
}

abstract final class Researches {
  static const defs = <ResearchId, ResearchDef>{
    ResearchId.jobPipeline: ResearchDef(ResearchId.jobPipeline, ResearchCategory.general, 0.05, 6000, 100),
    ResearchId.tokenPricing: ResearchDef(ResearchId.tokenPricing, ResearchCategory.general, 0.02, 6000, 90),
    ResearchId.researchSpeed: ResearchDef(ResearchId.researchSpeed, ResearchCategory.general, 0.01, 9000, 120),
    // offlineWindow effect is in seconds per level, see Balance.offlineWindowStepSeconds.
    ResearchId.offlineWindow: ResearchDef(ResearchId.offlineWindow, ResearchCategory.general, 0, 8000, 120),
    ResearchId.kernelFusion: ResearchDef(ResearchId.kernelFusion, ResearchCategory.compute, 0.015, 6000, 90),
    ResearchId.quantization: ResearchDef(ResearchId.quantization, ResearchCategory.compute, 0.02, 6000, 90),
    ResearchId.computeDiscount: ResearchDef(ResearchId.computeDiscount, ResearchCategory.compute, 0.005, 7500, 120),
    ResearchId.heatsinkDesign: ResearchDef(ResearchId.heatsinkDesign, ResearchCategory.thermal, 0.02, 6000, 90),
    ResearchId.undervolting: ResearchDef(ResearchId.undervolting, ResearchCategory.thermal, 0.006, 6000, 90),
    ResearchId.thermalDiscount: ResearchDef(ResearchId.thermalDiscount, ResearchCategory.thermal, 0.005, 7500, 120),
    ResearchId.admissionControl: ResearchDef(ResearchId.admissionControl, ResearchCategory.ingress, 0.02, 4500, 75),
    ResearchId.promptCache: ResearchDef(ResearchId.promptCache, ResearchCategory.ingress, 0.015, 7500, 120),
    ResearchId.ingressDiscount: ResearchDef(ResearchId.ingressDiscount, ResearchCategory.ingress, 0.005, 7500, 120),
  };

  static ResearchDef def(ResearchId id) => defs[id]!;
}

class ActiveResearch {
  ActiveResearch(this.id, this.remainingSeconds, [this.target]);
  final ResearchId id;
  double remainingSeconds;

  /// Keep researching this until it reaches this level (null = one level).
  final int? target;

  Map<String, dynamic> toJson() => {'id': id.name, 'remaining': remainingSeconds, 'target': ?target};

  static ActiveResearch fromJson(Map<String, dynamic> j) => ActiveResearch(
        ResearchId.values.byName(j['id'] as String),
        (j['remaining'] as num).toDouble(),
        (j['target'] as num?)?.toInt(),
      );
}

class ResearchState {
  ResearchState({Map<ResearchId, int>? levels, this.slots = 1, List<ActiveResearch>? active})
      : levels = levels ?? {},
        active = active ?? [];

  final Map<ResearchId, int> levels;

  /// Unlocked parallel slots (1..5).
  int slots;
  final List<ActiveResearch> active;

  int level(ResearchId id) => levels[id] ?? 0;

  /// Total fractional effect of a research (level × effectPerLevel).
  double effect(ResearchId id) => level(id) * Researches.def(id).effectPerLevel;

  double get researchSpeedReduction =>
      effect(ResearchId.researchSpeed).clamp(0.0, Balance.researchSpeedMaxReduction);

  double get offlineCapSeconds =>
      (Balance.offlineBaseCapSeconds + level(ResearchId.offlineWindow) * Balance.offlineWindowStepSeconds)
          .clamp(0.0, Balance.offlineMaxCapSeconds);

  ResearchState copy() => ResearchState(
        levels: Map.of(levels),
        slots: slots,
        active: [for (final a in active) ActiveResearch(a.id, a.remainingSeconds)],
      );

  Map<String, dynamic> toJson() => {
        'levels': {for (final e in levels.entries) e.key.name: e.value},
        'slots': slots,
        'active': [for (final a in active) a.toJson()],
      };

  static ResearchState fromJson(Map<String, dynamic> j) {
    final lv = (j['levels'] as Map<String, dynamic>? ?? const {});
    return ResearchState(
      levels: {
        for (final e in lv.entries)
          if (ResearchId.values.any((r) => r.name == e.key)) ResearchId.values.byName(e.key): (e.value as num).toInt(),
      },
      slots: (j['slots'] as num? ?? 1).toInt(),
      active: [
        for (final a in (j['active'] as List<dynamic>? ?? const []))
          ActiveResearch.fromJson(a as Map<String, dynamic>),
      ],
    );
  }
}
