// Locations after 2nm (CLAUDE.md 6.18). M14a: GPU Board with a shared VRAM pool.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/balance.dart';
import 'package:silicon_rise/core/economy/actions.dart';
import 'package:silicon_rise/core/economy/costs.dart';
import 'package:silicon_rise/core/economy/preview.dart';
import 'package:silicon_rise/core/models/cluster_state.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/upgrade.dart';
import 'package:silicon_rise/core/sim/pipeline.dart';
import 'package:silicon_rise/core/sim/simulator.dart';
import 'package:silicon_rise/core/sim/status.dart';
import 'package:silicon_rise/core/sim/daylight.dart';
import 'package:silicon_rise/core/sim/offline.dart';

const gpu = 4;

GameState withGpu() {
  final s = GameState.newGame();
  for (var i = 0; i <= gpu; i++) {
    s.chips[i].unlocked = true;
  }
  s.cash = 1e15;
  return s;
}

void main() {
  group('Server Rack', serverRackTests);
  group('Server Rack fixes', rackFixTests);
  group('Data Hall', dataHallTests);

  test('GPU Board is the fifth node and a location', () {
    expect(NodeType.values[gpu], NodeType.gpu);
    expect(NodeType.gpu.isLocation, isTrue);
    expect(NodeType.n2.isLocation, isFalse);
    expect(GameState.newGame().chips, hasLength(NodeType.values.length));
    expect(GameState.newGame().collection.chipCrew, hasLength(NodeType.values.length));
  });

  test('VRAM pool is split by compute share and sums to the pool', () {
    final s = withGpu();
    final c = s.chips[gpu]
      ..clusters.clear()
      ..clusters.addAll([ClusterState(cores: 16), ClusterState(cores: 8)]);
    final cap = Pipeline.capacity(c, s, throttled: false);
    final pool = Pipeline.vramTok(c, s);
    expect(cap.clusters[0].hbmTok + cap.clusters[1].hbmTok, closeTo(pool, 1e-6));
    expect(cap.clusters[0].hbmTok / cap.clusters[1].hbmTok, closeTo(2, 1e-9));
  });

  test('adding a GPU without VRAM gives each GPU a smaller share', () {
    final s = withGpu();
    final c = s.chips[gpu];
    c.clusters[0].cores = 16;
    final before = Pipeline.capacity(c, s, throttled: false).clusters[0].hbmTok;
    s.activeChip = gpu;
    expect(Actions.buyUpgrade(s, gpu, UpgradeId.clusterSlot), isTrue);
    final after = Pipeline.capacity(c, s, throttled: false).clusters[0].hbmTok;
    expect(after, lessThan(before));
  });

  test('Memory on a GPU Board upgrades the pool, board-wide; no NPU', () {
    final s = withGpu();
    final c = s.chips[gpu];
    expect(Costs.clusterScoped(c, UpgradeId.memory), isFalse);
    expect(Costs.clusterScoped(s.chips[0], UpgradeId.memory), isTrue);
    final pool = Pipeline.vramTok(c, s);
    expect(Actions.buyUpgrade(s, gpu, UpgradeId.memory), isTrue);
    expect(c.vramLv, 1);
    expect(c.clusters[0].hbmLv, 0);
    expect(Pipeline.vramTok(c, s), closeTo(pool * Balance.vramGrowth, 1e-6));
    expect(Preview.of(s, gpu, UpgradeId.memory).next, closeTo(pool * Balance.vramGrowth * Balance.vramGrowth, 1e-6));
    for (var i = 0; i < 3; i++) {
      Actions.buyUpgrade(s, gpu, UpgradeId.clusterSlot);
    }
    expect(c.clusters, hasLength(4));
    expect(Costs.isAvailable(c, UpgradeId.npu), isFalse);
  });

  test('GPU Board builds after 2nm with jobs + income + price, and earns', () {
    final s = GameState.newGame()..cash = 1e9;
    for (var i = 0; i < 4; i++) {
      s.chips[i].unlocked = true;
    }
    expect(Actions.nextChip(s), gpu);
    expect(Actions.canBuild(s, 1e9), isFalse, reason: '2nm jobs not done');
    s.chips[3].contractIndex = Balance.jobsPerChip;
    expect(Actions.canBuild(s, 1e6), isFalse, reason: 'income too low');
    expect(Actions.canBuild(s, Balance.spec(NodeType.gpu).unlockIncomePerMin), isFalse, reason: 'cannot afford the socket');
    s.cash = Balance.spec(NodeType.gpu).socketPrice;
    expect(Actions.startBuild(s, Balance.spec(NodeType.gpu).unlockIncomePerMin), isTrue);
    Simulator.step(s, 24 * 3600 + 1);
    expect(s.chips[gpu].unlocked, isTrue);
    final snap = Simulator.step(s, 1);
    expect(snap.forChip(gpu)!.incomePerSec, greaterThan(0));
  });

  test('an old 4-chip save gets a locked GPU Board', () {
    final s = GameState.newGame();
    final j = s.toJson();
    j['chips'] = (j['chips'] as List).take(4).toList();
    final r = GameState.fromJson(j);
    expect(r.chips, hasLength(NodeType.values.length));
    expect(r.chips[gpu].node, NodeType.gpu);
    expect(r.chips[gpu].unlocked, isFalse);
  });
}

