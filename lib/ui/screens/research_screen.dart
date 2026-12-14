import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/costs.dart';
import '../../core/economy/format.dart';
import '../../core/economy/prestige.dart';
import '../../core/models/game_state.dart';
import '../../core/models/prestige.dart';
import '../../core/models/research.dart';
import '../../state/game_controller.dart';
import '../nav.dart';
import '../theme/tokens.dart';
import '../widgets/build_panel.dart';
import '../widgets/common.dart';
import '../widgets/upgrade_panel.dart';
import '../widgets/screen_header.dart';
import 'model_lab.dart';

/// Display texts for each research (6.7).
abstract final class ResearchText {
  static String name(ResearchId id) => switch (id) {
        ResearchId.jobPipeline => 'Job Pipeline',
        ResearchId.tokenPricing => 'Token Pricing',
        ResearchId.researchSpeed => 'Research Speed',
        ResearchId.offlineWindow => 'Offline Window',
        ResearchId.kernelFusion => 'Kernel Fusion',
        ResearchId.quantization => 'Quantization',
        ResearchId.computeDiscount => 'Compute Discount',
        ResearchId.heatsinkDesign => 'Heatsink Design',
        ResearchId.undervolting => 'Undervolting',
        ResearchId.thermalDiscount => 'Thermal Discount',
        ResearchId.admissionControl => 'Admission Control',
        ResearchId.promptCache => 'Prompt Cache',
        ResearchId.ingressDiscount => 'Ingress Discount',
      };

  static String effect(ResearchId id) => switch (id) {
        ResearchId.jobPipeline => 'kecepatan job',
        ResearchId.tokenPricing => 'income per token',
        ResearchId.researchSpeed => 'durasi riset baru (maks −40%)',
        ResearchId.offlineWindow => 'batas offline (maks 24 jam)',
        ResearchId.kernelFusion => 'compute per core',
        ResearchId.quantization => 'bandwidth HBM',
        ResearchId.computeDiscount => 'harga Cores + Clock',
        ResearchId.heatsinkDesign => 'cooling',
        ResearchId.undervolting => 'watt per core',
        ResearchId.thermalDiscount => 'harga Fan + PSU',
        ResearchId.admissionControl => 'uplink',
        ResearchId.promptCache => 'nilai per token',
        ResearchId.ingressDiscount => 'harga Uplink + Memory + Queue',
      };

  static bool _isReduction(ResearchId id) => switch (id) {
        ResearchId.researchSpeed ||
        ResearchId.computeDiscount ||
        ResearchId.thermalDiscount ||
        ResearchId.ingressDiscount ||
        ResearchId.undervolting =>
          true,
        _ => false,
      };

  /// Value at level [lv], e.g. "+4.0%", "−1.5%", "8h 30m".
  static String value(ResearchId id, int lv) {
    if (id == ResearchId.offlineWindow) {
      final cap = (Balance.offlineBaseCapSeconds + lv * Balance.offlineWindowStepSeconds)
          .clamp(0.0, Balance.offlineMaxCapSeconds);
      return Fmt.duration(cap);
    }
    var v = lv * Researches.def(id).effectPerLevel * 100;
    if (id == ResearchId.researchSpeed) v = v.clamp(0, Balance.researchSpeedMaxReduction * 100);
    final txt = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return '${_isReduction(id) ? '−' : '+'}$txt%';
  }

  static String category(ResearchCategory c) => c.name.toUpperCase();
}

bool canStartResearch(GameState s, ResearchId id) {
  final r = s.research;
  return r.active.length < r.slots &&
      !r.active.any((a) => a.id == id) &&
      r.level(id) < Balance.researchMaxLevel &&
      s.cash >= Costs.researchCost(r, id);
}

/// Green dot on Lab: a slot is free and some research is affordable.
bool labReady(GameState s) => ResearchId.values.any((id) => canStartResearch(s, id));

/// Riset / Lab (CLAUDE.md 8.3): slots on top, research cards per category below.
class ResearchScreen extends ConsumerStatefulWidget {
  const ResearchScreen({super.key});

  @override
  ConsumerState<ResearchScreen> createState() => _ResearchScreenState();
}

class _ResearchScreenState extends ConsumerState<ResearchScreen> {
  ResearchCategory _cat = ResearchCategory.general;

  static bool canStart(GameState s, ResearchId id) => canStartResearch(s, id);

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(gameProvider);
    final c = context.rig;
    final sc = context.sc;
    final r = v.s.research;
    final ids = Researches.defs.values.where((d) => d.category == _cat).map((d) => d.id).toList();

