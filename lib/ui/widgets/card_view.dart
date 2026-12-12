import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/cards.dart';
import '../../core/models/collection.dart';
import '../../core/models/game_state.dart';
import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'rig_dialog.dart';

Color rarityColor(RigColors c, Rarity r) => switch (r) {
  Rarity.common => c.textMuted,
  Rarity.rare => c.cyan,
  Rarity.epic => c.hbm,
  Rarity.legendary => c.clock,
};

Color slotColor(RigColors c, CrewSlot s) => switch (s) {
  CrewSlot.cores => c.cluster,
  CrewSlot.clock => c.clock,
  CrewSlot.memory => c.hbm,
  CrewSlot.cooling => c.temp,
  CrewSlot.power => c.psu,
  CrewSlot.uplink => c.users,
};

Color cardColor(RigColors c, CardDef d) => d.isModel ? c.token : slotColor(c, d.slot!);

String pct(double v) => '+${(v * 100).toStringAsFixed(v * 100 < 10 ? 1 : 0)}%';

/// What the card does where it is now (or would do in its slot).
String cardBonusText(GameState s, CardDef d, {bool squad = false}) {
  if (d.isModel) return '${pct(Cards.modelCardBonus(s, d.id))} INCOME';
  if (squad) return '${pct(Cards.squadCardBonus(s, d.id))} INCOME';
  return '${pct(Cards.crewBonus(s, d.id))} ${d.slot!.label}';
}

/// Generated portrait: a silhouette for crew, a neural-net glyph for models.
class CardAvatar extends StatelessWidget {
  const CardAvatar(this.card, {super.key, this.size = 40, this.locked = false});
  final CardDef card;
  final double size;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    return SizedBox.square(
      dimension: size * context.sc,
      child: CustomPaint(
        painter: _AvatarPainter(
          id: card.id,
          isModel: card.isModel,
          color: locked ? c.textMuted : cardColor(c, card),
          ring: locked ? c.cardBorder : rarityColor(c, card.rarity),
          bg: c.rigPanelBg,
          locked: locked,
        ),
      ),
    );
  }
}