GameState withRack() {
  final s = withGpu();
  s.chips[5].unlocked = true;
  return s;
}

void serverRackTests() {
  const rack = 5;

  test('Server Rack: 6 servers × 8 GPUs, NIC + Switch only here', () {
    final s = withRack();
    final c = s.chips[rack];
    expect(c.node, NodeType.rack);
    expect(Costs.maxLevel(c, UpgradeId.clusterSlot), 5);
    expect(Costs.maxLevel(c, UpgradeId.cores), 8 - Balance.startCores);
    expect(Costs.isAvailable(c, UpgradeId.nic), isTrue);
    expect(Costs.isAvailable(s.chips[0], UpgradeId.nic), isFalse);
    expect(Costs.isAvailable(s.chips[gpu], UpgradeId.netSwitch), isFalse);
    expect(Costs.isAvailable(c, UpgradeId.npu), isFalse);
    expect(Preview.tabVisible(s, rack, UpgradeTab.network), isTrue);
    expect(Preview.tabVisible(s, 0, UpgradeTab.network), isFalse);
  });

  test('network cap = min(Σ NIC, switch) / crossShare and becomes the bottleneck', () {
    final s = withRack();
    final c = s.chips[rack];
    c.contractIndex = 6;
    c.uplinkLv = 30;
    c.clusters
      ..clear()
      ..addAll([for (var i = 0; i < 3; i++) ClusterState(cores: 8, clockLv: 10)]);
    const nic = 3 * Balance.nicBase;
    expect(Pipeline.netTok(c, s), closeTo(math.min(nic, Balance.switchBase) / Balance.crossShare, 1e-6));
    final cap = Pipeline.capacity(c, s, throttled: false);
    expect(cap.serviceTok, closeTo(cap.netTok, 1e-6));
    expect(Pipeline.bottleneck(cap), Bottleneck.network);

    // Switch is the tighter one here, so more NIC does nothing but a bigger switch helps.
    final before = cap.netTok;
    for (final cl in c.clusters) {
      cl.nicLv = 5;
    }
    expect(Pipeline.netTok(c, s), closeTo(before, 1e-6));
    expect(Actions.buyUpgrade(s, rack, UpgradeId.netSwitch), isTrue);
    expect(Pipeline.netTok(c, s), greaterThan(before));
  });

  test('a fresh rack is fine: network only bites once servers fill up', () {
    final s = withRack();
    final c = s.chips[rack];
    final cap = Pipeline.capacity(c, s, throttled: false);
    expect(cap.netTok, greaterThan(cap.clusterTokCap));
  });
}

