import 'rig_dialog.dart';
import '../../core/economy/bulk.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/costs.dart';
import '../../core/economy/format.dart';
import '../../core/economy/preview.dart';
import '../../core/models/upgrade.dart';
import '../../core/sim/status.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import '../nav.dart';
import 'common.dart';

/// Tab row (40) + horizontally scrolling upgrade cards (124) (8.1).
class UpgradePanel extends ConsumerStatefulWidget {
  const UpgradePanel({super.key});

  @override
  ConsumerState<UpgradePanel> createState() => _UpgradePanelState();
}

class _UpgradePanelState extends ConsumerState<UpgradePanel> {
  UpgradeTab _tab = UpgradeTab.compute;
  final _scroll = ScrollController();
  UpgradeId? _flash;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Open the tab of [id] and scroll its card into view (tap on a rig socket).
  void _focus(UpgradeId id, double cardW, double gap) {
    final tab = Preview.tabOf(id);
    setState(() {
      _tab = tab;
      _flash = id;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final i = Preview.tabFor(tab, ref.read(gameProvider).s.chips[ref.read(gameProvider).s.activeChip]).indexOf(id);
      final to = (i * (cardW + gap)).clamp(0.0, _scroll.position.maxScrollExtent);
      _scroll.animateTo(to, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _flash = null);
    });
    ref.read(upgradeFocusProvider.notifier).state = null;
  }

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(gameProvider);
    final mode = ref.watch(buyModeProvider);
    final c = context.rig;
    final sc = context.sc;
    final chip = v.s.chips[v.s.activeChip];
    final tabs = UpgradeTab.values.where((t) => Preview.tabVisible(v.s, v.s.activeChip, t)).toList();
    if (!tabs.contains(_tab)) _tab = UpgradeTab.compute;
    final hotTab = Status.tabOf(v.status);
    final fixes = Status.fixesFor(v.status, chip);
    final badged = fixes.where((id) => !Preview.of(v.s, v.s.activeChip, id).maxed).firstOrNull;
    final ids = Preview.tabFor(_tab, chip);
    // Three cards visible at once, as in the reference.
    final cardW = (MediaQuery.sizeOf(context).width - 24 * sc - 2 * 8 * sc) / 3;
    ref.listen(upgradeFocusProvider, (_, id) {
      if (id != null) _focus(id, cardW, 8 * sc);
    });

