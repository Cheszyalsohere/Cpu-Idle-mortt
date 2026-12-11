import 'package:flutter/material.dart';

import '../widgets/billing_row.dart';
import '../widgets/contract_bar.dart';
import '../widgets/goal_strip.dart';
import '../widgets/rig_placeholder.dart';
import '../widgets/top_bar.dart';
import '../widgets/upgrade_panel.dart';

/// Main Rig screen, top to bottom as in CLAUDE.md 8.1.
class RigScreen extends StatelessWidget {
  const RigScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(children: [
      TopBar(),
      BillingRow(),
      Expanded(child: RigPlaceholder()),
      ContractBar(),
      GoalStrip(),
      UpgradePanel(),
    ]);
  }
}