class _AvatarPainter extends CustomPainter {
  _AvatarPainter({
    required this.id,
    required this.isModel,
    required this.color,
    required this.ring,
    required this.bg,
    required this.locked,
  });
  final String id;
  final bool isModel;
  final Color color, ring, bg;
  final bool locked;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final o = Offset(r, r);
    final h = id.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0x7fffffff);
    canvas.drawCircle(o, r, Paint()..color = Color.alphaBlend(color.withValues(alpha: 0.16), bg));
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: o, radius: r)));
    final fill = Paint()..color = color.withValues(alpha: locked ? 0.25 : 0.85);
    if (locked) {
      final tp = TextPainter(
        text: TextSpan(
          text: '?',
          style: TextStyle(color: color, fontSize: r * 1.1, fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    } else if (isModel) {
      // Three layers of nodes joined by lines.
      final line = Paint()
        ..color = color.withValues(alpha: 0.55)
        ..strokeWidth = r * 0.06;
      final layers = [2 + h % 2, 3, 2 + (h >> 3) % 2];
      final pts = <List<Offset>>[];
      for (var l = 0; l < layers.length; l++) {
        final x = r * (0.45 + 0.55 * l);
        pts.add([for (var k = 0; k < layers[l]; k++) Offset(x, r * (0.45 + 1.1 * (k + 0.5) / layers[l]))]);
      }
      for (var l = 0; l + 1 < pts.length; l++) {
        for (final a in pts[l]) {
          for (final b in pts[l + 1]) {
            canvas.drawLine(a, b, line);
          }
        }
      }
      for (final layer in pts) {
        for (final p in layer) {
          canvas.drawCircle(p, r * 0.13, fill);
        }
      }
    } else {
      // Shoulders, head and a hair shape picked from the id.
      canvas.drawOval(Rect.fromCenter(center: Offset(r, r * 2.05), width: r * 1.7, height: r * 1.5), fill);
      final head = Offset(r, r * 0.9);
      canvas.drawCircle(head, r * 0.42, Paint()..color = Color.alphaBlend(color.withValues(alpha: 0.45), bg));
      final hair = Paint()..color = color;
      switch (h % 4) {
        case 0:
          canvas.drawArc(Rect.fromCircle(center: head, radius: r * 0.44), math.pi, math.pi, true, hair);
        case 1:
          canvas.drawArc(
            Rect.fromCircle(center: head - Offset(0, r * 0.06), radius: r * 0.46),
            math.pi * 0.9,
            math.pi * 1.2,
            false,
            hair
              ..style = PaintingStyle.stroke
              ..strokeWidth = r * 0.16,
          );
        case 2:
          canvas.drawCircle(head - Offset(0, r * 0.42), r * 0.18, hair);
          canvas.drawArc(Rect.fromCircle(center: head, radius: r * 0.44), math.pi, math.pi, true, hair);
        default:
          canvas.drawRect(Rect.fromLTWH(head.dx - r * 0.44, head.dy - r * 0.46, r * 0.88, r * 0.26), hair);
      }
      // Visor / glasses line.
      canvas.drawLine(
        head + Offset(-r * 0.26, r * 0.02),
        head + Offset(r * 0.26, r * 0.02),
        Paint()
          ..color = bg
          ..strokeWidth = r * 0.08,
      );
    }
    canvas.restore();
    canvas.drawCircle(
      o,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ring,
    );
  }

  @override
  bool shouldRepaint(_AvatarPainter old) =>
      old.id != id || old.color != color || old.ring != ring || old.locked != locked || old.bg != bg;
}

/// Level pips (1..cardMaxLevel).
class LevelPips extends StatelessWidget {
  const LevelPips(this.level, {super.key, required this.color});
  final int level;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= Balance.cardMaxLevel; i++)
          Container(
            width: 5 * sc,
            height: 5 * sc,
            margin: EdgeInsets.symmetric(horizontal: 1 * sc),
            decoration: BoxDecoration(
              color: i <= level ? color : Colors.transparent,
              border: Border.all(color: color.withValues(alpha: 0.6)),
              shape: BoxShape.circle,
            ),
          ),
      ],
    );
  }
}

/// Card tile used in the album, model grid, headhunt and pack results.
class CardTile extends StatelessWidget {
  const CardTile({super.key, required this.s, required this.card, this.badge, this.footer, this.onTap});
  final GameState s;
  final CardDef card;
  final String? badge;
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final lv = Cards.level(s, card.id);
    final owned = lv > 0;
    final rc = rarityColor(c, card.rarity);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.fromLTRB(6 * sc, 6 * sc, 6 * sc, 6 * sc),
        decoration: c.panel(owned ? rc : c.cardBorder, glow: owned && card.rarity.index >= 2),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              children: [
                CardAvatar(card, size: 44, locked: !owned),
                SizedBox(height: 4 * sc),
                Text(
                  owned ? card.name : '???',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Tokens.ui(size: 10.5 * sc, color: c.text, weight: FontWeight.w700),
                ),
                Text(
                  owned ? card.role : card.rarity.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Tokens.ui(size: 8.5 * sc, color: c.textMuted),
                ),
                SizedBox(height: 3 * sc),
                if (owned) ...[
                  LevelPips(lv, color: rc),
                  SizedBox(height: 3 * sc),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      cardBonusText(s, card),
                      style: Tokens.mono(size: 9 * sc, color: c.money, weight: FontWeight.w700),
                    ),
                  ),
                ] else
                  Caps(card.isModel ? 'MODEL' : card.slot!.label, size: 8),
                if (footer != null) ...[const Spacer(), footer!],
              ],
            ),
            if (badge != null)
              Positioned(
                top: -10 * sc,
                right: -4 * sc,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 5 * sc, vertical: 1.5 * sc),
                  decoration: BoxDecoration(color: c.money, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    badge!,
                    style: Tokens.mono(size: 8 * sc, color: c.bg, weight: FontWeight.w800),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Shows the cards from a pack or a hire.
Future<void> showCardsResult(BuildContext context, WidgetRef ref, String title, List<CardDraw> draws) {
  return showRigDialog<void>(context, ref, (ctx) {
    final s = ref.read(gameProvider).s;
    final sc = ctx.sc;
    final best = draws.map((d) => d.card.rarity.index).fold(0, math.max);
    return RigModal(
      title: title,
      color: rarityColor(ctx.rig, Rarity.values[best]),
      icon: Icons.style_outlined,
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8 * sc,
        runSpacing: 14 * sc,
        children: [
          for (final d in draws)
            SizedBox(
              width: 92 * sc,
              height: 130 * sc,
              child: CardTile(s: s, card: d.card, badge: d.isNew ? 'BARU' : 'LV ${d.level}'),
            ),
        ],
      ),
    );
  });
}

