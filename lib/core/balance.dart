// All balancing numbers live here (CLAUDE.md section 6). Pure Dart.
//
// Values are starting points; tune them via balance_sim_test.dart (M9).

/// Chips (n7..n2), then locations after 2nm (6.18).
enum NodeType { n7, n5, n3, n2, gpu, rack, hall }

extension NodeTypeLabel on NodeType {
  String get label => const ['7NM', '5NM', '3NM', '2NM', 'GPU', 'RACK', 'HALL'][index];

  /// A location (6.18) rather than a chip socket.
  bool get isLocation => index >= NodeType.gpu.index;

  /// GPUs share one VRAM pool instead of per-cluster HBM.
  bool get sharedVram => this == NodeType.gpu;

  /// Letter for this node's "clusters" (C1, G1, ...).
  String get unitPrefix => switch (this) {
        NodeType.gpu => 'G',
        NodeType.rack => 'S',
        NodeType.hall => 'R',
        _ => 'C',
      };

  /// Servers talk over NICs and a switch (6.18 Server Rack).
  bool get hasNetwork => this == NodeType.rack;

  /// Building power (grid + solar + battery) and a chiller that follow the phone clock (6.18 Data Hall).
  bool get isHall => this == NodeType.hall;

  /// What one "cluster" of this node is called on cards.
  String get unitName => switch (this) {
        NodeType.gpu => 'GPU',
        NodeType.rack => 'SERVER',
        NodeType.hall => 'ROW',
        _ => 'CLUSTER',
      };

  /// What one "core" of this node is called.
  String get fillName => switch (this) {
        NodeType.gpu => 'SM',
        NodeType.rack => 'GPU',
        NodeType.hall => 'rack',
        _ => 'core',
      };

  /// Long name for Board and build cards.
  String get longName => isLocation ? const {'GPU': 'GPU BOARD', 'RACK': 'SERVER RACK', 'HALL': 'DATA HALL'}[label]! : label;
}

/// Per-node constants (6.5, 6.8, 6.9, 6.10).
class NodeSpec {
  const NodeSpec({
    required this.tokPerReq,
    required this.tokPerCoreGHz,
    required this.hbmBase,
    required this.wPerCore,
    required this.psuBase,
    required this.coolBase,
    required this.tempLimit,
    required this.billingPerTok,
    required this.baseDemand,
    required this.uplinkBase,
    required this.costMult,
    required this.clockStep,
    required this.npuBase,
    required this.jobBase,
    required this.unlockIncomePerMin,
    required this.socketPrice,
    required this.buildSeconds,
    this.maxClusters = 4,
    this.maxCores = 16,
  });

  final int tokPerReq;
  final double tokPerCoreGHz;
  final double hbmBase;
  final double wPerCore;
  final double psuBase;
  final double coolBase;
  final double tempLimit;
  final double billingPerTok;
  final double baseDemand;
  final double uplinkBase;
  final double costMult;

  /// "Clusters" per unit and "cores" per cluster (servers × GPUs in a rack).
  final int maxClusters;
  final int maxCores;

  /// GHz added per clock level.
  final double clockStep;
  final double npuBase;

  /// Requests needed for job 0 on this node; job i needs jobBase * jobGrowth^i.
  final double jobBase;

  /// Requirements to build THIS node (ignored for 7nm, which starts unlocked).
  final double unlockIncomePerMin;
  final double socketPrice;
  final double buildSeconds;
}

abstract final class Balance {
  static const startCash = 50.0;
  static const startCores = 2;
  static const newClusterCores = 2;
  static const maxCores = 16;
  static const maxClusters = 4;
  static const baseFans = 2;
  static const maxFans = 8;

