import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/theme_controller.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'assistant_sheet.dart';
import 'kamus_sheet.dart';

/// Settings sheet (tap avatar): theme choice (CLAUDE.md 10.1).
Future<void> showSettingsSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: context.rig.cardBg,
  barrierColor: context.rig.scrim,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
  builder: (_) => const _SettingsSheet(),
);

class _SettingsSheet extends ConsumerWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rig;
    final sc = context.sc;
    final mode = ref.watch(themeModeProvider);
    const options = [(ThemeMode.system, 'IKUT SISTEM'), (ThemeMode.dark, 'GELAP'), (ThemeMode.light, 'TERANG')];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16 * sc, 14 * sc, 16 * sc, 20 * sc),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36 * sc,
                height: 4 * sc,
                decoration: BoxDecoration(color: c.divider, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            SizedBox(height: 14 * sc),
            Text(
              'PENGATURAN',
              style: Tokens.mono(size: 15 * sc, color: c.text, weight: FontWeight.w700),
            ),
            SizedBox(height: 16 * sc),
            const Caps('TEMA'),
            SizedBox(height: 8 * sc),
            Row(
              children: [
                for (final (m, label) in options) ...[
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: m == mode,
                      child: GestureDetector(
                        onTap: () => ref.read(themeModeProvider.notifier).set(m),
                        child: Container(
                          height: 38 * sc,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: m == mode ? c.cyan : Colors.transparent,
                            borderRadius: BorderRadius.circular(8 * sc),
                            border: Border.all(color: m == mode ? c.cyan : c.cardBorder, width: 1.5),
                          ),
                          child: Text(
                            label,
                            style: Tokens.mono(
                              size: 11 * sc,
                              weight: FontWeight.w700,
                              color: m == mode ? c.onCyan : c.textDim,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (m != options.last.$1) SizedBox(width: 8 * sc),
                ],
              ],
            ),
            SizedBox(height: 18 * sc),
            const Caps('BELAJAR'),
            SizedBox(height: 8 * sc),
            Semantics(
              button: true,
              child: GestureDetector(
                onTap: () {
                  Navigator.of(context).pop();
                  showAssistantSheet(context, ref);
                },
                child: Container(
                  height: 42 * sc,
                  margin: EdgeInsets.only(bottom: 8 * sc),
                  padding: EdgeInsets.symmetric(horizontal: 12 * sc),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8 * sc),
                    border: Border.all(color: c.cyan, width: 1.5),
                  ),
                  child: Row(children: [
                    Icon(Icons.smart_toy_outlined, size: 16 * sc, color: c.cyan),
                    SizedBox(width: 8 * sc),
                    Text('ASISTEN RIG', style: Tokens.mono(size: 12 * sc, color: c.cyan, weight: FontWeight.w700)),
                    const Spacer(),
                    Text('cek rig & kuis', style: Tokens.ui(size: 11 * sc, color: c.textMuted)),
                  ]),
                ),
              ),
            ),
            Semantics(
              button: true,
              child: GestureDetector(
                onTap: () {
                  Navigator.of(context).pop();
                  showKamusSheet(context, ref, 'bottleneck');
                },
                child: Container(
                  height: 42 * sc,
                  padding: EdgeInsets.symmetric(horizontal: 12 * sc),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8 * sc),
                    border: Border.all(color: c.cyan, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.menu_book_outlined, size: 16 * sc, color: c.cyan),
                      SizedBox(width: 8 * sc),
                      Text(
                        'KAMUS RIG',
                        style: Tokens.mono(size: 12 * sc, color: c.cyan, weight: FontWeight.w700),
                      ),
                      const Spacer(),
                      Text(
                        'komponen & dunia nyata',
                        style: Tokens.ui(size: 11 * sc, color: c.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
