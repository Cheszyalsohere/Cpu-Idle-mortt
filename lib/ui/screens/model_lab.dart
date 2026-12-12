import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/format.dart';
import '../../core/economy/prestige.dart';
import '../../core/models/game_state.dart';
import '../../core/models/prestige.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';

/// Display texts for Parameter upgrades (6.16).
abstract final class PrestigeText {
  static String name(PrestigeId id) => switch (id) {
        PrestigeId.modelScale => 'Model Scale',
        PrestigeId.seedFunding => 'Seed Funding',
        PrestigeId.fastFab => 'Fast Fab',
        PrestigeId.longContext => 'Long Context',
        PrestigeId.jobBoost => 'Job Boost',
        PrestigeId.headStart => 'Head Start',
        PrestigeId.autoTuner => 'Auto Tuner',
      };

  static String effect(PrestigeId id) => switch (id) {
        PrestigeId.modelScale => 'income semua chip',
        PrestigeId.seedFunding => 'uang awal tiap rilis',
        PrestigeId.fastFab => 'waktu build chip (maks −50%)',
        PrestigeId.longContext => 'batas offline (total maks 24 jam)',
        PrestigeId.jobBoost => 'kecepatan job',
        PrestigeId.headStart => 'tiap chip baru mulai dengan 2 cluster',
        PrestigeId.autoTuner => 'buka Auto-upgrade: beli fix bottleneck termurah tiap 5 detik',
      };

  /// Value shown at level [lv].
  static String value(PrestigeId id, int lv) => switch (id) {
        PrestigeId.modelScale => '+${(lv * Balance.modelScalePerLevel * 100).round()}%',
        PrestigeId.seedFunding =>
          Fmt.money(lv <= 0 ? Balance.startCash : Balance.seedFundingBase * _pow10(lv)),
        PrestigeId.fastFab => '−${(lv * Balance.fastFabPerLevel * 100).round()}%',
        PrestigeId.longContext => '+${lv}j',
        PrestigeId.jobBoost => '+${(lv * Balance.jobBoostPerLevel * 100).round()}%',
        PrestigeId.headStart || PrestigeId.autoTuner => lv > 0 ? 'ON' : 'OFF',
      };

  static double _pow10(int n) {
    var v = 1.0;
    for (var i = 0; i < n; i++) {
      v *= 10;
    }
    return v;
  }
}

/// Lab · MODEL tab: Parameter balance and permanent upgrades.
class ModelLabView extends ConsumerWidget {
  const ModelLabView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(gameProvider).s;
    final c = context.rig;
    final sc = context.sc;
    final p = s.prestige;
    return ListView(padding: EdgeInsets.fromLTRB(16 * sc, 12 * sc, 16 * sc, 24 * sc), children: [
      Container(
        padding: EdgeInsets.all(12 * sc),
        decoration: c.panel(c.hbm),
        child: Row(children: [
          Icon(Icons.hub_outlined, size: 26 * sc, color: c.hbm),
          SizedBox(width: 10 * sc),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${Fmt.compact(p.parameters)} P',
                  style: Tokens.mono(size: 20 * sc, color: c.text, weight: FontWeight.w800)),
              Text('Parameter · MODEL v${p.modelVersion}', style: Tokens.ui(size: 11 * sc, color: c.textDim)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            const Caps('RILIS BERIKUTNYA'),
            Text('+${Fmt.compact(Prestige.pGain(s))} P',
                style: Tokens.mono(size: 13 * sc, color: c.money, weight: FontWeight.w700)),
          ]),
        ]),
      ),
      SizedBox(height: 8 * sc),
      Text(
        p.modelVersion <= 1
            ? 'Rilis model pertama lu setelah 3nm jadi dan income run ini ${Fmt.money(Prestige.releaseMin(s))}. '
                'Kartunya muncul di Board.'
            : 'Parameter didapat tiap rilis model. Upgrade di sini permanen, nggak ikut reset.',
        style: Tokens.ui(size: 11 * sc, color: c.textDim),
      ),
      SizedBox(height: 12 * sc),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8 * sc,
        crossAxisSpacing: 8 * sc,
        childAspectRatio: 0.98,
        children: [for (final id in PrestigeId.values) _PrestigeCard(id: id, s: s)],
      ),
    ]);
  }
}

class _PrestigeCard extends ConsumerWidget {
  const _PrestigeCard({required this.id, required this.s});
  final PrestigeId id;
  final GameState s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rig;
    final sc = context.sc;
    final lv = Prestige.level(s, id);
    final maxed = Prestige.maxed(s, id);
    final max = Prestige.spec(id).maxLevel;
    return Container(
      padding: EdgeInsets.all(10 * sc),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(Tokens.rCard),
        border: Border.all(color: lv > 0 ? c.hbm : c.cardBorder, width: 1.5),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(PrestigeText.name(id).toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Tokens.mono(size: 11 * sc, color: c.text, weight: FontWeight.w800)),
        SizedBox(height: 2 * sc),
        Text(max == null ? 'LV $lv' : 'LV $lv / $max', style: Tokens.mono(size: 9.5 * sc, color: c.textMuted)),
        const Spacer(),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(children: [
            Text(PrestigeText.value(id, lv), style: Tokens.mono(size: 15 * sc, color: c.textDim)),
            if (!maxed) ...[
              Text('  →  ', style: Tokens.mono(size: 12 * sc, color: c.textMuted)),
              Text(PrestigeText.value(id, lv + 1),
                  style: Tokens.mono(size: 15 * sc, color: c.money, weight: FontWeight.w700)),
            ],
          ]),
        ),
        Text(PrestigeText.effect(id),
            maxLines: 2, overflow: TextOverflow.ellipsis, style: Tokens.ui(size: 10.5 * sc, color: c.textDim)),
        const Spacer(),
        BuyButton(
          label: maxed ? 'MAX' : '${Fmt.compact(Prestige.cost(s, id))} P',
          enabled: Prestige.canBuy(s, id),
          height: 30,
          onTap: () => ref.read(gameProvider.notifier).buyPrestige(id),
        ),
      ]),
    );
  }
}
