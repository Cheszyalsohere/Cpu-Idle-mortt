import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/economy/format.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// Title + subtitle on the left, cash + gems on the right (Board, Jobs, Riset).
class ScreenHeader extends ConsumerWidget {
  const ScreenHeader({super.key, required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cash = ref.watch(gameProvider.select((v) => v.s.cash));
    final gems = ref.watch(gameProvider.select((v) => v.s.gems));
    final c = context.rig;
    final sc = context.sc;
    return Padding(
      padding: EdgeInsets.fromLTRB(16 * sc, 12 * sc, 16 * sc, 8 * sc),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Tokens.mono(size: 20 * sc, color: c.text, weight: FontWeight.w800)),
            SizedBox(height: 2 * sc),
            Text(subtitle, style: Tokens.ui(size: 12 * sc, color: c.textDim)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(Fmt.money(cash), style: Tokens.mono(size: 15 * sc, color: c.money, weight: FontWeight.w700)),
          GemCount(gems),
        ]),
      ]),
    );
  }
}
