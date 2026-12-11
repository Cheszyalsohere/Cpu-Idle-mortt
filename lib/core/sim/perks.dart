import '../balance.dart';
import '../models/chip_state.dart';
import '../models/contract.dart';
import '../models/game_state.dart';

/// Permanent perks from finished jobs, derived from job progress (never stored).
class JobPerks {
  const JobPerks({
    this.payByChip = const [0, 0, 0, 0],
    this.jobSpeed = 0,
    this.offline = 0,
    this.buildTime = 0,
  });

  /// Extra pay fraction per chip index (pay perks only apply to their own chip).
  final List<double> payByChip;
  final double jobSpeed;
  final double offline;
  final double buildTime;

  double payMult(int chip) => 1 + payByChip[chip];
  double get jobSpeedMult => 1 + jobSpeed;
  double get offlineMult => 1 + offline;
  double get buildTimeMult => (1 - buildTime).clamp(0.3, 1.0);

  static JobPerks of(GameState s) {
    final pay = List<double>.filled(s.chips.length, 0);
    var jobSpeed = 0.0, offline = 0.0, build = 0.0;
    for (var ci = 0; ci < s.chips.length; ci++) {
      for (final job in finishedJobs(s.chips[ci])) {
        switch (job.perk) {
          case PerkType.pay:
            pay[ci] += job.value;
          case PerkType.jobSpeed:
            jobSpeed += job.value;
          case PerkType.offline:
            offline += job.value;
          case PerkType.buildTime:
            build += job.value;
          case PerkType.gems:
            break; // granted once on completion
        }
      }
    }
    return JobPerks(payByChip: pay, jobSpeed: jobSpeed, offline: offline, buildTime: build);
  }

  /// Jobs this chip has finished, honoring the chosen option on choice steps.
  static Iterable<JobDef> finishedJobs(ChipState c) sync* {
    final path = Jobs.path(c.node);
    final done = c.contractIndex.clamp(0, Balance.jobsPerChip);
    for (var i = 0; i < done; i++) {
      final step = path[i];
      yield step.options[step.isChoice ? (c.jobChoices[i] ?? 0) : 0];
    }
  }
}
