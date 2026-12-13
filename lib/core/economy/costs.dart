// Upgrade & research prices (CLAUDE.md 6.6, 6.7). Pure Dart.

import 'dart:math' as math;

import '../balance.dart';
import '../models/chip_state.dart';
import '../models/research.dart';
import '../models/upgrade.dart';

abstract final class Costs {
  /// Current level of an upgrade on a chip (cluster-scoped ones use the selected cluster).
  static int level(ChipState c, UpgradeId id) {
    final cl = c.selected;
    return switch (id) {
      UpgradeId.cores => cl.cores - Balance.startCores,
      UpgradeId.clock => cl.clockLv,
      UpgradeId.memory => c.node.sharedVram ? c.vramLv : cl.hbmLv,
      UpgradeId.clusterSlot => c.clusterSlotLv,
      UpgradeId.fan => c.fanLv,
      UpgradeId.radiator => c.radiatorLv,
      UpgradeId.psu => c.psuLv,
      UpgradeId.uplink => c.uplinkLv,
      UpgradeId.queue => c.queueLv,
      UpgradeId.npu => c.npuLv,
    };
  }

  /// Whether the upgrade applies to the selected cluster (VRAM on a GPU Board is board-wide).
  static bool clusterScoped(ChipState c, UpgradeId id) =>
      Upgrades.def(id).scope == UpgradeScope.cluster && !(id == UpgradeId.memory && c.node.sharedVram);

  static bool isMaxed(ChipState c, UpgradeId id) {
    final max = Upgrades.def(id).maxLevel;
    return max != null && level(c, id) >= max;
  }

  /// Whether the upgrade can be bought at all right now (ignoring cash).
  static bool isAvailable(ChipState c, UpgradeId id) {
    if (!c.unlocked || isMaxed(c, id)) return false;
    if (id == UpgradeId.npu) return !c.node.isLocation && c.clusters.length >= Balance.maxClusters;
    return true;
  }

  static double discount(ResearchState r, DiscountGroup g) {
    final ResearchId? id = switch (g) {
      DiscountGroup.compute => ResearchId.computeDiscount,
      DiscountGroup.thermal => ResearchId.thermalDiscount,
      DiscountGroup.ingress => ResearchId.ingressDiscount,
      DiscountGroup.none => null,
    };
    if (id == null) return 1;
    return (1 - r.effect(id)).clamp(0.5, 1.0);
  }

  /// Price of the next level: cost0 × growth^level × node costMult × research discount.
  static double upgradeCost(ChipState c, UpgradeId id, ResearchState r) {
    final d = Upgrades.def(id);
    return d.cost0 * math.pow(d.growth, level(c, id)) * c.spec.costMult * discount(r, d.discount);
  }

  static double researchCost(ResearchState r, ResearchId id) {
    final d = Researches.def(id);
    return d.cost0 * math.pow(Balance.researchCostGrowth, r.level(id));
  }

  static double researchSeconds(ResearchState r, ResearchId id) {
    final d = Researches.def(id);
    return d.t0Seconds * math.pow(Balance.researchTimeGrowth, r.level(id)) * (1 - r.researchSpeedReduction);
  }

  /// Gem price to unlock the next research slot, or null if all 5 are open.
  static int? nextSlotGemCost(ResearchState r) =>
      r.slots >= Balance.researchSlotGemCost.length ? null : Balance.researchSlotGemCost[r.slots];
}
