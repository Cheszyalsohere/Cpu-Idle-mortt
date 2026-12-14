import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/balance.dart';
import '../core/economy/unlimited.dart';
import '../core/economy/bulk.dart';
import '../core/economy/actions.dart';
import '../core/economy/cards.dart';
import '../core/economy/prestige.dart';
import '../core/economy/goals.dart';
import '../core/economy/shop.dart';
import '../core/economy/stress.dart';
import '../core/models/collection.dart';
import '../core/models/game_state.dart';
import '../core/models/prestige.dart';
import '../core/models/research.dart';
import '../core/models/stress.dart';
import '../core/models/upgrade.dart';
import '../core/sim/bench.dart';
import '../core/sim/bug_bounty.dart';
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
    this.bugVisible = false,
    this.minuteTok = 0,
    this.minuteSeconds = 0,
    this.goalsDone = const [],
  });
  final GameState s;
  final SimSnapshot snap;

  /// Debounced status of the active chip (6.12).
  final RigStatus status;
  final int rev;

  /// Offline result waiting for the Welcome back sheet (section 7), null when none.
  final OfflineResult? welcome;

  /// Bug Bounty icon showing in the rig (6.11).
  final bool bugVisible;

  /// Tokens served so far in the current online minute (Bench modal).
  final double minuteTok;
  final double minuteSeconds;

  /// Goals finished by the update that produced this view (for a toast).
  final List<(GoalDef, int)> goalsDone;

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
  double _sinceAuto = 0;
  OfflineResult? _welcome;
  final _bug = BugBounty();
  final _bench = BenchTracker();
  final _goalsDone = <(GoalDef, int)>[];
  int _modals = 0;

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
    _bench.reset(); // an offline gap breaks the online minute
    _goalsDone.addAll(Goals.onEvents(_s, r.events));
    _publish(Simulator.step(_s, 0));
    save();
  }

  GameView _view(SimSnapshot snap, [double dt = 0]) {
    final a = snap.forChip(_s.activeChip);
    final raw = a == null ? RigStatus.balance : Status.of(a);
    final done = List.of(_goalsDone);
    _goalsDone.clear();
    return GameView(
      s: _s,
      snap: snap,
      status: _debouncer.update(raw, dt),
      rev: ++_rev,
      welcome: _welcome,
      bugVisible: _bug.visible,
      minuteTok: _bench.tok,
      minuteSeconds: _bench.seconds,
      goalsDone: done,
    );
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
    _s.clockMs = now - dt * 1000; // step advances it to now
    final snap = Simulator.step(_s, dt);
    _s.lastSeenMs = now;
    _bench.add(_s, snap, dt, now);
    _bug.tick(dt, blocked: _modals > 0 || _welcome != null);
    _goalsDone
      ..addAll(Goals.onEvents(_s, snap.events))
      ..addAll(Goals.onTick(_s, snap.incomePerMin));
    _sinceSave += dt;
    _sinceAuto += dt;
    if (_sinceAuto >= Balance.autoTunerEverySeconds) {
      _sinceAuto = 0;
      if (Prestige.autoUpgrade(_s, snap) > 0) _sinceSave = Balance.autosaveSeconds;
    }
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

  bool buy(UpgradeId id, [BuyMode mode = const BuyMode.count(1)]) {
    final n = Bulk.buy(_s, _s.activeChip, id, mode);
    for (var i = 0; i < n; i++) {
      _goalsDone.addAll(Goals.onBuy(_s, id));
    }
    if (n > 0) _changed();
    return n > 0;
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

  // --- research (6.7) ---

  bool startResearch(ResearchId id, [BuyMode mode = const BuyMode.count(1)]) {
    final target = Bulk.researchTarget(_s.research.level(id), Balance.researchMaxLevel, mode);
    final ok = Actions.startResearch(_s, id, target: target);
    if (ok) {
      _goalsDone.addAll(Goals.onResearchStarted(_s));
      _changed();
    }
    return ok;
  }

  /// Toko: one minute of unlimited money.
  void activateUnlimited() {
    Unlimited.activate(_s);
    _changed();
  }

  bool unlockResearchSlot() {
    final ok = Actions.unlockResearchSlot(_s);
    if (ok) _changed();
    return ok;
  }

  /// Finish a running research now with gems (it completes on the next tick).
  bool rushResearch(ResearchId id) {
    final ok = Actions.rushResearch(_s, id);
    if (ok) _changed();
    return ok;
  }

  /// Finish the chip build now with gems.
  bool rushBuild() {
    final ok = Actions.rushBuild(_s);
    if (ok) _changed();
    return ok;
  }

  // --- bug bounty (6.11) ---

  /// The bug icon was tapped: it disappears and the bounty is fixed at today's income.
  double tapBug() {
    _bug.take();
    _changed(persist: false);
    return BugBounty.bounty(state.incomePerSec);
  }

  /// Tests: make the bug icon appear now.
  @visibleForTesting
  void debugShowBug() {
    _bug.showNow();
    _changed(persist: false);
  }

  void claimBug(double bounty) {
    _s.cash += bounty;
    _s.earn(bounty);
    _changed();
  }

  /// Modals call these so no bug appears while one is open.
  void modalOpened() => _modals++;
  void modalClosed() => _modals = (_modals - 1).clamp(0, 1 << 20);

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

  /// Asisten Rig quiz: a right answer pays [Balance.quizGems].
  void quizReward() {
    _s.gems += Balance.quizGems;
    _changed();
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

  // --- stress test (6.17) ---

  /// Pays a finished Stress Test run into the player's state.
  StressReward finishStress(StressScenario sc, StressResult r, {required bool daily}) {
    final reward = StressRules.apply(_s, sc, r, day: StressRules.day(DateTime.fromMillisecondsSinceEpoch(_now())), daily: daily);
    _changed();
    return reward;
  }

  // --- model release (6.16) ---

  /// Releases the model; returns the P gained (0 if not allowed).
  double releaseModel() {
    final g = Prestige.release(_s);
    if (g > 0) {
      _debouncer.reset();
      _changed();
    }
    return g;
  }

  bool buyPrestige(PrestigeId id) {
    final ok = Prestige.buy(_s, id);
    if (ok) _changed();
    return ok;
  }

  void setAutoUpgrade(bool on) {
    _s.prestige.autoUpgrade = on;
    _changed();
  }

  // --- collection (6.15) ---

  final _rng = math.Random();

  List<CardDraw> openPack(PackKind kind) {
    final d = Cards.openPack(_s, kind, _rng);
    _changed();
    return d;
  }

  /// Headhunt candidates; created on first look. Safe to call during build: it only
  /// fills the list (saved with the next autosave) and does not notify listeners.
  List<String> headhunt() {
    if (_s.collection.headhunt.isEmpty) Cards.refreshHeadhunt(_s, _rng);
    return _s.collection.headhunt;
  }

  void refreshHeadhunt() {
    Cards.refreshHeadhunt(_s, _rng);
    _changed();
  }

  CardDraw? hire(int i) {
    final d = Cards.hire(_s, i, _rng);
    if (d != null) _changed();
    return d;
  }

  void assignCrew(int chip, CrewSlot slot, String? id) {
    if (Cards.assign(_s, chip, slot, id)) _changed();
  }

  void setSquad(int i, String? id) {
    if (Cards.setSquad(_s, i, id)) _changed();
  }

  void setAutoCrew(int chip, bool on) {
    Cards.setAuto(_s, chip, on);
    _changed();
  }
}

final gameProvider = NotifierProvider<GameController, GameView>(GameController.new);