    // RISET · MODEL tabs appear after the first model release (6.16).
    final released = v.s.prestige.modelVersion > 1 || v.s.prestige.parameters > 0;
    final model = released && ref.watch(labModelTabProvider);
    final Widget labTabs = !released ? const SizedBox.shrink() : Padding(
      padding: EdgeInsets.fromLTRB(16 * sc, 0, 16 * sc, 8 * sc),
      child: SizedBox(
        height: 30 * sc,
        child: Row(children: [
          for (final m in [false, true]) ...[
            if (m) SizedBox(width: 6 * sc),
            Expanded(
              child: _CatTab(
                label: m ? 'MODEL · ${Fmt.compact(v.s.prestige.parameters)} P' : 'RISET',
                active: model == m,
                dot: m && PrestigeId.values.any((id) => Prestige.canBuy(v.s, id)),
                onTap: () => ref.read(labModelTabProvider.notifier).state = m,
              ),
            ),
          ],
        ]),
      ),
    );
    if (model) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const ScreenHeader(title: 'LAB MODEL', subtitle: 'parameter · upgrade permanen'),
        labTabs,
        const Expanded(child: ModelLabView()),
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ScreenHeader(title: 'RISET', subtitle: 'butuh waktu · nggak pernah reset'),
      labTabs,
      SizedBox(
        height: 34 * sc,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16 * sc),
          child: Row(children: [
            for (final cat in ResearchCategory.values) ...[
              if (cat != ResearchCategory.general) SizedBox(width: 6 * sc),
              Expanded(
                child: _CatTab(
                  label: ResearchText.category(cat),
                  active: cat == _cat,
                  dot: Researches.defs.values.any((d) => d.category == cat && canStart(v.s, d.id)),
                  onTap: () => setState(() => _cat = cat),
                ),
              ),
            ],
          ]),
        ),
      ),
      Expanded(
        child: ListView(padding: EdgeInsets.fromLTRB(16 * sc, 12 * sc, 16 * sc, 24 * sc), children: [
          Row(children: [
            const Caps('SLOT RISET'),
            const Spacer(),
            Caps('${r.active.length} / ${r.slots} JALAN', color: c.cyan),
            SizedBox(width: 8 * sc),
            SizedBox(
              height: 26 * sc,
              child: BuyModePill(
                mode: ref.watch(researchModeProvider),
                provider: researchModeProvider,
                lead: 'Riset jalan berapa level sekali mulai.',
                hint: 'Riset lanjut sendiri ke level berikutnya sampai level itu (bayar tiap level).',
              ),
            ),
          ]),
          SizedBox(height: 8 * sc),
          for (var i = 0; i < Balance.researchSlotGemCost.length; i++) ...[
            _Slot(index: i, state: v.s),
            SizedBox(height: 6 * sc),
          ],
          SizedBox(height: 10 * sc),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8 * sc,
            crossAxisSpacing: 8 * sc,
            childAspectRatio: 0.98,
            children: [for (final id in ids) _ResearchCard(id: id, state: v.s, canStart: canStart(v.s, id))],
          ),
          SizedBox(height: 12 * sc),
          Text('Timer tetap jalan waktu lu pergi. Riset nggak pernah reset.',
              style: Tokens.ui(size: 11.5 * sc, color: c.textMuted)),
        ]),
      ),
    ]);
  }
}

