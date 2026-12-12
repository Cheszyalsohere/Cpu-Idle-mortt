import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/balance.dart';
import '../core/economy/actions.dart';
import '../core/economy/shop.dart';
import '../core/models/game_state.dart';
import '../core/models/upgrade.dart';
import '../core/sim/offline.dart';
import '../core/sim/simulator.dart';
import '../core/sim/status.dart';
import '../data/save_repository.dart';

/// What the UI reads each tick. [rev] changes every update so watchers rebuild.
class GameView {
  const GameView({
    required this.s,
    required this.snap,
    required this.status,
    required this.rev,
    this.welcome,
  });
  final GameState s;
  final SimSnapshot snap;

  /// Debounced status of the active chip (6.12).
  final RigStatus status;
  final int rev;

  /// Offline result waiting for the Welcome back sheet (section 7), null when none.
  final OfflineResult? welcome;

  ChipSnapshot? get active => snap.forChip(s.activeChip);
  double get incomePerSec => snap.incomePerSec;
}

/// Runs the sim at 10 Hz, applies player actions, autosaves and catches up
/// time spent away (CLAUDE.md 5, 7).
class GameController extends Notifier<GameView> {
  GameController({SaveRepository? repo, bool autoStart = true, int Function()? clock})
      : _repo = repo ?? SaveRepository(),
        _autoStart = autoStart,
        _now = clock ?? _wallClock;

  static int _wallClock() => DateTime.now().millisecondsSinceEpoch;

  final SaveRepository _repo;
  final bool _autoStart;
  final int Function() _now;
  late GameState _s;
  final _debouncer = StatusDebouncer(holdSeconds: Balance.statusHoldSeconds);
  Timer? _timer;
  int _rev = 0;
  double _sinceSave = 0;
  OfflineResult? _welcome;

  static const _dt = 1 / Balance.tickHz;

  GameState get raw => _s;

  @override
  GameView build() {
    _s = GameState.newGame(nowMs: _now());
    ref.onDispose(() => _timer?.cancel());
    if (_autoStart) {
      _startTimer();
      load();
    }
    return _view(Simulator.step(_s, 0));
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 1000 ~/ Balance.tickHz), (_) => tick());
  }

  /// Load the save and catch up the time the app was closed.
  Future<void> load() async {
    final saved = await _repo.load();
    if (saved == null) return;
    _s = saved;
    _debouncer.reset();
    _catchUp(force: _s.pendingOffline > 0);
  }

  /// Simulate from lastSeenMs to now in offline blocks and queue the Welcome back sheet.
  void _catchUp({bool force = false}) {
    final r = Offline.catchUp(_s, _now());
    final prev = _welcome;
    if (prev != null) {
      _welcome = prev.merge(r); // sheet still open: fold this gap into it
    } else if (r.showWelcomeBack || (force && _s.pendingOffline > 0)) {
      _welcome = r;
    } else {
      Offline.settle(_s, r);
    }
    _publish(Simulator.step(_s, 0));
    save();
  }

  GameView _view(SimSnapshot snap, [double dt = 0]) {
    final a = snap.forChip(_s.activeChip);
    final raw = a == null ? RigStatus.balance : Status.of(a);
    return GameView(s: _s, snap: snap, status: _debouncer.update(raw, dt), rev: ++_rev, welcome: _welcome);
  }

  void _publish(SimSnapshot snap, [double dt = 0]) => state = _view(snap, dt);

  /// One online tick. Uses real elapsed time (so throttled timers do not lose time);
  /// a long gap (app suspended) goes through the offline catch-up instead.
  void tick() {
    final now = _now();
    final wall = (now - _s.lastSeenMs) / 1000.0;
    if (wall > Balance.onlineGapSeconds) {
      _catchUp();
      return;
    }
    final dt = wall.clamp(_dt, Balance.onlineGapSeconds);
    final snap = Simulator.step(_s, dt);
    _s.lastSeenMs = now;
    _sinceSave += dt;
    if (_sinceSave >= Balance.autosaveSeconds) save();
    _publish(snap, dt);
  }

  /// App went to background: save and stop ticking (section 7.1).
  Future<void> pause() {
    _timer?.cancel();
    _timer = null;
    return save();
  }

  /// App came back: catch up the time away, then tick again.
  void resume() {
    if (_timer != null) return;
    _catchUp();
    if (_autoStart) _startTimer();
  }

  /// Take the offline money; [multiplier] 2 for the free AMBIL ×2.
  double claimOffline({double multiplier = 1}) {
    final got = Offline.claim(_s, multiplier: multiplier);
    _welcome = null;
    _changed();
    return got;
  }

  /// Re-run a zero-length step so the UI sees the result of an action at once.
  void _changed({bool persist = true}) {
    _publish(Simulator.step(_s, 0));
    if (persist) save();
  }

  Future<void> save() {
    _sinceSave = 0;
    return _repo.save(_s);
  }

  // --- actions ---

  bool buy(UpgradeId id) {
    final ok = Actions.buyUpgrade(_s, _s.activeChip, id);
    if (ok) _changed();
    return ok;
  }

  void selectCluster(int i) {
    Actions.selectCluster(_s, _s.activeChip, i);
    _changed(persist: false);
  }

  void nextCluster() {
    final c = _s.chips[_s.activeChip];
    selectCluster((c.selectedCluster + 1) % c.clusters.length);
  }

  void chooseJob(int step, int option, {int? chip}) {
    if (Actions.chooseJob(_s, chip ?? _s.activeChip, step, option)) _changed();
  }

  /// Open chip [i] in the Rig screen (only built chips).
  void setActiveChip(int i) {
    if (i < 0 || i >= _s.chips.length || !_s.chips[i].unlocked) return;
    _s.activeChip = i;
    _debouncer.reset();
    _changed(persist: false);
  }

  /// Pay the socket and start the build timer of the next chip (6.8).
  bool startBuild() {
    final ok = Actions.startBuild(_s, state.incomePerSec * 60);
    if (ok) _changed();
    return ok;
  }

  double claimMoney(int i) {
    final v = Shop.claimMoney(_s, i, state.incomePerSec);
    _changed();
    return v;
  }

  int claimGems(int i) {
    final g = Shop.claimGems(_s, i);
    _changed();
    return g;
  }

  void fillBoosts() {
    Shop.fillBoosts(_s);
    _changed();
  }

  void addBoost(BoostType t) {
    Actions.addBoost(_s, t);
    _changed();
  }
}

final gameProvider = NotifierProvider<GameController, GameView>(GameController.new);
