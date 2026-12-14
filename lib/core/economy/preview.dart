// "value → next value" numbers for upgrade cards. Pure Dart.

import '../balance.dart';
import '../models/chip_state.dart';
import '../models/game_state.dart';
import '../models/upgrade.dart';
import '../sim/pipeline.dart';
import 'actions.dart';
import 'bulk.dart';
import 'costs.dart';

enum PreviewUnit { count, ghz, celsius, watts, wattHours, reqPerSec, tokPerSec, slots }

class UpgradePreview {
  const UpgradePreview({
    required this.id,
    required this.level,
    required this.current,
    required this.next,
    required this.unit,
    required this.price,
    required this.maxed,
    required this.available,
    this.levels = 1,
  });

  final UpgradeId id;
  final int level;
  final double current;

  /// Value after buying one level (null when maxed).
  final double? next;
  final PreviewUnit unit;
  final double price;
  final bool maxed;
  final bool available;

  /// Levels one tap buys (bulk buy). 0 = target already reached.
  final int levels;
}

abstract final class Preview {
  static UpgradePreview of(GameState s, int chip, UpgradeId id, {BuyMode mode = const BuyMode.count(1)}) {
    final c = s.chips[chip];
    final maxed = Costs.isMaxed(c, id);
    final available = Costs.isAvailable(c, id);
    final single = mode == const BuyMode.count(1);
    final q = single ? null : Bulk.quote(s, chip, id, mode);
    final levels = q?.levels ?? 1;
    final price = q == null || q.levels == 0 ? Costs.upgradeCost(c, id, s.research) : q.price;
    final current = _value(s, chip, id);
    double? next;
    if (!maxed && levels > 0) {
      final copy = s.copy()..cash = double.infinity;
      for (var i = 0; i < levels; i++) {
        Actions.buyUpgrade(copy, chip, id);
      }
      next = _value(copy, chip, id);
    }
    return UpgradePreview(
      id: id,
      level: Costs.level(c, id),
      current: current,
      next: next,
      unit: _unit(id),
      price: price,
      maxed: maxed,
      available: available,
      levels: levels,
    );
  }

  static PreviewUnit _unit(UpgradeId id) => switch (id) {
    UpgradeId.cores || UpgradeId.clusterSlot => PreviewUnit.count,
    UpgradeId.clock => PreviewUnit.ghz,
    UpgradeId.chiller || UpgradeId.solar => PreviewUnit.watts,
    UpgradeId.battery => PreviewUnit.wattHours,
    UpgradeId.radiator => PreviewUnit.celsius,
    UpgradeId.fan => PreviewUnit.watts,
    UpgradeId.psu => PreviewUnit.watts,
    UpgradeId.uplink => PreviewUnit.reqPerSec,
    UpgradeId.memory || UpgradeId.npu || UpgradeId.nic || UpgradeId.netSwitch => PreviewUnit.tokPerSec,
    UpgradeId.queue => PreviewUnit.slots,
  };

  static double _value(GameState s, int chip, UpgradeId id) {
    final c = s.chips[chip];
    final cap = Pipeline.capacity(c, s, throttled: false);
    final cl = c.selectedCluster.clamp(0, cap.clusters.length - 1);
    return switch (id) {
      UpgradeId.cores => c.selected.cores.toDouble(),
      UpgradeId.clock => cap.clusters[cl].clockGHz,
      UpgradeId.clusterSlot => c.clusters.length.toDouble(),
      UpgradeId.fan => cap.coolingCap,
      UpgradeId.radiator => cap.tempLimit,
      UpgradeId.psu => cap.psuCap,
      UpgradeId.uplink => cap.uplinkCap,
      UpgradeId.memory => c.node.sharedVram ? Pipeline.vramTok(c, s) : cap.clusters[cl].hbmTok,
      UpgradeId.queue => Pipeline.queueCap(c).toDouble(),
      UpgradeId.chiller => Pipeline.chillerW(c),
      UpgradeId.solar => Pipeline.solarPeakW(c),
      UpgradeId.battery => Pipeline.batteryCapWs(c) / 3600,
      UpgradeId.nic => Pipeline.nicTok(c.selected),
      UpgradeId.netSwitch => Pipeline.switchTok(c),
      UpgradeId.npu => cap.npuTok,
    };
  }

  /// Upgrade ids shown on a tab, in card order.
  /// Upgrade ids on a tab for chip [c] (only those that exist on its node).
  static List<UpgradeId> tabFor(UpgradeTab t, ChipState c) => [
    for (final id in tab(t))
      if (Costs.applies(c, id)) id,
  ];

  static List<UpgradeId> tab(UpgradeTab t) => switch (t) {
    UpgradeTab.compute => const [UpgradeId.cores, UpgradeId.clock, UpgradeId.clusterSlot],
    UpgradeTab.thermal => const [UpgradeId.fan, UpgradeId.chiller, UpgradeId.psu, UpgradeId.solar, UpgradeId.battery],
    UpgradeTab.ingress => const [UpgradeId.uplink, UpgradeId.memory],
    UpgradeTab.network => const [UpgradeId.nic, UpgradeId.netSwitch],
    UpgradeTab.npu => const [UpgradeId.npu],
  };

  /// Tab that holds upgrade [id].
  static UpgradeTab tabOf(UpgradeId id) => UpgradeTab.values.firstWhere((t) => tab(t).contains(id));

  /// NPU tab only shows once the chip has 4 clusters.
  static bool tabVisible(GameState s, int chip, UpgradeTab t) => switch (t) {
    UpgradeTab.npu => Costs.isAvailable(s.chips[chip], UpgradeId.npu) || s.chips[chip].npuLv > 0,
    UpgradeTab.network => s.chips[chip].node.hasNetwork,
    _ => true,
  };
}