class _CatTab extends StatelessWidget {
  const _CatTab({required this.label, required this.active, required this.dot, required this.onTap});
  final String label;
  final bool active;
  final bool dot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? c.cyan : c.cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? c.cyan : c.cardBorder, width: 1.5),
        ),
        child: Stack(clipBehavior: Clip.none, children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label,
                style: Tokens.mono(size: 10 * sc, color: active ? c.onCyan : c.textDim, weight: FontWeight.w700)),
          ),
          if (dot)
            Positioned(
              right: -8 * sc,
              top: -2 * sc,
              child: Container(
                width: 6 * sc,
                height: 6 * sc,
                decoration: BoxDecoration(color: c.money, shape: BoxShape.circle),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Slot extends ConsumerWidget {
  const _Slot({required this.index, required this.state});
  final int index;
  final GameState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rig;
    final sc = context.sc;
    final r = state.research;
    final gemCost = Balance.researchSlotGemCost[index];

    if (index < r.slots) {
      final a = index < r.active.length ? r.active[index] : null;
      if (a == null) {
        return Container(
          height: 40 * sc,
          padding: EdgeInsets.symmetric(horizontal: 12 * sc),
          alignment: Alignment.centerLeft,
          decoration: c.panel(c.cyan, glow: false),
          child: Text('Slot ${index + 1} kosong · pilih riset di bawah',
              style: Tokens.ui(size: 12 * sc, color: c.textDim)),
        );
      }
      final total = Costs.researchSeconds(r, a.id);
      final frac = total <= 0 ? 1.0 : (1 - a.remainingSeconds / total).clamp(0.0, 1.0);
      return Container(
        padding: EdgeInsets.fromLTRB(12 * sc, 8 * sc, 12 * sc, 8 * sc),
        decoration: c.panel(c.hbm, glow: false),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text('${ResearchText.name(a.id)} → LV ${r.level(a.id) + 1}${a.target != null ? ' / ${a.target}' : ''}',
                  style: Tokens.ui(size: 12.5 * sc, color: c.text, weight: FontWeight.w700)),
            ),
            Icon(Icons.schedule, size: 12 * sc, color: c.textDim),
            SizedBox(width: 3 * sc),
            Text(Fmt.duration(a.remainingSeconds), style: Tokens.mono(size: 11 * sc, color: c.text)),
          ]),
          SizedBox(height: 5 * sc),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(value: frac, minHeight: 4 * sc, color: c.hbm, backgroundColor: c.divider),
          ),
          SizedBox(height: 6 * sc),
          Align(
            alignment: Alignment.centerRight,
            child: RushButton(
              seconds: a.remainingSeconds,
              onTap: () => ref.read(gameProvider.notifier).rushResearch(a.id),
            ),
          ),
        ]),
      );
    }

    final nextLocked = index == r.slots;
    return Container(
      height: 40 * sc,
      padding: EdgeInsets.symmetric(horizontal: 12 * sc),
      decoration: c.panel(nextLocked ? c.textMuted : c.divider, glow: false),
      child: Row(children: [
        Icon(Icons.lock_outline, size: 14 * sc, color: c.textMuted),
        SizedBox(width: 6 * sc),
        Expanded(child: Caps('SLOT ${index + 1}', color: c.textMuted)),
        if (nextLocked)
          SizedBox(
            width: 92 * sc,
            child: BuyButton(
              label: '$gemCost',
              icon: Icons.diamond_outlined,
              enabled: state.gems >= gemCost,
              height: 28,
              onTap: () {
                final ok = ref.read(gameProvider.notifier).unlockResearchSlot();
                if (ok) showToast(context, 'Slot riset ${index + 1} kebuka.', accent: c.cyan);
                return false;
              },
            ),
          )
        else
          Row(children: [
            Icon(Icons.diamond_outlined, size: 12 * sc, color: c.textMuted),
            SizedBox(width: 3 * sc),
            Text('$gemCost', style: Tokens.mono(size: 11 * sc, color: c.textMuted)),
          ]),
      ]),
    );
  }
}

class _ResearchCard extends ConsumerWidget {
  const _ResearchCard({required this.id, required this.state, required this.canStart});
  final ResearchId id;
  final GameState state;
  final bool canStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rig;
    final sc = context.sc;
    final r = state.research;
    final lv = r.level(id);
    final maxed = lv >= Balance.researchMaxLevel;
    final running = r.active.any((a) => a.id == id);
    final price = Costs.researchCost(r, id);

    final String label;
    if (maxed) {
      label = 'MAX';
    } else if (running) {
      label = 'JALAN';
    } else {
      label = Fmt.money(price);
    }

    return Container(
      padding: EdgeInsets.all(10 * sc),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(Tokens.rCard),
        border: Border.all(color: running ? c.hbm : c.cardBorder, width: 1.5),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(ResearchText.name(id).toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Tokens.mono(size: 11 * sc, color: c.text, weight: FontWeight.w800)),
        SizedBox(height: 2 * sc),
        Row(children: [
          Expanded(
            child: Text(
                running && r.active.firstWhere((a) => a.id == id).target != null
                    ? 'LV $lv → ${r.active.firstWhere((a) => a.id == id).target}'
                    : 'LV $lv / ${Balance.researchMaxLevel}',
                maxLines: 1, overflow: TextOverflow.clip, style: Tokens.mono(size: 9.5 * sc, color: c.textMuted)),
          ),
          Icon(Icons.schedule, size: 11 * sc, color: c.textMuted),
          SizedBox(width: 2 * sc),
          Text(Fmt.duration(Costs.researchSeconds(r, id)), style: Tokens.mono(size: 9.5 * sc, color: c.textMuted)),
        ]),
        const Spacer(),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(children: [
            Text(ResearchText.value(id, lv), style: Tokens.mono(size: 15 * sc, color: c.textDim)),
            if (!maxed) ...[
              Text('  →  ', style: Tokens.mono(size: 12 * sc, color: c.textMuted)),
              Text(ResearchText.value(id, lv + 1),
                  style: Tokens.mono(size: 15 * sc, color: c.money, weight: FontWeight.w700)),
            ],
          ]),
        ),
        Text(ResearchText.effect(id),
            maxLines: 2, overflow: TextOverflow.ellipsis, style: Tokens.ui(size: 10.5 * sc, color: c.textDim)),
        const Spacer(),
        BuyButton(
          label: label,
          enabled: canStart,
          height: 30,
          onTap: () {
            final ok = ref.read(gameProvider.notifier).startResearch(id, ref.read(researchModeProvider));
            if (ok) showToast(context, '${ResearchText.name(id)} mulai.', accent: c.hbm);
            return false;
          },
        ),
      ]),
    );
  }
}