    return Column(
      children: [
        SizedBox(
          height: 40 * sc,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12 * sc, vertical: 5 * sc),
            child: Row(
              children: [
                _TabButton(
                  label: '${chip.node.unitPrefix}${chip.selectedCluster + 1}',
                  active: false,
                  color: c.selected,
                  width: 48,
                  onTap: () => ref.read(gameProvider.notifier).nextCluster(),
                  dots: chip.clusters.length,
                  dotIndex: chip.selectedCluster,
                ),
                for (final t in tabs) ...[
                  SizedBox(width: 6 * sc),
                  Expanded(
                    child: _TabButton(
                      label: t.name.toUpperCase(),
                      active: t == _tab,
                      color: c.cyan,
                      hot: t == hotTab,
                      onTap: () => setState(() => _tab = t),
                    ),
                  ),
                ],
                SizedBox(width: 6 * sc),
                BuyModePill(mode: mode, provider: buyModeProvider),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 132 * sc,
          child: ListView.separated(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 12 * sc),
            itemCount: ids.length,
            separatorBuilder: (_, _) => SizedBox(width: 8 * sc),
            itemBuilder: (_, i) => SizedBox(
              width: cardW,
              child: _UpgradeCard(
                preview: Preview.of(v.s, v.s.activeChip, ids[i], mode: mode),
                cash: v.s.cash,
                clusterTag: Costs.clusterScoped(chip, ids[i])
                    ? '${chip.node.unitPrefix}${chip.selectedCluster + 1}'
                    : null,
                node: chip.node,
                bottleneck: ids[i] == badged,
                flash: ids[i] == _flash,
                onBuy: () => ref.read(gameProvider.notifier).buy(ids[i], mode),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.active,
    required this.color,
    required this.onTap,
    this.hot = false,
    this.width,
    this.dots = 0,
    this.dotIndex = 0,
  });

  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;
  final bool hot;
  final double? width;
  final int dots;
  final int dotIndex;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: width == null ? null : width! * sc,
          decoration: BoxDecoration(
            color: active ? color : Colors.transparent,
            borderRadius: BorderRadius.circular(8 * sc),
            border: Border.all(color: active ? color : (dots > 0 ? color : c.cardBorder), width: 1.5),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 3 * sc),
                      child: Text(
                        label,
                        maxLines: 1,
                        style: Tokens.mono(
                          size: 11 * sc,
                          weight: FontWeight.w700,
                          color: active ? c.onCyan : (dots > 0 ? color : c.textDim),
                        ),
                      ),
                    ),
                  ),
                  if (dots > 1)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < dots; i++)
                          Container(
                            width: 4 * sc,
                            height: 4 * sc,
                            margin: EdgeInsets.symmetric(horizontal: 1.5 * sc, vertical: 2 * sc),
                            decoration: BoxDecoration(shape: BoxShape.circle, color: i == dotIndex ? color : c.divider),
                          ),
                      ],
                    ),
                ],
              ),
              if (hot)
                Positioned(
                  top: 4 * sc,
                  right: 5 * sc,
                  child: Container(
                    width: 7 * sc,
                    height: 7 * sc,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: c.bottleneck),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String upgradeName(UpgradeId id) => switch (id) {
  UpgradeId.cores => 'CORES',
  UpgradeId.clock => 'CLOCK',
  UpgradeId.clusterSlot => 'CLUSTER',
  UpgradeId.fan => 'FAN',
  UpgradeId.radiator => 'RADIATOR',
  UpgradeId.psu => 'PSU',
  UpgradeId.chiller => 'CHILLER',
  UpgradeId.solar => 'SOLAR',
  UpgradeId.battery => 'BATTERY',
  UpgradeId.uplink => 'UPLINK',
  UpgradeId.memory => 'MEMORY',
  UpgradeId.queue => 'ANTREAN',
  UpgradeId.nic => 'NIC',
  UpgradeId.netSwitch => 'SWITCH',
  UpgradeId.npu => 'NPU',
};

String formatPreview(double v, PreviewUnit u) => switch (u) {
  PreviewUnit.count || PreviewUnit.slots => v.round().toString(),
  PreviewUnit.ghz => v.toStringAsFixed(2),
  PreviewUnit.celsius => '${v.round()}°',
  PreviewUnit.watts => Fmt.watts(v),
  PreviewUnit.wattHours => '${Fmt.watts(v)}h',
  PreviewUnit.reqPerSec || PreviewUnit.tokPerSec => Fmt.compact(v),
};

String unitLabel(PreviewUnit u, UpgradeId id) => switch (u) {
  PreviewUnit.count => switch (id) {
    UpgradeId.cores => 'core',
    UpgradeId.fan => 'kipas',
    _ => 'cluster core',
  },
  PreviewUnit.ghz => 'GHz',
  PreviewUnit.celsius => 'limit suhu',
  PreviewUnit.watts => switch (id) {
    UpgradeId.fan => 'buang panas',
    UpgradeId.chiller => 'buang panas (25°)',
    UpgradeId.solar => 'puncak siang',
    _ => 'kapasitas daya',
  },
  PreviewUnit.wattHours => 'isi baterai',
  PreviewUnit.reqPerSec => id == UpgradeId.uplink ? 'req/s · antrean ikut naik' : 'req/s masuk',
  PreviewUnit.tokPerSec => 'tok/s',
  PreviewUnit.slots => 'slot antrean',
};

class _UpgradeCard extends StatelessWidget {
  const _UpgradeCard({
    required this.preview,
    required this.cash,
    required this.clusterTag,
    required this.bottleneck,
    required this.onBuy,
    this.node = NodeType.n7,
    this.flash = false,
  });

  final NodeType node;

  /// Briefly highlighted after a tap on the rig socket.
  final bool flash;

  final UpgradePreview preview;
  final double cash;
  final String? clusterTag;
  final bool bottleneck;
  final bool Function() onBuy;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final p = preview;
    final locked = !p.available && !p.maxed;
    final reached = p.levels == 0 && !p.maxed && !locked;
    final canBuy = p.available && !reached && cash >= p.price;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          margin: EdgeInsets.only(top: 8 * sc),
          padding: EdgeInsets.fromLTRB(8 * sc, 9 * sc, 8 * sc, 8 * sc),
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: BorderRadius.circular(Tokens.rCard),
            border: Border.all(
              color: flash ? c.cyan : (bottleneck ? c.bottleneck : c.cardBorder),
              width: flash ? 2 : 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (clusterTag != null) ...[
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 4 * sc, vertical: 1 * sc),
                      decoration: BoxDecoration(
                        border: Border.all(color: c.selected),
                        borderRadius: BorderRadius.circular(4 * sc),
                      ),
                      child: Text(
                        clusterTag!,
                        style: Tokens.mono(size: 9 * sc, color: c.selected),
                      ),
                    ),
                    SizedBox(width: 5 * sc),
                  ],
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        p.id == UpgradeId.clusterSlot
                            ? '+ ${node.unitName}'
                            : (p.id == UpgradeId.memory && node.sharedVram
                                  ? 'VRAM'
                                  : p.id == UpgradeId.psu && node.isHall
                                  ? 'GRID'
                                  : upgradeName(p.id)),
                        style: Tokens.ui(size: 12 * sc, color: c.text, weight: FontWeight.w800, letterSpacing: 0.6),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 2 * sc),
              Text(
                p.id == UpgradeId.clusterSlot
                    ? 'PUNYA ${p.current.round()}/${Balance.spec(node).maxClusters}'
                    : 'LV ${p.level}${p.maxed ? ' · FULL' : (p.levels > 1 ? '  +${p.levels}' : '')}',
                maxLines: 1,
                style: Tokens.mono(size: 9.5 * sc, color: c.textMuted),
              ),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      formatPreview(p.current, p.unit),
                      style: Tokens.mono(size: 15 * sc, color: c.textDim),
                    ),
                    if (p.next != null) ...[
                      Text(
                        '  →  ',
                        style: Tokens.mono(size: 12 * sc, color: c.textMuted),
                      ),
                      Text(
                        formatPreview(p.next!, p.unit),
                        style: Tokens.mono(size: 15 * sc, color: c.money, weight: FontWeight.w700),
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                unitLabel(p.unit, p.id),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Tokens.ui(size: 10 * sc, color: c.textMuted),
              ),
              const Spacer(),
              BuyButton(
                label: p.maxed
                    ? 'MAX'
                    : locked
                    ? '${Balance.spec(node).maxClusters} ${node.unitName}'
                    : reached
                    ? 'LV ✓'
                    : Fmt.money(p.price),
                enabled: canBuy,
                height: 28,
                onTap: onBuy,
              ),
            ],
          ),
        ),
        if (bottleneck)
          Positioned(
            top: 0,
            left: 10 * sc,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 6 * sc, vertical: 2 * sc),
              decoration: BoxDecoration(color: c.bottleneck, borderRadius: BorderRadius.circular(Tokens.rPill)),
              child: Text(
                'BOTTLENECK',
                style: Tokens.mono(size: 8.5 * sc, weight: FontWeight.w800, color: c.isDark ? c.bg : Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}

/// Tap cycles ×1 → ×10 → ×25 → MAX; long-press sets "naikin sampai LV n".
class BuyModePill extends ConsumerWidget {
  const BuyModePill({
    super.key,
    required this.mode,
    required this.provider,
    this.hint = 'Tiap kartu langsung naik ke level itu sekali tap (kalau duitnya cukup).',
    this.lead = 'Sekali tap tombol harga beli berapa level.',
  });

  final BuyMode mode;
  final StateProvider<BuyMode> provider;
  final String hint;
  final String lead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rig;
    final sc = context.sc;
    final custom = mode.target != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        final i = BuyMode.presets.indexOf(mode);
        ref.read(provider.notifier).state = BuyMode.presets[(i + 1) % BuyMode.presets.length];
      },
      onLongPress: () => _pickTarget(context, ref),
      child: Container(
        width: 46 * sc,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: mode == const BuyMode.count(1) ? Colors.transparent : c.money.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(Tokens.rPill),
          border: Border.all(color: mode == const BuyMode.count(1) ? c.cardBorder : c.money, width: 1.5),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 4 * sc),
            child: Text(
              custom ? '→${mode.target}' : mode.label,
              style: Tokens.mono(
                size: 11 * sc,
                weight: FontWeight.w800,
                color: mode == const BuyMode.count(1) ? c.textDim : c.money,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickTarget(BuildContext context, WidgetRef ref) async {
    final picked = await showRigDialog<BuyMode>(context, ref, (_) => _BuyModeDialog(hint: hint, lead: lead));
    if (picked != null) ref.read(provider.notifier).state = picked;
  }
}

class _BuyModeDialog extends StatefulWidget {
  const _BuyModeDialog({required this.hint, required this.lead});
  final String hint;
  final String lead;

  @override
  State<_BuyModeDialog> createState() => _BuyModeDialogState();
}

class _BuyModeDialogState extends State<_BuyModeDialog> {
  final _ctl = TextEditingController();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final target = int.tryParse(_ctl.text.trim());
    return RigModal(
      title: 'JUMLAH BELI',
      color: c.money,
      showOk: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.lead,
            textAlign: TextAlign.center,
            style: Tokens.ui(size: 12 * sc, color: c.textDim),
          ),
          SizedBox(height: 10 * sc),
          Row(
            children: [
              for (final m in BuyMode.presets) ...[
                if (m != BuyMode.presets.first) SizedBox(width: 6 * sc),
                Expanded(
                  child: BuyButton(
                    label: m.label,
                    enabled: true,
                    height: 32,
                    onTap: () {
                      Navigator.of(context).pop(m);
                      return false;
                    },
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: 14 * sc),
          Text(
            'NAIKIN SAMPAI LEVEL',
            style: Tokens.mono(size: 10 * sc, color: c.textMuted, letterSpacing: 1.2),
          ),
          SizedBox(height: 6 * sc),
          TextField(
            controller: _ctl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
            onChanged: (_) => setState(() {}),
            style: Tokens.mono(size: 16 * sc, color: c.text),
            cursorColor: c.money,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'mis. 50',
              hintStyle: Tokens.mono(size: 14 * sc, color: c.textMuted),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(Tokens.rCard),
                borderSide: BorderSide(color: c.cardBorder, width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(Tokens.rCard),
                borderSide: BorderSide(color: c.money, width: 1.5),
              ),
            ),
          ),
          SizedBox(height: 6 * sc),
          Text(
            widget.hint,
            style: Tokens.ui(size: 11 * sc, color: c.textMuted),
          ),
          SizedBox(height: 10 * sc),
          BuyButton(
            label: target != null && target > 0 ? 'PAKAI LV $target' : 'PAKAI',
            enabled: target != null && target > 0,
            height: 38,
            onTap: () {
              Navigator.of(context).pop(BuyMode.target(target!));
              return false;
            },
          ),
        ],
      ),
    );
  }
}
