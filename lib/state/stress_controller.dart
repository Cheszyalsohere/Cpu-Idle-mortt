import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/economy/stress.dart';
import '../core/models/stress.dart';
import '../core/models/upgrade.dart';
import 'game_controller.dart';

/// The Stress Test being played (null = scenario list).
class StressView {
  const StressView(this.run, this.daily, this.tick, {this.reward});
  final StressRun run;
  final bool daily;
  final int tick;
  final StressReward? reward;
}

class StressController extends Notifier<StressView?> {
  static const _dt = 0.1;
  Timer? _timer;
  int _tick = 0;

  @override
  StressView? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  StressRun? get run => state?.run;

  void start(StressScenario sc, {required bool daily}) {
    _timer?.cancel();
    state = StressView(StressRun(sc), daily, _tick++);
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => step(_dt));
  }

  /// One tick (real seconds). Public for tests.
  void step(double dt) {
    final v = state;
    if (v == null) return;
    final r = v.run;
    if (r.done) return;
    r.step(dt);
    StressReward? reward;
    if (r.done) {
      _timer?.cancel();
      reward = ref.read(gameProvider.notifier).finishStress(r.scenario, r.result!, daily: v.daily);
    }
    state = StressView(r, v.daily, _tick++, reward: reward);
  }

  void _bump() {
    final v = state;
    if (v != null) state = StressView(v.run, v.daily, _tick++, reward: v.reward);
  }

  void togglePause() {
    final r = run;
    if (r == null || r.done) return;
    r.paused = !r.paused;
    _bump();
  }

  /// Stops ticking while the screen is not shown.
  void setVisible(bool visible) {
    final r = run;
    if (r == null || r.done) return;
    if (!visible) r.paused = true;
    _bump();
  }

  bool buy(UpgradeId id) {
    final ok = run?.buy(id) ?? false;
    if (ok) _bump();
    return ok;
  }

  void selectCluster(int i) {
    run?.selectCluster(i);
    _bump();
  }

  void quit() {
    _timer?.cancel();
    state = null;
  }
}

final stressProvider = NotifierProvider<StressController, StressView?>(StressController.new);
