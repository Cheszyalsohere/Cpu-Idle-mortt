// Welcome back insight line (CLAUDE.md 7.5). Pure Dart.

import '../economy/format.dart';
import 'offline.dart';
import 'pipeline.dart';

abstract final class InsightText {
  static String bottleneckName(Bottleneck b) => switch (b) {
        Bottleneck.ingress => 'INGRESS',
        Bottleneck.compute => 'COMPUTE',
        Bottleneck.memory => 'MEMORY',
        Bottleneck.power => 'POWER',
        Bottleneck.thermal => 'THERMAL',
        Bottleneck.network => 'NETWORK',
        Bottleneck.npu => 'NPU',
        Bottleneck.none => 'BALANCE',
      };

  static String of(OfflineResult r) {
    final (kind, v) = r.insight;
    return switch (kind) {
      InsightKind.npuShare => 'NPU ngerjain ${(v * 100).round()}% kerjaan.',
      InsightKind.bottleneck =>
        'Bottleneck lu di ${bottleneckName(r.mainBottleneck)} selama ${(v * 100).round()}% waktu.',
      InsightKind.rejected => 'Antrean nolak ${Fmt.compact(v)} request.',
      InsightKind.smooth => 'Rig lu jalan mulus, nggak ada request yang ditolak.',
    };
  }
}
