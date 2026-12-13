// Asisten Rig (offline): reads the active chip's numbers and explains in plain words what
// is going on, why, and what to buy. Rule-based, no network. Pure Dart.

import '../balance.dart';
import '../economy/format.dart';
import '../models/chip_state.dart';
import '../models/upgrade.dart';
import 'simulator.dart';
import 'status.dart';

class Diagnosis {
  const Diagnosis({
    required this.status,
    required this.headline,
    required this.facts,
    required this.kamusId,
    required this.fix,
  });

  final RigStatus status;

  /// One line: what is wrong (or that all is fine).
  final String headline;

  /// Two or three lines with the actual numbers behind it.
  final List<String> facts;

  /// Kamus entry that explains the real-world side.
  final String kamusId;

  /// Upgrade to buy first, or null when nothing needs fixing.
  final UpgradeId? fix;
}

abstract final class Advisor {
  static String _pct(double f) => '${(f * 100).clamp(0, 999).toStringAsFixed(0)}%';

  static Diagnosis diagnose(ChipSnapshot snap, ChipState c, RigStatus status) {
    final cap = snap.capacity;
    final demand = cap.demand;
    final served = snap.servedReq;
    final share = demand <= 0 ? 1.0 : served / demand;
    final rejected = snap.rejectedIngress + snap.rejectedQueue;
    final base = 'Lu ngelayani ${Fmt.compact(served)} dari ${Fmt.compact(demand)} req/s user (${_pct(share)}).';
    final fixes = Status.fixesFor(status, c);
    final fix = fixes.isEmpty ? null : fixes.first;
    final kamusId = Status.kamusId(status, c.node);
    final u = c.node.unitPrefix;

    switch (status) {
      case RigStatus.ingress:
        return Diagnosis(
          status: status,
          headline: 'Request ketolak di pintu masuk.',
          facts: [
            base,
            'User dateng ${Fmt.compact(demand)} req/s, Uplink cuma muat ${Fmt.compact(cap.uplinkCap)} req/s.',
            '${Fmt.compact(snap.rejectedIngress)} req/s mental sebelum sempat diproses.',
          ],
          kamusId: kamusId,
          fix: fix,
        );
      case RigStatus.queue:
        return Diagnosis(
          status: status,
          headline: 'Antrean penuh, request baru ditolak.',
          facts: [
            base,
            'Antrean ${snap.queueFill.toStringAsFixed(0)} / ${snap.queueCap} slot, nolak ${Fmt.compact(snap.rejectedQueue)} req/s.',
            'Uplink nambah slot antrean, jadi lonjakan user bisa ditahan dulu.',
          ],
          kamusId: kamusId,
          fix: fix,
        );
      case RigStatus.drops:
      case RigStatus.compute:
        final need = snap.admitted * cap.tokPerReq;
        return Diagnosis(
          status: status,
          headline: status == RigStatus.drops ? 'Token numpuk, buffer cluster penuh.' : 'Core lu kewalahan.',
          facts: [
            base,
            'Tokenizer ngirim ${Fmt.compact(need)} tok/s, cluster cuma sanggup ${Fmt.compact(cap.serviceTok)} tok/s.',
            'Tambah core atau clock di cluster yang titiknya merah, atau beli cluster baru.',
          ],
          kamusId: kamusId,
          fix: fix,
        );
      case RigStatus.memory:
        var worst = 0;
        for (var i = 0; i < cap.clusters.length; i++) {
          final a = cap.clusters[i], b = cap.clusters[worst];
          if (a.hbmTok / a.computeTok < b.hbmTok / b.computeTok) worst = i;
        }
        final w = cap.clusters[worst];
        return Diagnosis(
          status: status,
          headline: 'Core nunggu data dari memori (memory-bound).',
          facts: [
            base,
            '$u${worst + 1}: core sanggup ${Fmt.compact(w.computeTok)} tok/s, HBM cuma nyuplai ${Fmt.compact(w.hbmTok)} tok/s.',
            'Nambah core atau clock di sini nggak ngaruh sampai Memory dinaikin.',
          ],
          kamusId: kamusId,
          fix: fix,
        );
      case RigStatus.power:
        return Diagnosis(
          status: status,
          headline: 'Daya kurang, sebagian core mati.',
          facts: [
            base,
            'Core butuh ${Fmt.watts(cap.watts)}, PSU cuma ${Fmt.watts(cap.psuCap)}.',
            'Cuma ${_pct(cap.powerFactor)} kapasitas core yang kebagian listrik (brownout).',
          ],
          kamusId: kamusId,
          fix: fix,
        );
      case RigStatus.thermal:
        return Diagnosis(
          status: status,
          headline: snap.throttled ? 'Chip kepanasan dan lagi throttle.' : 'Suhu mepet batas.',
          facts: [
            base,
            'Suhu ${cap.temp.toStringAsFixed(0)}°, batasnya ${cap.tempLimit.toStringAsFixed(0)}°.',
            snap.throttled
                ? 'Waktu throttle, kecepatan chip turun jadi 55%. Baru lepas di bawah ${(cap.tempLimit - 8).toStringAsFixed(0)}°.'
                : 'Begitu nyentuh batas, kecepatan chip anjlok jadi 55%.',
          ],
          kamusId: kamusId,
          fix: fix,
        );
      case RigStatus.network:
        return Diagnosis(
          status: status,
          headline: 'Data antar-server macet.',
          facts: [
            base,
            'Server sanggup ${Fmt.compact(cap.clusterTokCap)} tok/s, jaringan cuma bawa ${Fmt.compact(cap.netTok)} tok/s.',
            'Naikin yang paling sempit dulu: NIC tiap server atau Switch.',
          ],
          kamusId: kamusId,
          fix: fix,
        );
      case RigStatus.npu:
        return Diagnosis(
          status: status,
          headline: 'NPU sibuk 100%.',
          facts: [
            base,
            'NPU ngerjain ${Fmt.compact(snap.npuTokUsed)} tok/s kerjaan AI, sisanya numpuk ke core biasa.',
          ],
          kamusId: kamusId,
          fix: fix,
        );
      case RigStatus.balance:
        return Diagnosis(
          status: status,
          headline: 'Rig lu seimbang.',
          facts: [
            base,
            rejected > 0
                ? 'Masih ada ${Fmt.compact(rejected)} req/s ditolak waktu lonjakan. Itu wajar, user selalu lebih banyak dari kapasitas.'
                : 'Nggak ada yang ditolak sekarang.',
            'Upgrade apa aja bakal naikin income, dan user ikut nambah.',
          ],
          kamusId: kamusId,
          fix: null,
        );
    }
  }
}
