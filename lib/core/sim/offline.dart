// Offline catch-up (CLAUDE.md section 7). Uses Simulator.step in 60 s blocks. Pure Dart.

import 'dart:math' as math;

import '../balance.dart';
import '../economy/prestige.dart';
import '../models/game_state.dart';
import 'perks.dart';
import 'pipeline.dart';
import 'simulator.dart';

enum InsightKind { npuShare, bottleneck, rejected, smooth }

class OfflineResult {
  const OfflineResult({
    required this.elapsedSeconds,
    required this.simulatedSeconds,
    required this.capSeconds,
    required this.earned,
    required this.tokensServed,
    required this.rejected,
    required this.npuShare,
    required this.bottleneckSeconds,
    required this.events,
  });

  static const none = OfflineResult(
    elapsedSeconds: 0,
    simulatedSeconds: 0,
    capSeconds: 0,
    earned: 0,
    tokensServed: 0,
    rejected: 0,
    npuShare: 0,
    bottleneckSeconds: {},
    events: [],
  );

  final double elapsedSeconds;
  final double simulatedSeconds;
  final double capSeconds;

  /// Money waiting in GameState.pendingOffline (offline perk included).
  final double earned;
  final double tokensServed;
  final double rejected;

  /// Fraction of served tokens done by NPUs.
  final double npuShare;
  final Map<Bottleneck, double> bottleneckSeconds;
  final List<SimEvent> events;

  bool get showWelcomeBack => elapsedSeconds > Balance.welcomeBackMinSeconds;
  int get jobsDone => events.where((e) => e.type == SimEventType.jobDone).length;
  int get gemsEarned => events.fold(0, (a, e) => a + e.gems);

  /// One line for the Welcome back sheet: the most interesting fact, with its value.
  (InsightKind, double) get insight {
    if (npuShare >= 0.10) return (InsightKind.npuShare, npuShare);
    final worst = bottleneckSeconds.entries
        .where((e) => e.key != Bottleneck.none)
        .fold<MapEntry<Bottleneck, double>?>(null, (a, e) => a == null || e.value > a.value ? e : a);
    if (worst != null && simulatedSeconds > 0 && worst.value / simulatedSeconds >= 0.5) {
      return (InsightKind.bottleneck, worst.value / simulatedSeconds);
    }
    if (rejected >= 1) return (InsightKind.rejected, rejected);
    return (InsightKind.smooth, 0);
  }

  /// Two catch-ups back to back (the sheet was still open): one combined report.
  OfflineResult merge(OfflineResult o) {
    final tok = tokensServed + o.tokensServed;
    return OfflineResult(
      elapsedSeconds: elapsedSeconds + o.elapsedSeconds,
      simulatedSeconds: simulatedSeconds + o.simulatedSeconds,
      capSeconds: math.max(capSeconds, o.capSeconds),
      earned: earned + o.earned,
      tokensServed: tok,
      rejected: rejected + o.rejected,
      npuShare: tok > 0 ? (npuShare * tokensServed + o.npuShare * o.tokensServed) / tok : 0,
      bottleneckSeconds: {
        for (final k in {...bottleneckSeconds.keys, ...o.bottleneckSeconds.keys})
          k: (bottleneckSeconds[k] ?? 0) + (o.bottleneckSeconds[k] ?? 0),
      },
      events: [...events, ...o.events],
    );
  }

  Bottleneck get mainBottleneck =>
      bottleneckSeconds.entries
          .where((e) => e.key != Bottleneck.none)
          .fold<MapEntry<Bottleneck, double>?>(null, (a, e) => a == null || e.value > a.value ? e : a)
          ?.key ??
      Bottleneck.none;
}

abstract final class Offline {
  /// Runs the catch-up from `s.lastSeenMs` to [nowMs] and sets lastSeenMs = nowMs.
  /// Earnings are moved from cash into `s.pendingOffline` until claimed.
  static OfflineResult catchUp(GameState s, int nowMs) {
    final elapsed = (nowMs - s.lastSeenMs) / 1000.0;
    final from = s.lastSeenMs;
    s.lastSeenMs = nowMs;
    if (elapsed <= 0) {
      s.clockMs = nowMs.toDouble();
      return OfflineResult.none; // clock moved back: ignore
    }
    // The sim clock walks from when the app was left, so night and day fall at the right hours.
    s.clockMs = from.toDouble();

    final cap = Prestige.offlineCapSeconds(s);
    final total = math.min(elapsed, cap);
    final cashBefore = s.cash;

    var t = 0.0, tokens = 0.0, rejected = 0.0, npuTok = 0.0;
    final bottleneckSeconds = <Bottleneck, double>{};
    final events = <SimEvent>[];
    while (t < total - 1e-9) {
      final dt = math.min(Balance.offlineStepSeconds, total - t);
      final snap = Simulator.step(s, dt);
      t += dt;
      tokens += snap.servedTok * dt;
      rejected += snap.rejected * dt;
      for (final c in snap.chips) {
        npuTok += c.npuTokUsed * dt;
        bottleneckSeconds[c.bottleneck] = (bottleneckSeconds[c.bottleneck] ?? 0) + dt;
      }
      events.addAll(snap.events);
    }

    final earnedRaw = math.max(0.0, s.cash - cashBefore);
    final earned = earnedRaw * JobPerks.of(s).offlineMult;
    s.cash -= earnedRaw;
    s.earn(earned - earnedRaw);
    s.pendingOffline += earned;
    s.pendingOfflineSeconds += total;
    s.pendingOfflineTokens += tokens;

    return OfflineResult(
      elapsedSeconds: elapsed,
      simulatedSeconds: total,
      capSeconds: cap,
      earned: earned,
      tokensServed: tokens,
      rejected: rejected,
      npuShare: tokens > 0 ? npuTok / tokens : 0,
      bottleneckSeconds: bottleneckSeconds,
      events: events,
    );
  }

  /// A short gap (no Welcome back): its money goes straight to the balance.
  static void settle(GameState s, OfflineResult r) {
    final v = math.min(r.earned, s.pendingOffline);
    s.pendingOffline -= v;
    s.cash += v;
    final keep = s.pendingOffline > 0;
    s.pendingOfflineSeconds = keep ? (s.pendingOfflineSeconds - r.simulatedSeconds).clamp(0, double.infinity) : 0;
    s.pendingOfflineTokens = keep ? (s.pendingOfflineTokens - r.tokensServed).clamp(0, double.infinity) : 0;
  }

  /// Claim pending offline money; [multiplier] 2 for the free "AMBIL ×2".
  static double claim(GameState s, {double multiplier = 1}) {
    final amount = s.pendingOffline * multiplier;
    s.cash += amount;
    s.earn(s.pendingOffline * (multiplier - 1));
    s.pendingOffline = 0;
    s.pendingOfflineSeconds = 0;
    s.pendingOfflineTokens = 0;
    return amount;
  }
}
