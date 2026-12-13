// Bug Bounty random event (CLAUDE.md 6.11). Runs on the app clock only, never saved. Pure Dart.

import 'dart:math' as math;

import '../balance.dart';

class BugBounty {
  BugBounty([math.Random? rng]) : _rng = rng ?? math.Random() {
    _schedule();
  }

  final math.Random _rng;
  double _untilSpawn = 0;
  double _visibleLeft = 0;

  bool get visible => _visibleLeft > 0;
  double get visibleLeft => _visibleLeft;
  double get untilSpawn => _untilSpawn;

  void _schedule() {
    _visibleLeft = 0;
    _untilSpawn = Balance.bugMinIntervalSeconds +
        _rng.nextDouble() * (Balance.bugMaxIntervalSeconds - Balance.bugMinIntervalSeconds);
  }

  /// [blocked]: a modal is open, so no new bug appears (a due bug waits).
  void tick(double dt, {bool blocked = false}) {
    if (visible) {
      _visibleLeft -= dt;
      if (_visibleLeft <= 0) _schedule();
      return;
    }
    _untilSpawn = math.max(0, _untilSpawn - dt);
    if (_untilSpawn <= 0 && !blocked) _visibleLeft = Balance.bugVisibleSeconds;
  }

  /// The icon was tapped: hide it and plan the next one.
  void take() => _schedule();

  /// Show a bug right now (tests).
  void showNow() => _visibleLeft = Balance.bugVisibleSeconds;

  static double bounty(double incomePerSec) =>
      math.max(Balance.bugMinBounty, incomePerSec * Balance.bugBountySeconds);
}
