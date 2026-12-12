import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/kamus.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';

/// Opens the Kamus Rig sheet at [entryId] (CLAUDE.md 9). Counts as a modal, so no
/// Bug Bounty pops up while it is open.
Future<void> showKamusSheet(BuildContext context, WidgetRef ref, String entryId) async {
  final ctl = ref.read(gameProvider.notifier)..modalOpened();
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.rig.cardBg,
      barrierColor: context.rig.scrim,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => KamusSheet(initialId: entryId),
    );
  } finally {
    ctl.modalClosed();
  }
}

Color kamusGroupColor(RigColors c, String group) => switch (group) {
  'ingress' => c.users,
  'compute' => c.cluster,
  'memory' => c.hbm,
  'power' => c.psu,
  'thermal' => c.heat,
  _ => c.cyan,
};

class KamusSheet extends ConsumerStatefulWidget {
  const KamusSheet({super.key, required this.initialId});
  final String initialId;

  @override
  ConsumerState<KamusSheet> createState() => _KamusSheetState();
}

class _KamusSheetState extends ConsumerState<KamusSheet> {
  late String _id = widget.initialId;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final kamus = ref.watch(kamusProvider).valueOrNull;
    final maxH = MediaQuery.sizeOf(context).height * 0.82;
    if (kamus == null || kamus.entries.isEmpty) {
      return SizedBox(
        height: 200 * sc,
        child: Center(child: CircularProgressIndicator(color: c.cyan)),
      );
    }
    final entry = kamus.byId(_id) ?? kamus.entries.first;
    final group = entry.group;
    final gc = kamusGroupColor(c, group);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16 * sc, 12 * sc, 16 * sc, 16 * sc),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 36 * sc,
                  height: 4 * sc,
                  decoration: BoxDecoration(color: c.divider, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              SizedBox(height: 12 * sc),
              Row(
                children: [
                  Icon(Icons.menu_book_outlined, size: 16 * sc, color: c.cyan),
                  SizedBox(width: 6 * sc),
                  Text(
                    'KAMUS RIG',
                    style: Tokens.mono(size: 14 * sc, color: c.text, weight: FontWeight.w800, letterSpacing: 1.5),
                  ),
                  const Spacer(),
                  Text(
                    'mode belajar',
                    style: Tokens.ui(size: 11 * sc, color: c.textMuted),
                  ),
                ],
              ),
              SizedBox(height: 12 * sc),
              // Group chips: one row that always fits.
              Row(
                children: [
                  for (final g in Kamus.groups) ...[
                    Expanded(
                      child: _Chip(
                        label: Kamus.groupLabel(g).toUpperCase(),
                        color: kamusGroupColor(c, g),
                        selected: g == group,
                        dense: true,
                        onTap: () => setState(() => _id = kamus.inGroup(g).first.id),
                      ),
                    ),
                    if (g != Kamus.groups.last) SizedBox(width: 4 * sc),
                  ],
                ],
              ),
              SizedBox(height: 8 * sc),
              // Entry chips in the group.
              Wrap(
                spacing: 6 * sc,
                runSpacing: 6 * sc,
                children: [
                  for (final e in kamus.inGroup(group))
                    _Chip(
                      label: e.name,
                      color: gc,
                      selected: e.id == entry.id,
                      outline: true,
                      onTap: () => setState(() => _id = e.id),
                    ),
                ],
              ),
              SizedBox(height: 14 * sc),
              Text(
                entry.name,
                style: Tokens.ui(size: 20 * sc, color: gc, weight: FontWeight.w800),
              ),
              SizedBox(height: 10 * sc),
              _Box(title: 'DI GAME', color: c.money, text: entry.game),
              SizedBox(height: 8 * sc),
              _Box(title: 'DI DUNIA NYATA', color: c.usersLight, text: entry.real),
              SizedBox(height: 8 * sc),
              _Box(title: entry.riskLabel, color: c.danger, text: entry.risk),
              SizedBox(height: 10 * sc),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline, size: 16 * sc, color: c.token),
                  SizedBox(width: 6 * sc),
                  Expanded(
                    child: Text(
                      entry.tip,
                      style: Tokens.ui(size: 12.5 * sc, color: c.textDim).copyWith(height: 1.4),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
    this.outline = false,
    this.dense = false,
  });

  final String label;
  final Color color;
  final bool selected, outline, dense;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final fill = selected && !outline;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: (dense ? 4 : 10) * sc, vertical: 6 * sc),
          alignment: dense ? Alignment.center : null,
          decoration: BoxDecoration(
            color: fill ? color : (selected ? color.withValues(alpha: 0.14) : Colors.transparent),
            borderRadius: BorderRadius.circular(Tokens.rPill),
            border: Border.all(color: selected ? color : c.cardBorder, width: 1.5),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: Tokens.mono(
                size: (dense ? 9.5 : 10.5) * sc,
                weight: FontWeight.w700,
                color: fill ? (c.isDark ? c.bg : Colors.white) : (selected ? color : c.textDim),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.title, required this.color, required this.text});
  final String title, text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Container(
      padding: EdgeInsets.fromLTRB(12 * sc, 10 * sc, 12 * sc, 11 * sc),
      decoration: BoxDecoration(
        color: color.withValues(alpha: c.isDark ? 0.08 : 0.06),
        borderRadius: BorderRadius.circular(Tokens.rCard),
        border: Border.all(color: color.withValues(alpha: 0.6), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Tokens.mono(size: 10 * sc, color: color, weight: FontWeight.w800, letterSpacing: 1.2),
          ),
          SizedBox(height: 5 * sc),
          Text(
            text,
            style: Tokens.ui(size: 13 * sc, color: c.text).copyWith(height: 1.45),
          ),
        ],
      ),
    );
  }
}