  static const nodes = <NodeType, NodeSpec>{
    NodeType.n7: NodeSpec(
      tokPerReq: 7,
      tokPerCoreGHz: 6,
      hbmBase: 60,
      wPerCore: 60,
      psuBase: 1000,
      coolBase: 520,
      tempLimit: 83,
      billingPerTok: 0.05,
      baseDemand: 8,
      uplinkBase: 10,
      costMult: 1,
      clockStep: 0.10,
      npuBase: 20,
      jobBase: 500,
      unlockIncomePerMin: 0,
      socketPrice: 0,
      buildSeconds: 0,
    ),
    NodeType.n5: NodeSpec(
      tokPerReq: 6,
      tokPerCoreGHz: 14,
      hbmBase: 160,
      wPerCore: 45,
      psuBase: 4000,
      coolBase: 1600,
      tempLimit: 85,
      billingPerTok: 0.3,
      baseDemand: 80,
      uplinkBase: 100,
      costMult: 80,
      clockStep: 0.10,
      npuBase: 60,
      jobBase: 1500,
      unlockIncomePerMin: 11000,
      socketPrice: 40000,
      buildSeconds: 20 * 60,
    ),
    NodeType.n3: NodeSpec(
      tokPerReq: 5,
      tokPerCoreGHz: 32,
      hbmBase: 420,
      wPerCore: 32,
      psuBase: 15000,
      coolBase: 6000,
      tempLimit: 88,
      billingPerTok: 1.75,
      baseDemand: 900,
      uplinkBase: 1100,
      costMult: 8e3,
      clockStep: 0.10,
      npuBase: 180,
      jobBase: 30000,
      unlockIncomePerMin: 3e5,
      socketPrice: 5e6,
      buildSeconds: 6 * 3600,
    ),
    NodeType.n2: NodeSpec(
      tokPerReq: 4,
      tokPerCoreGHz: 75,
      hbmBase: 1100,
      wPerCore: 24,
      psuBase: 60000,
      coolBase: 25000,
      tempLimit: 90,
      billingPerTok: 10.0,
      baseDemand: 10000,
      uplinkBase: 12000,
      costMult: 6e5,
      clockStep: 0.10,
      npuBase: 600,
      jobBase: 4e5,
      unlockIncomePerMin: 7e6,
      socketPrice: 4e8,
      buildSeconds: 24 * 3600,
    ),
    NodeType.gpu: NodeSpec(
      tokPerReq: 4,
      tokPerCoreGHz: 180,
      hbmBase: 0, // shared VRAM pool instead (vramBase)
      wPerCore: 20,
      psuBase: 200000,
      coolBase: 80000,
      tempLimit: 88,
      billingPerTok: 60.0,
      baseDemand: 120000,
      uplinkBase: 140000,
      costMult: 1e8,
      clockStep: 0.10,
      npuBase: 0,
      jobBase: 1e7,
      unlockIncomePerMin: 1.6e8,
      socketPrice: 3e10,
      buildSeconds: 24 * 3600,
    ),
    NodeType.rack: NodeSpec(
      tokPerReq: 3,
      tokPerCoreGHz: 900,
      hbmBase: 20000,
      wPerCore: 90,
      psuBase: 2e6,
      coolBase: 8e5,
      tempLimit: 85,
      billingPerTok: 400.0,
      baseDemand: 1.5e6,
      uplinkBase: 1.8e6,
      costMult: 3e9,
      clockStep: 0.10,
      npuBase: 0,
      jobBase: 2e7,
      unlockIncomePerMin: 5e8,
      socketPrice: 2e11,
      buildSeconds: 2 * 86400,
      maxClusters: 6,
      maxCores: 8,
    ),
    NodeType.hall: NodeSpec(
      tokPerReq: 3,
      tokPerCoreGHz: 5000,
      hbmBase: 1e5,
      wPerCore: 450,
      psuBase: 800, // grid
      coolBase: 1500, // chiller at 25 °C outside
      tempLimit: 70, // throttles once heat > chiller capacity
      billingPerTok: 2500.0,
      baseDemand: 2e7,
      uplinkBase: 2.4e7,
      costMult: 1e11,
      clockStep: 0.10,
      npuBase: 0,
      jobBase: 1e8,
      unlockIncomePerMin: 1.8e10,
      socketPrice: 2.5e13,
      buildSeconds: 3 * 86400,
      maxClusters: 8,
      maxCores: 8,
    ),
  };

  static NodeSpec spec(NodeType n) => nodes[n]!;

  /// Number of chip sockets on the first board (7nm..2nm).
  static const chipSockets = 4;

  // --- 6.18 GPU Board: shared VRAM pool ---
  static const vramBase = 16000.0;
  static const vramGrowth = 1.25;

  // --- 6.18 Server Rack: network ---
  /// Share of tokens that must cross between servers.
  static const crossShare = 0.35;
  static const nicBase = 1500.0;
  static const nicGrowth = 1.25;
  static const switchBase = 2500.0;
  static const switchGrowth = 1.25;

  // --- 6.18 Data Hall: grid + solar + battery, chiller; follows the phone clock ---
  /// Grid power uses the PSU upgrade (×1.20/lv) on the node's psuBase.
  static const solarBaseW = 1200.0;
  static const solarGrowth = 1.25;
  static const batteryBaseWh = 1500.0;
  static const batteryGrowth = 1.40;

