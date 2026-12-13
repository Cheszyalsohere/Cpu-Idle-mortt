// Status monitor chip in the goal strip (CLAUDE.md 6.12). Pure Dart.

import '../balance.dart';
import '../models/chip_state.dart';
import '../models/upgrade.dart';
import 'pipeline.dart';
import 'simulator.dart';

enum RigStatus { balance, ingress, compute, memory, power, thermal, network, npu, queue, drops }

abstract final class Status {
  /// Raw status for one chip this tick. Priority: POWER > THERMAL > DROPS > MEMORY >
  /// COMPUTE > NPU > ANTREAN > INGRESS (6.12).
  static RigStatus of(ChipSnapshot c) {
    final b = c.bottleneck;
    if (b == Bottleneck.power) return RigStatus.power;
    if (b == Bottleneck.thermal) return RigStatus.thermal;
    if (b == Bottleneck.network) return RigStatus.network;
    if (c.rejectedQueue > 0) return RigStatus.drops;
    return switch (b) {
      Bottleneck.memory => RigStatus.memory,
      Bottleneck.compute => RigStatus.compute,
      Bottleneck.npu => RigStatus.npu,
      Bottleneck.ingress => RigStatus.ingress,
      _ => RigStatus.balance,
    };
  }

  /// [fixes] ordered for this chip: on a rack the tighter of NIC and Switch comes first.
  static List<UpgradeId> fixesFor(RigStatus s, ChipState c) {
    if (c.node.isHall && s == RigStatus.power) return const [UpgradeId.psu, UpgradeId.solar, UpgradeId.battery];
    if (c.node.isHall && s == RigStatus.thermal) return const [UpgradeId.chiller];
    if (s != RigStatus.network) return fixes(s);
    final nic = c.clusters.fold(0.0, (a, cl) => a + Pipeline.nicTok(cl));
    return Pipeline.switchTok(c) < nic
        ? const [UpgradeId.netSwitch, UpgradeId.nic]
        : const [UpgradeId.nic, UpgradeId.netSwitch];
  }

  /// Upgrades that fix a status, best first.
  static List<UpgradeId> fixes(RigStatus s) => switch (s) {
        RigStatus.power => const [UpgradeId.psu],
        RigStatus.thermal => const [UpgradeId.fan, UpgradeId.radiator],
        RigStatus.drops || RigStatus.compute => const [UpgradeId.cores, UpgradeId.clock, UpgradeId.clusterSlot],
        RigStatus.memory => const [UpgradeId.memory],
        RigStatus.network => const [UpgradeId.nic, UpgradeId.netSwitch],
        RigStatus.npu => const [UpgradeId.npu],
        RigStatus.queue => const [UpgradeId.uplink],
        RigStatus.ingress => const [UpgradeId.uplink],
        RigStatus.balance => const [],
      };

  static String label(RigStatus s, [NodeType? node]) => switch (s) {
        RigStatus.power when node?.isHall ?? false => 'GRID',
        RigStatus.thermal when node?.isHall ?? false => 'CHILLER',
        RigStatus.memory when node?.sharedVram ?? false => 'VRAM',
        RigStatus.balance => 'BALANCE',
        RigStatus.ingress => 'INGRESS',
        RigStatus.compute => 'COMPUTE',
        RigStatus.memory => 'MEMORY',
        RigStatus.power => 'POWER',
        RigStatus.thermal => 'THERMAL',
        RigStatus.network => 'NETWORK',
        RigStatus.npu => 'NPU',
        RigStatus.queue => 'ANTREAN',
        RigStatus.drops => 'DROPS',
      };

  /// One-line advice shown when the chip is tapped (6.12).
  static String advice(RigStatus s, [NodeType? node]) => switch (s) {
        RigStatus.power when node?.isHall ?? false => 'Listrik gedung kurang. Upgrade Grid, Solar, atau Battery buat malam.',
        RigStatus.thermal when node?.isHall ?? false => 'Chiller kewalahan, apalagi siang. Upgrade Chiller.',
        RigStatus.memory when node?.sharedVram ?? false => 'GPU nunggu data dari VRAM. Upgrade VRAM.',
        RigStatus.balance => 'Rig seimbang. Tambah user lewat Jobs.',
        RigStatus.ingress => 'Request ditolak di pintu masuk. Upgrade Uplink.',
        RigStatus.compute => 'Core kewalahan. Tambah core atau clock.',
        RigStatus.memory => 'Core nunggu data. Upgrade Memory (HBM).',
        RigStatus.power => 'Daya kurang, sebagian core mati. Upgrade PSU.',
        RigStatus.thermal => 'Chip kepanasan dan throttle. Tambah Fan/Radiator.',
        RigStatus.network => 'Data antar-server macet. Upgrade NIC atau Switch.',
        RigStatus.npu => 'Kerjaan tensor numpuk. Upgrade NPU.',
        RigStatus.queue => 'Antrean penuh, request ditolak. Upgrade Uplink (nambah slot antrean).',
        RigStatus.drops => 'Buffer cluster penuh, token kebuang. Tambah core, clock, atau cluster.',
      };

  /// Kamus entry opened on long-press.
  static String kamusId(RigStatus s, [NodeType? node]) => switch (s) {
        RigStatus.power when node?.isHall ?? false => 'battery',
        RigStatus.thermal when node?.isHall ?? false => 'chiller',
        RigStatus.memory when node?.sharedVram ?? false => 'vram',
        RigStatus.balance => 'bottleneck',
        RigStatus.ingress => 'uplink',
        RigStatus.compute || RigStatus.drops => 'cores',
        RigStatus.memory => 'hbm',
        RigStatus.power => 'psu',
        RigStatus.thermal => 'radiator',
        RigStatus.network => 'network',
        RigStatus.npu => 'npu',
        RigStatus.queue => 'queue',
      };

  static UpgradeTab? tabOf(RigStatus s) => switch (s) {
        RigStatus.power || RigStatus.thermal => UpgradeTab.thermal,
        RigStatus.drops || RigStatus.compute => UpgradeTab.compute,
        RigStatus.memory || RigStatus.queue || RigStatus.ingress => UpgradeTab.ingress,
        RigStatus.network => UpgradeTab.network,
        RigStatus.npu => UpgradeTab.npu,
        RigStatus.balance => null,
      };
}

/// Keeps the shown status steady: a new status must persist [holdSeconds] before it shows.
class StatusDebouncer {
  StatusDebouncer({this.holdSeconds = 3});
  final double holdSeconds;
  RigStatus? _shown;
  RigStatus? _candidate;
  double _held = 0;

  RigStatus update(RigStatus raw, double dt) {
    if (_shown == null || raw == _shown) {
      _shown = raw;
      _candidate = null;
      _held = 0;
      return raw;
    }
    if (raw != _candidate) {
      _candidate = raw;
      _held = 0;
    }
    _held += dt;
    if (_held >= holdSeconds) {
      _shown = raw;
      _candidate = null;
      _held = 0;
    }
    return _shown!;
  }

  void reset() {
    _shown = null;
    _candidate = null;
    _held = 0;
  }
}
