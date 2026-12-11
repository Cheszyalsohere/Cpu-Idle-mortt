import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/balance.dart';
import '../core/economy/actions.dart';
import '../core/economy/shop.dart';
import '../core/models/game_state.dart';
import '../core/models/upgrade.dart';
import '../core/sim/simulator.dart';
import '../core/sim/status.dart';
import '../data/save_repository.dart';

/// What the UI reads each tick. [rev] changes every update so watchers rebuild.
class GameView {
  const GameView({required this.s, required this.snap, required this.status, required this.rev});
  final GameState s;
  final SimSnapshot snap;

  /// Debounced status of the active chip (6.12).
  final RigStatus status;
  final int rev;

  ChipSnapshot? get active => snap.forChip(s.activeChip);
  double get incomePerSec => snap.incomePerSec;
}

/// Runs the sim at 10 Hz, applies player actions, autosaves (CLAUDE.md 5, 12 M2).
class GameController extends Notifier<GameView> {
  GameController({SaveRepository? repo, bool autoStart = true})
      : _repo = repo ?? SaveRepository(),
        _autoStart = autoStart;

  final SaveRepository _repo;
  final bool _autoStart;
  late GameState _s;
  final _debouncer = StatusDebouncer(holdSeconds: Balance.statusHoldSeconds);
  Timer? _timer;
  int _rev = 0;
  double _sinceSave = 0;

  static const _dt = 1 / Balance.tickHz;

  GameState get raw => _s;

  @override
  GameView build() {
    _s = GameState.newGame(nowMs: DateTime.now().millisecondsSinceEpoch);
    ref.onDispose(() => _timer?.cancel());
    if (_autoStart) {
      _timer = Timer.periodic(const Duration(milliseconds: 1000 ~/ Balance.tickHz), (_) => tick(_dt));
      _loadSave();
    }
    return _view(Simulator.step(_s, 0));
  }

  Future<void> _loadSave() async {
    final saved = await _repo.load();
    if (saved == null) return;
    // Offline catch-up + Welcome back arrive in M5; for now resume where we left.
    saved.lastSeenMs = DateTime.now().millisecondsSinceEpoch;
    _s = saved;
    _debouncer.reset();
    _publish(Simulator.step(_s, 0));
  }

  GameView _view(SimSnapshot snap, [double dt = 0]) {
    final a = snap.forChip(_s.activeChip);
    final raw = a == null ? RigStatus.balance : Status.of(a);
    return GameView(s: _s, snap: snap, status: _debouncer.update(raw, dt), rev: ++_rev);
  }

  void _publish(SimSnapshot snap, [double dt = 0]) => state = _view(snap, dt);

  void tick(double dt) {
    final snap = Simulator.step(_s, dt);
    _sinceSave += dt;
    if (_sinceSave >= Balance.autosaveSeconds) save();
    _publish(snap, dt);
  }

  /// Re-run a zero-length step so the UI sees the result of an action at once.
  void _changed({bool persist = true}) {
    _publish(Simulator.step(_s, 0));
    if (persist) save();
  }

  Future<void> save() {
    _sinceSave = 0;
    _s.lastSeenMs = DateTime.now().millisecondsSinceEpoch;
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

  void chooseJob(int step, int option) {
    if (Actions.chooseJob(_s, _s.activeChip, step, option)) _changed();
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