  /// Battery can deliver its full charge in this many hours (C/2).
  static const batteryHours = 2.0;
  static const chillerGrowth = 1.30;

  /// Chiller loses 2% capacity per °C of outside air above 25 °C.
  static const chillerPerDegree = 0.02;
  static const chillerRefTemp = 25.0;

  // --- 6.1 pipeline ---
  static const demandGrowthPerJob = 1.45; // legacy: users no longer grow with jobs

  // --- Users follow the rig (6.1 reworked): mean = max(baseDemand, rig req/s × ratio) × traffic ---
  static const demandRatio = 1.6;
  static const trafficWave = 0.18;
  static const trafficWavePeriod = 420.0;
  static const trafficRipple = 0.10;
  static const trafficRipplePeriod = 97.0;
  static const trafficWindow = 40.0;
  static const trafficBurstChance = 0.3;
  static const trafficBurstMin = 1.6;
  static const trafficBurstMax = 3.0;
  static const trafficBurstDecay = 6.0;
  static const trafficLullChance = 0.05;
  static const trafficLull = 0.55;
  static const uplinkGrowth = 1.25;
  static const clockBaseGHz = 1.0;
  static const hbmGrowth = 1.25;
  static const psuGrowth = 1.30;
  static const coolingPerFan = 0.25;
  static const tempBase = 30.0;
  static const tempScale = 40.0;
  static const radiatorStep = 3.0; // legacy: Radiator is gone, levels move to Fan on load

  /// After 8 fans, every Fan level spins them faster: cooling ×1.10.
  static const fanSpeedGrowth = 1.20;
  static const throttleHysteresis = 8.0;
  static const throttleFactor = 0.55;

  // --- 6.2 queue ---
  /// Seconds for the chip temperature to close ~63% of the gap to its target.
  static const tempTau = 8.0;

  /// Rushing a research or a chip build with gems: 1 gem per this many seconds left (min 1).
  static const rushSecondsPerGem = 300.0;

  /// Every upgrade price is multiplied by this (all upgrades felt too expensive).
  static const upgradePriceMult = 0.3;

  /// Asisten Rig quiz: gems per right answer.
  static const quizGems = 3;

  static const queueBase = 8;
  /// Uplink and Antrean are one upgrade: every Uplink level also adds this many queue slots.
  static const queueStep = 1;

  // --- 6.3 money / jobs ---
  static const jobCompletionBonusSeconds = 120.0;
  static const jobsPerChip = 10;
  static const jobGrowth = 1.9;

  /// Zero-based job steps that are a choice between two jobs ("ATAU").
  static const jobChoiceSteps = {2, 4, 6, 8};

  // --- 6.10 NPU ---
  static const aiShare = 0.30;
  static const npuGrowth = 1.12;

  // --- 6.14 boosts ---
  static const boostAddSeconds = 5 * 60.0;
  static const boostMaxSeconds = 60 * 60.0;
  static const incomeBoostMult = 2.0;
  static const jobsBoostMult = 2.0;

  // --- 7 offline ---
  static const offlineBaseCapSeconds = 8 * 3600.0;
  static const offlineMaxCapSeconds = 24 * 3600.0;
  static const offlineWindowStepSeconds = 30 * 60.0;
  static const offlineStepSeconds = 60.0;
  static const welcomeBackMinSeconds = 60.0;

  // --- 6.7 research ---
  static const researchMaxLevel = 50;
  static const researchCostGrowth = 1.2;
  static const researchTimeGrowth = 1.08;
  static const researchSlotGemCost = [0, 30, 150, 400, 1000]; // slot 1..5
  static const researchSpeedMaxReduction = 0.40;

  // --- 6.11 bug bounty ---
  static const bugMinIntervalSeconds = 3 * 60.0;
  static const bugMaxIntervalSeconds = 8 * 60.0;
  static const bugVisibleSeconds = 60.0;
  static const bugBountySeconds = 15 * 60.0;
  static const bugMinBounty = 500.0;

  // --- 6.13 bench ---
  static const benchWindowSeconds = 60.0;
  static const benchScale = 10.0;

  // --- goals ---
  static const goalBaseGems = 5;
  static const goalGemsStep = 1;
  static const goalMaxGems = 40;

  // --- 6.12 status monitor ---
  /// A stage is flagged only when it is below this share of the next stage (else BALANCE).
  static const statusSlack = 0.8;
  static const statusHoldSeconds = 3.0;

  // --- 8.6 free shop ---
  static const shopGemPacks = [50, 500, 5000];

