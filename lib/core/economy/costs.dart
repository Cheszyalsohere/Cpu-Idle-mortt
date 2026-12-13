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
      UpgradeId.chiller => c.chillerLv,
      UpgradeId.solar => c.solarLv,
      UpgradeId.battery => c.batteryLv,
      UpgradeId.nic => cl.nicLv,
      UpgradeId.netSwitch => c.switchLv,
      UpgradeId.npu => c.npuLv,
    };
  }

  /// Whether the upgrade applies to the selected cluster (VRAM on a GPU Board is board-wide).
  static bool clusterScoped(ChipState c, UpgradeId id) =>
      Upgrades.def(id).scope == UpgradeScope.cluster && !(id == UpgradeId.memory && c.node.sharedVram);

  /// Max level of an upgrade on this node (cores and cluster count depend on the node).
  static int? maxLevel(ChipState c, UpgradeId id) => switch (id) {
        UpgradeId.cores => c.spec.maxCores - Balance.startCores,
        UpgradeId.clusterSlot => c.spec.maxClusters - 1,
        _ => Upgrades.def(id).maxLevel,
      };

  /// Whether this upgrade exists on this node at all.
  static bool applies(ChipState c, UpgradeId id) => switch (id) {
        UpgradeId.nic || UpgradeId.netSwitch => c.node.hasNetwork,
        UpgradeId.npu => !c.node.isLocation,
        UpgradeId.queue => false, // merged into Uplink
        UpgradeId.radiator => false, // gone: the temperature limit is fixed per chip
        UpgradeId.fan => !c.node.isHall,
        UpgradeId.chiller || UpgradeId.solar || UpgradeId.battery => c.node.isHall,
        _ => true,
      };

  static bool isMaxed(ChipState c, UpgradeId id) {
    final max = maxLevel(c, id);
    return max != null && level(c, id) >= max;
  }

  /// Whether the upgrade can be bought at all right now (ignoring cash).
  static bool isAvailable(ChipState c, UpgradeId id) {
    if (!c.unlocked || isMaxed(c, id)) return false;
    if (!applies(c, id)) return false;
    if (id == UpgradeId.npu) return c.clusters.length >= c.spec.maxClusters;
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

  /// Price of the next level: cost0 × growth^level × node costMult × research discount × price mult.
  static double upgradeCost(ChipState c, UpgradeId id, ResearchState r) {
    final d = Upgrades.def(id);
    return d.cost0 *
        math.pow(d.growth, level(c, id)) *
        c.spec.costMult *
        discount(r, d.discount) *
        Balance.upgradePriceMult;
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
