import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'widgets/bottom_nav.dart';

/// Which bottom-nav screen is open. Other widgets (top bar, contract strip) switch it.
final navProvider = StateProvider<NavTab>((ref) => NavTab.rig);