/// Bottom sheet listing owned crew that fit [slot] (null = squad: any crew).
Future<void> showCrewPicker(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  CrewSlot? slot,
  String? current,
  required void Function(String? id) onPick,
}) async {
  final ctl = ref.read(gameProvider.notifier)..modalOpened();
  try {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.rig.cardBg,
      barrierColor: context.rig.scrim,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => _CrewPicker(title: title, slot: slot, current: current, onPick: onPick),
    );
  } finally {
    ctl.modalClosed();
  }
}

class _CrewPicker extends ConsumerWidget {
  const _CrewPicker({required this.title, required this.slot, required this.current, required this.onPick});
  final String title;
  final CrewSlot? slot;
  final String? current;
  final void Function(String? id) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(gameProvider).s;
    final c = context.rig;
    final sc = context.sc;
    final squad = slot == null;
    final list =
        [
          for (final d in CardCatalog.crew)
            if (Cards.copies(s, d.id) > 0 && (squad || d.slot == slot)) d,
        ]..sort(
          (a, b) => squad
              ? Cards.squadCardBonus(s, b.id).compareTo(Cards.squadCardBonus(s, a.id))
              : Cards.crewBonus(s, b.id).compareTo(Cards.crewBonus(s, a.id)),
        );

    String where(String id) {
      final p = Cards.placeOf(s, id);
      if (p.chip != null) return 'di ${s.chips[p.chip!].node.label} · ${p.slot!.label}';
      if (p.squad != null) return 'di SQUAD';
      return 'nganggur';
    }

    void pick(String? id) {
      onPick(id);
      Navigator.of(context).pop();
    }

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16 * sc, 14 * sc, 16 * sc, 8 * sc),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Tokens.mono(size: 14 * sc, color: c.text, weight: FontWeight.w800),
                    ),
                  ),
                  if (current != null)
                    GestureDetector(
                      onTap: () => pick(null),
                      child: Text(
                        'LEPAS',
                        style: Tokens.mono(size: 11 * sc, color: c.danger, weight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ),
            if (list.isEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(16 * sc, 8 * sc, 16 * sc, 24 * sc),
                child: Text(
                  squad
                      ? 'Belum punya crew. Ambil pack kartu di Toko atau rekrut lewat Headhunt.'
                      : 'Belum punya crew ${slot!.label}. Ambil pack kartu di Toko atau rekrut lewat Headhunt.',
                  style: Tokens.ui(size: 12 * sc, color: c.textDim),
                ),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.fromLTRB(12 * sc, 0, 12 * sc, 16 * sc),
                  children: [
                    for (final d in list)
                      GestureDetector(
                        onTap: () => pick(d.id),
                        child: Container(
                          margin: EdgeInsets.only(bottom: 6 * sc),
                          padding: EdgeInsets.all(8 * sc),
                          decoration: c.panel(d.id == current ? c.selected : rarityColor(c, d.rarity), glow: false),
                          child: Row(
                            children: [
                              CardAvatar(d, size: 36),
                              SizedBox(width: 10 * sc),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      d.name,
                                      style: Tokens.ui(size: 12.5 * sc, color: c.text, weight: FontWeight.w700),
                                    ),
                                    Text(
                                      '${d.rarity.label} · LV ${Cards.level(s, d.id)} · ${where(d.id)}',
                                      style: Tokens.ui(size: 10 * sc, color: c.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                cardBonusText(s, d, squad: squad),
                                style: Tokens.mono(size: 11 * sc, color: c.money, weight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
