import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/economy/bulk.dart';
import '../core/models/upgrade.dart';
import 'widgets/bottom_nav.dart';

/// Which bottom-nav screen is open. Other widgets (top bar, contract strip) switch it.
final navProvider = StateProvider<NavTab>((ref) => NavTab.rig);

/// Lab shows the MODEL tab (Parameter upgrades) instead of research.
final labModelTabProvider = StateProvider<bool>((ref) => false);

/// Ask the upgrade panel to open the tab of this upgrade and scroll its card into view.
final upgradeFocusProvider = StateProvider<UpgradeId?>((ref) => null);

/// Levels bought per tap on an upgrade card (×1 / ×10 / ×25 / MAX / up to LV n).
final buyModeProvider = StateProvider<BuyMode>((ref) => const BuyMode.count(1));

/// Lab: how far a research keeps going on its own (×1 = one level, MAX = LV 50, LV n).
final researchModeProvider = StateProvider<BuyMode>((ref) => const BuyMode.count(1));
