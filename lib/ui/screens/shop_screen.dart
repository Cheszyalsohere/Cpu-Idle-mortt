import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/format.dart';
import '../../core/economy/shop.dart';

import '../../state/game_controller.dart';
import '../theme/tokens.dart';
import '../widgets/card_view.dart';
import '../widgets/common.dart';

/// Free shop (CLAUDE.md 8.6): everything is AMBIL, no prices.
class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  final _keys = {
    for (final s in ['BOOST', 'KARTU', 'GEM', 'UANG']) s: GlobalKey(),
  };

  void _jump(String section) {
    final ctx = _keys[section]!.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300));
  }

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(gameProvider);
    final ctl = ref.read(gameProvider.notifier);
    final c = context.rig;
    final sc = context.sc;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16 * sc, 12 * sc, 16 * sc, 8 * sc),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TOKO',
                      style: Tokens.mono(size: 20 * sc, color: c.text, weight: FontWeight.w800),
                    ),
                    SizedBox(height: 2 * sc),
                    Wrap(
                      spacing: 4 * sc,
                      children: [
                        for (final s in _keys.keys)
                          GestureDetector(
                            onTap: () => _jump(s),
                            child: Text(
                              s == 'UANG' ? s : '$s ·',
                              style: Tokens.mono(size: 10 * sc, color: c.cyan),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Fmt.money(v.s.cash),
                    style: Tokens.mono(size: 15 * sc, color: c.money, weight: FontWeight.w700),
                  ),
                  GemCount(v.s.gems),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16 * sc),
          child: Text(
            'Semua gratis. Ambil sesuka lu.',
            style: Tokens.ui(size: 12 * sc, color: c.textDim),
          ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(16 * sc, 12 * sc, 16 * sc, 24 * sc),
            children: [
              _Section(
                key: _keys['BOOST'],
                title: 'BOOST',
                children: [
                  _Item(
                    icon: Icons.bolt,
                    color: c.cyan,
                    big: '60',
                    label: 'MNT BOOST',
                    onTap: () {
                      ctl.fillBoosts();
                      showToast(context, 'Semua boost penuh 60 menit.', accent: c.cyan);
                    },
                  ),
                  _Item(
                    icon: Icons.all_inclusive,
                    color: c.money,
                    big: '∞ 1 MNT',
                    label: 'UANG UNLIMITED',
                    onTap: () {
                      ctl.activateUnlimited();
                      showToast(context, 'Uang unlimited 1 menit. Borong semua!', accent: c.money);
                    },
                  ),
                ],
              ),
              _Section(
                key: _keys['KARTU'],
                title: 'KARTU',
                children: [
                  _Item(
                    icon: Icons.style_outlined,
                    color: c.hbm,
                    big: '${Balance.packCards[PackKind.basic]} KARTU',
                    label: 'PACK BIASA',
                    onTap: () => showCardsResult(context, ref, 'PACK BIASA', ctl.openPack(PackKind.basic)),
                  ),
                  _Item(
                    icon: Icons.auto_awesome,
                    color: c.clock,
                    big: '${Balance.packCards[PackKind.rare]} KARTU',
                    label: 'PACK LANGKA',
                    onTap: () => showCardsResult(context, ref, 'PACK LANGKA', ctl.openPack(PackKind.rare)),
                  ),
                ],
              ),
              _Section(
                key: _keys['GEM'],
                title: 'GEM',
                children: [
                  for (var i = 0; i < Balance.shopGemPacks.length; i++)
                    _Item(
                      icon: Icons.diamond_outlined,
                      color: c.usersLight,
                      big: Fmt.grouped(Balance.shopGemPacks[i].toDouble()),
                      label: 'GEM',
                      onTap: () {
                        final g = ctl.claimGems(i);
                        showToast(context, '+$g gem', accent: c.usersLight);
                      },
                    ),
                ],
              ),
              _Section(
                key: _keys['UANG'],
                title: 'UANG',
                children: [
                  for (var i = 0; i < Balance.shopMoneySeconds.length; i++)
                    _Item(
                      icon: Icons.payments_outlined,
                      color: c.money,
                      big: Fmt.money(Shop.moneyPackValue(i, v.incomePerSec)),
                      label: Balance.shopMoneyLabels[i],
                      onTap: () {
                        final got = ctl.claimMoney(i);
                        showToast(context, '+${Fmt.money(got)}', accent: c.money);
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Padding(
      padding: EdgeInsets.only(bottom: 16 * sc),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Caps(title),
          SizedBox(height: 8 * sc),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8 * sc,
            crossAxisSpacing: 8 * sc,
            childAspectRatio: 0.78,
            children: children,
          ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.color, required this.big, required this.label, required this.onTap});
  final IconData icon;
  final Color color;
  final String big;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Container(
      padding: EdgeInsets.all(8 * sc),
      decoration: c.panel(color, glow: false),
      child: Column(
        children: [
          SizedBox(height: 4 * sc),
          Icon(icon, size: 26 * sc, color: color),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              big,
              style: Tokens.mono(size: 16 * sc, color: c.text, weight: FontWeight.w800),
            ),
          ),
          Caps(label, size: 8.5),
          SizedBox(height: 6 * sc),
          BuyButton(
            label: 'AMBIL',
            enabled: true,
            height: 28,
            onTap: () {
              onTap();
              return false; // no long-press repeat for shop items
            },
          ),
        ],
      ),
    );
  }
}
