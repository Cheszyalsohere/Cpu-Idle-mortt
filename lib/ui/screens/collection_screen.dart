import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/cards.dart';
import '../../core/models/collection.dart';
import '../../core/models/game_state.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import '../widgets/card_view.dart';
import '../widgets/common.dart';
import '../widgets/screen_header.dart';

enum _Tab { crew, model, album }

/// Collection (CLAUDE.md 6.15): crew slots per chip, squad, headhunt, model cards, album.
class CollectionScreen extends ConsumerStatefulWidget {
  const CollectionScreen({super.key});

  @override
  ConsumerState<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends ConsumerState<CollectionScreen> {
  var _tab = _Tab.crew;
  int? _chip;

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(gameProvider);
    final s = v.s;
    final sc = context.sc;
    final chip = (_chip ?? s.activeChip).clamp(0, s.chips.length - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ScreenHeader(title: 'KOLEKSI', subtitle: 'crew · model · album'),
        SizedBox(
          height: 34 * sc,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16 * sc),
            child: Row(
              children: [
                for (final t in _Tab.values) ...[
                  if (t != _Tab.crew) SizedBox(width: 6 * sc),
                  Expanded(
                    child: _TabButton(
                      label: t.name.toUpperCase(),
                      active: t == _tab,
                      onTap: () => setState(() => _tab = t),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            key: PageStorageKey(_tab), // each tab keeps its own scroll, starting at the top
            padding: EdgeInsets.fromLTRB(16 * sc, 12 * sc, 16 * sc, 24 * sc),
            children: switch (_tab) {
              _Tab.crew => _crew(context, s, chip),
              _Tab.model => _models(context, s),
              _Tab.album => _album(context, s),
            },
          ),
        ),
      ],
    );
  }

  List<Widget> _crew(BuildContext context, GameState s, int chip) {
    final c = context.rig;
    final sc = context.sc;
    final ctl = ref.read(gameProvider.notifier);
    final col = s.collection;
    final auto = col.autoCrew[chip];
    final hh = ctl.headhunt();

    return [
      Row(
        children: [
          for (var i = 0; i < s.chips.length; i++)
            if (s.chips[i].unlocked)
              Padding(
                padding: EdgeInsets.only(right: 6 * sc),
                child: _Pill(
                  label: s.chips[i].node.label,
                  active: i == chip,
                  color: c.cyan,
                  onTap: () => setState(() => _chip = i),
                ),
              ),
          const Spacer(),
          _Pill(
            label: auto ? 'AUTO ON' : 'AUTO OFF',
            active: auto,
            color: c.money,
            icon: Icons.auto_fix_high,
            onTap: () => ctl.setAutoCrew(chip, !auto),
          ),
        ],
      ),
      SizedBox(height: 10 * sc),
      Caps('SLOT CREW · ${s.chips[chip].node.label}'),
      SizedBox(height: 6 * sc),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8 * sc,
        crossAxisSpacing: 8 * sc,
        childAspectRatio: 0.92,
        children: [
          for (final slot in CrewSlot.values)
            _SlotTile(
              s: s,
              label: slot.label,
              color: slotColor(c, slot),
              id: col.chipCrew[chip][slot],
              onTap: () => showCrewPicker(
                context,
                ref,
                title: 'CREW ${slot.label} · ${s.chips[chip].node.label}',
                slot: slot,
                current: col.chipCrew[chip][slot],
                onPick: (id) => ctl.assignCrew(chip, slot, id),
              ),
            ),
        ],
      ),
      SizedBox(height: 6 * sc),
      Text(
        auto
            ? 'AUTO masang crew terbaik tiap slot. Pilih sendiri buat matiin AUTO.'
            : 'Crew dipasang manual. Nyalain AUTO biar diisi otomatis.',
        style: Tokens.ui(size: 10.5 * sc, color: c.textDim),
      ),
      SizedBox(height: 16 * sc),
      Row(
        children: [
          const Caps('SQUAD'),
          const Spacer(),
          Caps('${pct(Cards.squadBonus(s))} INCOME SEMUA CHIP', color: c.money),
        ],
      ),
      SizedBox(height: 6 * sc),
      Row(
        children: [
          for (var i = 0; i < Balance.squadSlots; i++) ...[
            if (i > 0) SizedBox(width: 6 * sc),
            Expanded(
              child: AspectRatio(
                aspectRatio: 0.8,
                child: _SlotTile(
                  s: s,
                  label: 'S${i + 1}',
                  color: c.money,
                  id: col.squad[i],
                  squad: true,
                  compact: true,
                  onTap: () => showCrewPicker(
                    context,
                    ref,
                    title: 'SQUAD ${i + 1}',
                    current: col.squad[i],
                    onPick: (id) => ctl.setSquad(i, id),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      SizedBox(height: 16 * sc),
      Row(
        children: [
          const Caps('HEADHUNT'),
          const Spacer(),
          GestureDetector(
            onTap: ctl.refreshHeadhunt,
            child: Row(
              children: [
                Icon(Icons.refresh, size: 14 * sc, color: c.cyan),
                SizedBox(width: 3 * sc),
                Text(
                  'GANTI',
                  style: Tokens.mono(size: 11 * sc, color: c.cyan, weight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
      SizedBox(height: 2 * sc),
      Text(
        'Pilih 1 dari 3 kandidat. Gratis, bisa ganti kapan aja.',
        style: Tokens.ui(size: 10.5 * sc, color: c.textDim),
      ),
      SizedBox(height: 12 * sc),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8 * sc,
        crossAxisSpacing: 8 * sc,
        childAspectRatio: 0.58,
        children: [
          for (var i = 0; i < hh.length; i++)
            _Candidate(
              s: s,
              card: CardCatalog.byId(hh[i]),
              onHire: () {
                final d = ctl.hire(i);
                if (d != null) showCardsResult(context, ref, 'DIREKRUT', [d]);
              },
            ),
        ],
      ),
    ];
  }

  List<Widget> _models(BuildContext context, GameState s) {
    final c = context.rig;
    final sc = context.sc;
    return [
      Container(
        padding: EdgeInsets.all(12 * sc),
        decoration: c.panel(c.token),
        child: Row(
          children: [
            Icon(Icons.hub_outlined, size: 26 * sc, color: c.token),
            SizedBox(width: 10 * sc),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${pct(Cards.modelBonus(s))} INCOME',
                    style: Tokens.mono(size: 18 * sc, color: c.money, weight: FontWeight.w800),
                  ),
                  Text(
                    'dari semua kartu model · BENCH ×${Cards.modelCardMult(s).toStringAsFixed(2)}',
                    style: Tokens.ui(size: 10.5 * sc, color: c.textDim),
                  ),
                ],
              ),
            ),
            Caps('${Cards.ownedIn(s, CardCatalog.models)}/${CardCatalog.models.length}', color: c.token),
          ],
        ),
      ),
      SizedBox(height: 6 * sc),
      Text(
        'Kartu model nggak perlu dipasang. Punya = langsung aktif. Kartu kembar naikin level.',
        style: Tokens.ui(size: 10.5 * sc, color: c.textDim),
      ),
      SizedBox(height: 12 * sc),
      _grid(context, s, CardCatalog.models),
    ];
  }

  List<Widget> _album(BuildContext context, GameState s) {
    final c = context.rig;
    final sc = context.sc;
    Widget header(String title, List<CardDef> set) {
      final have = Cards.ownedIn(s, set);
      final done = have == set.length;
      return Padding(
        padding: EdgeInsets.only(top: 6 * sc, bottom: 8 * sc),
        child: Row(
          children: [
            Expanded(child: Caps(title)),
            if (done) Caps('+${(Balance.collectionSetBonus * 100).round()}% BENCH  ', color: c.money),
            Caps('$have/${set.length}', color: done ? c.money : c.textDim),
          ],
        ),
      );
    }

    return [
      Text(
        'Lengkapi satu keluarga buat bonus BENCH. Sekarang ×${Cards.collectionMult(s).toStringAsFixed(2)}.',
        style: Tokens.ui(size: 11 * sc, color: c.textDim),
      ),
      SizedBox(height: 8 * sc),
      for (final f in CrewFamily.values) ...[
        header('${f.label.toUpperCase()} · ${f.subsystem}', CardCatalog.family(f)),
        _grid(context, s, CardCatalog.family(f)),
        SizedBox(height: 12 * sc),
      ],
      header('MODEL', CardCatalog.models),
      _grid(context, s, CardCatalog.models),
    ];
  }

  Widget _grid(BuildContext context, GameState s, List<CardDef> cards) {
    final sc = context.sc;
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10 * sc,
      crossAxisSpacing: 8 * sc,
      childAspectRatio: 0.86,
      children: [for (final d in cards) CardTile(s: s, card: d)],
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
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
        child: Text(
          label,
          style: Tokens.mono(size: 10.5 * sc, color: active ? c.onCyan : c.textDim, weight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.active, required this.color, required this.onTap, this.icon});
  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10 * sc, vertical: 5 * sc),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.16) : c.cardBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? color : c.cardBorder, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13 * sc, color: active ? color : c.textMuted),
              SizedBox(width: 4 * sc),
            ],
            Text(
              label,
              style: Tokens.mono(size: 10.5 * sc, color: active ? color : c.textMuted, weight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// A crew slot (chip slot or squad slot): the card in it, or an empty "+".
class _SlotTile extends StatelessWidget {
  const _SlotTile({
    required this.s,
    required this.label,
    required this.color,
    required this.id,
    required this.onTap,
    this.squad = false,
    this.compact = false,
  });
  final GameState s;
  final String label;
  final Color color;
  final String? id;
  final VoidCallback onTap;
  final bool squad;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final card = id == null ? null : CardCatalog.byId(id!);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all((compact ? 4 : 6) * sc),
        decoration: card == null
            ? BoxDecoration(
                color: c.cardBg,
                borderRadius: BorderRadius.circular(Tokens.rCard),
                border: Border.all(color: color.withValues(alpha: 0.35), width: 1.2),
              )
            : c.panel(color, glow: false),
        child: Column(
          children: [
            Caps(label, color: color, size: compact ? 8 : 9),
            const Spacer(),
            if (card == null) ...[
              Icon(Icons.add, size: (compact ? 16 : 22) * sc, color: color.withValues(alpha: 0.7)),
              if (!compact) const Caps('KOSONG', size: 8),
            ] else ...[
              CardAvatar(card, size: compact ? 28 : 36),
              if (!compact) ...[
                SizedBox(height: 3 * sc),
                Text(
                  card.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Tokens.ui(size: 9.5 * sc, color: c.text, weight: FontWeight.w700),
                ),
              ],
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  compact ? pct(Cards.squadCardBonus(s, card.id)) : cardBonusText(s, card, squad: squad),
                  style: Tokens.mono(size: 9 * sc, color: c.money, weight: FontWeight.w700),
                ),
              ),
            ],
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

class _Candidate extends StatelessWidget {
  const _Candidate({required this.s, required this.card, required this.onHire});
  final GameState s;
  final CardDef card;
  final VoidCallback onHire;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final have = Cards.copies(s, card.id) > 0;
    return Container(
      padding: EdgeInsets.all(6 * sc),
      decoration: c.panel(rarityColor(c, card.rarity), glow: false),
      child: Column(
        children: [
          CardAvatar(card, size: 44),
          SizedBox(height: 4 * sc),
          Text(
            card.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Tokens.ui(size: 10.5 * sc, color: c.text, weight: FontWeight.w700),
          ),
          Text(
            card.role,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Tokens.ui(size: 8.5 * sc, color: c.textMuted),
          ),
          SizedBox(height: 3 * sc),
          Caps(card.rarity.label, color: rarityColor(c, card.rarity), size: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${pct(Balance.crewSlotBonus[card.rarity.index])} ${card.slot!.label}',
              style: Tokens.mono(size: 9 * sc, color: c.money, weight: FontWeight.w700),
            ),
          ),
          Caps(have ? 'PUNYA · LV ${Cards.level(s, card.id)}' : 'BELUM PUNYA', size: 7.5),
          const Spacer(),
          BuyButton(
            label: 'REKRUT',
            enabled: true,
            height: 26,
            onTap: () {
              onHire();
              return false;
            },
          ),
        ],
      ),
    );
  }
}