  /// Money packs: seconds of total income, with a floor.
  /// Money packs: seconds of total income. The last one is 100× the income per minute shown on top.
  /// Toko: unlimited money lasts this long.
  static const unlimitedSeconds = 60.0;

  /// Cash shown while unlimited money runs (refilled every step).
  static const unlimitedCash = 1e300;

  static const shopMoneySeconds = [5 * 60.0, 3600.0, 4 * 3600.0, 100 * 60.0, 10000 * 60.0, 0.0, 0.0, 0.0];
  static const shopMoneyMin = [1e3, 1e4, 1e5, 5e4, 5e6, 1e14, 1e18, 1e24];
  static const shopMoneyLabels = ['5 MNT INCOME', '1 JAM INCOME', '4 JAM INCOME', '100× INCOME/MNT', '10000× INCOME/MNT', 'PAKET TETAP', 'PAKET TETAP', 'PAKET TETAP'];

  // --- save ---
  static const autosaveSeconds = 15.0;
  static const tickHz = 10;

  /// A tick gap longer than this (app suspended) is handled by the offline catch-up.
  static const onlineGapSeconds = 5.0;

  // --- 6.15 collection (crew & model cards) ---
  static const squadSlots = 5;
  static const cardMaxLevel = 5;

  /// Each copy above the first adds this much to the card's bonus (×1, ×1.5, ×2 … at level 5 ×3).
  static const cardLevelStep = 0.5;

  /// Crew in a matching chip slot: bonus to that upgrade, by rarity.
  static const crewSlotBonus = [0.05, 0.10, 0.18, 0.30];

  /// Crew in the squad: income bonus for all chips, by rarity.
  static const squadBonus = [0.01, 0.02, 0.03, 0.05];

  /// Every owned model card: income bonus, by rarity.
  static const modelBonus = [0.02, 0.04, 0.07, 0.12];

  /// Bench bonus per complete family (3 crew families + the model set).
  static const collectionSetBonus = 0.03;

  /// Chance that one pack draw is a model card instead of crew.
  static const packModelChance = 0.25;
  static const packCards = {PackKind.basic: 3, PackKind.rare: 5};

  /// Rarity odds per draw (common, rare, epic, legendary).
  static const packOdds = {
    PackKind.basic: [0.70, 0.24, 0.05, 0.01],
    PackKind.rare: [0.0, 0.65, 0.28, 0.07],
  };
  static const headhuntCandidates = 3;

  // --- 6.16 model release (prestige) ---
  /// releaseMin(v) = releaseMinBase × releaseMinGrowth^(v-1).
  static const releaseMinBase = 1e9;
  static const releaseMinGrowth = 4.0;

  /// P = floor(sqrt(runEarned / pDivisor)).
  static const pDivisor = 1e7;
  static const modelScalePerLevel = 0.10;
  static const seedFundingBase = 1000.0;
  static const fastFabPerLevel = 0.05;
  static const longContextSeconds = 3600.0;
  static const jobBoostPerLevel = 0.10;
  static const headStartClusters = 2;
  static const autoTunerEverySeconds = 5.0;

  static const prestige = {
    'modelScale': PrestigeSpec(1, 1.35, null),
    'seedFunding': PrestigeSpec(2, 2.0, 6),
    'fastFab': PrestigeSpec(3, 1.6, 10),
    'longContext': PrestigeSpec(2, 1.5, 8),
    'jobBoost': PrestigeSpec(2, 1.4, null),
    'headStart': PrestigeSpec(15, 1, 1),
    'autoTuner': PrestigeSpec(25, 1, 1),
  };

  // --- 6.17 Stress Test ---
  /// The sandbox sim runs this many times faster than real time.
  static const stressSimSpeed = 10.0;

  /// Real seconds a serve target must hold to count.
  static const stressHoldSeconds = 3.0;

  /// Star 2: at least this share of the budget left.
  static const stressBudgetStar = 0.30;

  /// Star 3: rejects below this share of demand at the end.
  static const stressCleanShare = 0.01;
  static const stressGems = [20, 50, 120];
  static const stressHardStarP = 1.0;
}

/// One permanent upgrade bought with Parameters (6.16): cost = cost0 × growth^lv.
class PrestigeSpec {
  const PrestigeSpec(this.cost0, this.growth, this.maxLevel);
  final double cost0;
  final double growth;
  final int? maxLevel;
}

/// Pack kinds in the free shop (mirrors PackType in models/collection.dart).
enum PackKind { basic, rare }
