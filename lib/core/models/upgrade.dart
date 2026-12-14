// Upgrade definitions (CLAUDE.md 6.6). Pure Dart.

enum UpgradeTab { compute, thermal, ingress, network, npu }

enum UpgradeScope { cluster, node }

/// Which research discount applies to an upgrade's price.
enum DiscountGroup { compute, thermal, ingress, none }

enum UpgradeId {
  cores,
  clock,
  clusterSlot,
  fan,
  radiator,
  psu,
  chiller,
  solar,
  battery,
  uplink,
  memory,
  queue,
  nic,
  netSwitch,
  npu,
}

class UpgradeDef {
  const UpgradeDef({
    required this.id,
    required this.tab,
    required this.scope,
    required this.cost0,
    required this.growth,
    required this.discount,
    this.maxLevel,
    this.gainPerLevel,
  });

  final UpgradeId id;
  final UpgradeTab tab;
  final UpgradeScope scope;
  final double cost0;
  final double growth;
  final DiscountGroup discount;

  /// Highest reachable level (null = unlimited).
  final int? maxLevel;

  /// Multiplicative gain per level, for the anti-runaway check (null = additive).
  final double? gainPerLevel;
}

abstract final class Upgrades {
  static const defs = <UpgradeId, UpgradeDef>{
    // cores level = cores - startCores (2..16 -> 0..14)
    UpgradeId.cores: UpgradeDef(
        id: UpgradeId.cores, tab: UpgradeTab.compute, scope: UpgradeScope.cluster,
        cost0: 15, growth: 1.12, discount: DiscountGroup.compute, maxLevel: 14),
    UpgradeId.clock: UpgradeDef(
        id: UpgradeId.clock, tab: UpgradeTab.compute, scope: UpgradeScope.cluster,
        cost0: 40, growth: 1.10, discount: DiscountGroup.compute),
    // clusterSlot level = clusters - 1 (1..4 -> 0..3). Cheap-ish on purpose (see 6.5 notes).
    UpgradeId.clusterSlot: UpgradeDef(
        id: UpgradeId.clusterSlot, tab: UpgradeTab.compute, scope: UpgradeScope.node,
        cost0: 500, growth: 3.0, discount: DiscountGroup.none, maxLevel: 3),
    // fan level = fans - baseFans (2..8 -> 0..6)
    UpgradeId.fan: UpgradeDef(
        id: UpgradeId.fan, tab: UpgradeTab.thermal, scope: UpgradeScope.node,
        cost0: 60, growth: 1.15, discount: DiscountGroup.thermal, gainPerLevel: 1.20),
    UpgradeId.radiator: UpgradeDef(
        id: UpgradeId.radiator, tab: UpgradeTab.thermal, scope: UpgradeScope.node,
        cost0: 200, growth: 1.5, discount: DiscountGroup.thermal),
    UpgradeId.psu: UpgradeDef(
        id: UpgradeId.psu, tab: UpgradeTab.thermal, scope: UpgradeScope.node,
        cost0: 80, growth: 1.26, discount: DiscountGroup.thermal, gainPerLevel: 1.30),
    UpgradeId.uplink: UpgradeDef(
        id: UpgradeId.uplink, tab: UpgradeTab.ingress, scope: UpgradeScope.node,
        cost0: 30, growth: 1.20, discount: DiscountGroup.ingress, gainPerLevel: 1.25),
    UpgradeId.memory: UpgradeDef(
        id: UpgradeId.memory, tab: UpgradeTab.ingress, scope: UpgradeScope.cluster,
        cost0: 50, growth: 1.20, discount: DiscountGroup.ingress, gainPerLevel: 1.25),
    UpgradeId.queue: UpgradeDef(
        id: UpgradeId.queue, tab: UpgradeTab.ingress, scope: UpgradeScope.node,
        cost0: 25, growth: 1.3, discount: DiscountGroup.ingress),
    // npu level 0 = none; buying level 1 installs it (needs 4 clusters).
    UpgradeId.chiller: UpgradeDef(
        id: UpgradeId.chiller, tab: UpgradeTab.thermal, scope: UpgradeScope.node,
        cost0: 100, growth: 1.26, discount: DiscountGroup.thermal, gainPerLevel: 1.30),
    UpgradeId.solar: UpgradeDef(
        id: UpgradeId.solar, tab: UpgradeTab.thermal, scope: UpgradeScope.node,
        cost0: 120, growth: 1.20, discount: DiscountGroup.thermal, gainPerLevel: 1.25),
    UpgradeId.battery: UpgradeDef(
        id: UpgradeId.battery, tab: UpgradeTab.thermal, scope: UpgradeScope.node,
        cost0: 150, growth: 1.35, discount: DiscountGroup.thermal, gainPerLevel: 1.40),
    UpgradeId.nic: UpgradeDef(
        id: UpgradeId.nic, tab: UpgradeTab.network, scope: UpgradeScope.cluster,
        cost0: 40, growth: 1.20, discount: DiscountGroup.ingress, gainPerLevel: 1.25),
    UpgradeId.netSwitch: UpgradeDef(
        id: UpgradeId.netSwitch, tab: UpgradeTab.network, scope: UpgradeScope.node,
        cost0: 100, growth: 1.20, discount: DiscountGroup.ingress, gainPerLevel: 1.25),
    UpgradeId.npu: UpgradeDef(
        id: UpgradeId.npu, tab: UpgradeTab.npu, scope: UpgradeScope.node,
        cost0: 50, growth: 1.08, discount: DiscountGroup.none, gainPerLevel: 1.12),
  };

  static UpgradeDef def(UpgradeId id) => defs[id]!;
}