void rackFixTests() {
  test('the badge and auto-upgrade point at the tighter of NIC and Switch', () {
    final s = withRack();
    final c = s.chips[5];
    c.clusters
      ..clear()
      ..addAll([for (var i = 0; i < 3; i++) ClusterState(cores: 8)]);
    expect(Status.fixesFor(RigStatus.network, c).first, UpgradeId.netSwitch);
    c.switchLv = 20;
    expect(Status.fixesFor(RigStatus.network, c).first, UpgradeId.nic);
  });
}

/// Local midnight of a fixed day, so hours are the phone's local hours.
double localMs(int hour) => DateTime(2026, 6, 1, hour).millisecondsSinceEpoch.toDouble();

GameState withHall() {
  final s = withRack();
  s.chips[6].unlocked = true;
  return s;
}

void dataHallTests() {
  const hall = 6;

  test('sun and outside temperature by hour', () {
    expect(Daylight.sun(3), 0);
    expect(Daylight.sun(20), 0);
    expect(Daylight.sun(12), closeTo(1, 1e-9));
    expect(Daylight.sun(9), closeTo(math.sin(math.pi / 4), 1e-9));
    expect(Daylight.outsideTemp(15), closeTo(34, 1e-9));
    expect(Daylight.outsideTemp(3), closeTo(18, 1e-9));
    expect(Daylight.hour(localMs(14)), closeTo(14, 1e-9));
  });

  test('Data Hall: grid + solar by day, solar gone at night, chiller weaker in the afternoon', () {
    final s = withHall();
    final c = s.chips[hall];
    expect(Costs.isAvailable(c, UpgradeId.fan), isFalse);
    expect(Costs.isAvailable(c, UpgradeId.chiller), isTrue);
    expect(Costs.isAvailable(s.chips[0], UpgradeId.solar), isFalse);
    s.clockMs = localMs(12);
    final noon = Pipeline.capacity(c, s, throttled: false);
    expect(noon.solarW, closeTo(Balance.solarBaseW, 1e-6));
    expect(noon.psuCap, closeTo(Pipeline.gridW(c) + Balance.solarBaseW, 1e-6));
    s.clockMs = localMs(2);
    final night = Pipeline.capacity(c, s, throttled: false);
    expect(night.solarW, 0);
    expect(night.psuCap, closeTo(Pipeline.gridW(c), 1e-6), reason: 'empty battery');
    expect(night.coolingCap, greaterThan(noon.coolingCap), reason: 'cool night air');
  });

  test('battery charges from solar surplus and carries the night', () {
    final s = withHall();
    final c = s.chips[hall];
    c.batteryLv = 4;
    s.clockMs = localMs(10);
    for (var i = 0; i < 6 * 60; i++) {
      Simulator.step(s, 10);
    }
    expect(c.batteryWs, greaterThan(0));
    final full = c.batteryWs;
    // Into the night with more load than the grid alone.
    c.clusters[0].cores = 8;
    s.clockMs = localMs(22);
    final cap = Pipeline.capacity(c, s, throttled: false);
    expect(cap.watts, greaterThan(Pipeline.gridW(c)));
    expect(cap.batteryW, greaterThan(0));
    Simulator.step(s, 60);
    expect(c.batteryWs, lessThan(full));
  });

  test('offline through a night matches online within 2%', () {
    GameState make() {
      final s = withHall();
      final c = s.chips[hall];
      c.clusters[0].cores = 6;
      c.batteryLv = 3;
      c.solarLv = 2;
      c.uplinkLv = 40;
      for (var i = 0; i < 4; i++) {
        s.chips[i].unlocked = false;
      }
      s.chips[gpu].unlocked = false;
      s.chips[5].unlocked = false;
      s.lastSeenMs = localMs(16).toInt();
      s.clockMs = localMs(16);
      return s;
    }

    final online = make();
    final cash0 = online.cash;
    for (var i = 0; i < 8 * 3600; i++) {
      Simulator.step(online, 1);
    }
    final offline = make();
    Offline.catchUp(offline, localMs(24).toInt());
    final a = online.cash - cash0, b = offline.pendingOffline;
    expect(b, greaterThan(0));
    expect((a - b).abs() / a, lessThan(0.02), reason: 'online $a vs offline $b');
  });
}
