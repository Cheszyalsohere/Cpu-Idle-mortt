import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/upgrade.dart';
import 'widgets/bottom_nav.dart';

/// Which bottom-nav screen is open. Other widgets (top bar, contract strip) switch it.
final navProvider = StateProvider<NavTab>((ref) => NavTab.rig);

/// Ask the upgrade panel to open the tab of this upgrade and scroll its card into view.
final upgradeFocusProvider = StateProvider<UpgradeId?>((ref) => null);
