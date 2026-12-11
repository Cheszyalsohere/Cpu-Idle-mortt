import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../widgets/billing_row.dart';
import '../widgets/contract_bar.dart';
import '../widgets/goal_strip.dart';
import '../widgets/money_flow.dart';
import '../widgets/rig_view.dart';
import '../widgets/top_bar.dart';
import '../widgets/upgrade_panel.dart';

/// Main Rig screen, top to bottom as in CLAUDE.md 8.1.
class RigScreen extends StatelessWidget {
  const RigScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Column(children: [
      // Top bar + billing row, with "$" flowing from billing to the wallet on top.
      SizedBox(
        height: 92 * sc,
        child: const Stack(children: [
          Column(children: [TopBar(), BillingRow()]),
          Positioned.fill(child: MoneyFlow()),
        ]),
      ),
      const Expanded(child: RigView()),
      const ContractBar(),
      const GoalStrip(),
      const UpgradePanel(),
    ]);
  }
}
