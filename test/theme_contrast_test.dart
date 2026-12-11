import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/ui/theme/tokens.dart';

double _lin(double c) => c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _lum(Color c) => 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b);

double contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final (name, t) in [('dark', RigColors.dark), ('light', RigColors.light)]) {
    group('$name theme', () {
      final backgrounds = {'bg': t.bg, 'cardBg': t.cardBg, 'rigPanelBg': t.rigPanelBg};
      final textTokens = {
        'text': t.text,
        'textDim': t.textDim,
        'textMuted': t.textMuted,
        'money': t.money,
        'cyan': t.cyan,
        'clock': t.clock,
        'hbm': t.hbm,
        'psuBright': t.psuBright,
        'token': t.token,
        'usersLight': t.usersLight,
        'request': t.request,
        'temp': t.temp,
        'danger': t.danger,
        'bottleneck': t.bottleneck,
        'heat': t.heat,
      };
      final lineTokens = {
        'cluster': t.cluster,
        'coreBorder': t.coreBorder,
        'users': t.users,
        'psu': t.psu,
        'moneyLine': t.moneyLine,
        'selected': t.selected,
        'cyanAlt': t.cyanAlt,
      };

      for (final bg in backgrounds.entries) {
        for (final tok in textTokens.entries) {
          test('${tok.key} text on ${bg.key} ≥ 4.5', () {
            expect(contrast(tok.value, bg.value), greaterThanOrEqualTo(4.5));
          });
        }
        for (final tok in lineTokens.entries) {
          test('${tok.key} line on ${bg.key} ≥ 3', () {
            expect(contrast(tok.value, bg.value), greaterThanOrEqualTo(3.0));
          });
        }
      }

      test('buy button text ≥ 4.5', () => expect(contrast(t.buyText, t.buyFill), greaterThanOrEqualTo(4.5)));
      test('text on cyan (active tab) ≥ 4.5', () => expect(contrast(t.onCyan, t.cyan), greaterThanOrEqualTo(4.5)));
    });
  }
}
