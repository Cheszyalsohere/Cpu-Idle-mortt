import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Color tokens for one theme (CLAUDE.md 10.1). Read with `context.rig`.
@immutable
class RigColors extends ThemeExtension<RigColors> {
  const RigColors({
    required this.isDark,
    required this.bg,
    required this.rigPanelBg,
    required this.rigBorder,
    required this.divider,
    required this.text,
    required this.textDim,
    required this.textMuted,
    required this.money,
    required this.moneyLine,
    required this.moneyBg,
    required this.buyFill,
    required this.buyText,
    required this.cyan,
    required this.cyanAlt,
    required this.onCyan,
    required this.clock,
    required this.hbm,
    required this.psu,
    required this.psuBright,
    required this.cluster,
    required this.coreBorder,
    required this.coreFill,
    required this.selected,
    required this.token,
    required this.users,
    required this.usersLight,
    required this.request,
    required this.heat,
    required this.temp,
    required this.danger,
    required this.bottleneck,
    required this.cardBg,
    required this.cardBorder,
    required this.disabledFill,
    required this.scrim,
  });

  final bool isDark;
  final Color bg, rigPanelBg, rigBorder, divider;
  final Color text, textDim, textMuted;
  final Color money, moneyLine, moneyBg, buyFill, buyText;
  final Color cyan, cyanAlt, onCyan;
  final Color clock, hbm, psu, psuBright, cluster, coreBorder, coreFill, selected;
  final Color token, users, usersLight, request, heat, temp, danger, bottleneck;
  final Color cardBg, cardBorder, disabledFill, scrim;

  static const dark = RigColors(
    isDark: true,
    bg: Color(0xFF05060A),
    rigPanelBg: Color(0xFF07090F),
    rigBorder: Color(0xFF161B28),
    divider: Color(0xFF141824),
    text: Color(0xFFEEF1F6),
    textDim: Color(0xFFA9B0BF),
    textMuted: Color(0xFF7A8294),
    money: Color(0xFF9BFF4D),
    moneyLine: Color(0xFF5BD84A),
    moneyBg: Color(0xFF0C1A0A),
    buyFill: Color(0xFF5BD84A),
    buyText: Color(0xFF05060A),
    cyan: Color(0xFF4DD7FF),
    cyanAlt: Color(0xFF2BB8D9),
    onCyan: Color(0xFF05060A),
    clock: Color(0xFFFF9F43),
    hbm: Color(0xFF9B7BFF),
    psu: Color(0xFFE5B92A),
    psuBright: Color(0xFFFFD23F),
    cluster: Color(0xFF7B5CFF),
    coreBorder: Color(0xFF2DD4BF),
    coreFill: Color(0xFF0F3B3A),
    selected: Color(0xFFFF9F43),
    token: Color(0xFFFFB020),
    users: Color(0xFF3A6BFF),
    usersLight: Color(0xFF7EA2FF),
    request: Color(0xFF4D8BFF),
    heat: Color(0xFFFF3DCB),
    temp: Color(0xFF4DD7FF),
    danger: Color(0xFFFF4B4B),
    bottleneck: Color(0xFFFF7A2F),
    cardBg: Color(0xFF0E111B),
    cardBorder: Color(0xFF1C2232),
    disabledFill: Color(0xFF1A1F2C),
    scrim: Color(0x99000000),
  );

  static const light = RigColors(
    isDark: false,
    bg: Color(0xFFF3F5F9),
    rigPanelBg: Color(0xFFFFFFFF),
    rigBorder: Color(0xFFD3DAE6),
    divider: Color(0xFFE1E6EE),
    text: Color(0xFF0F141F),
    textDim: Color(0xFF3F4757),
    textMuted: Color(0xFF5E6676),
    money: Color(0xFF1F7A17),
    moneyLine: Color(0xFF289A1B),
    moneyBg: Color(0xFFE6F6E0),
    buyFill: Color(0xFF1F7A17),
    buyText: Color(0xFFFFFFFF),
    cyan: Color(0xFF0A7399),
    cyanAlt: Color(0xFF0B6F92),
    onCyan: Color(0xFFFFFFFF),
    clock: Color(0xFFA8540A),
    hbm: Color(0xFF6544D9),
    psu: Color(0xFF8A6900),
    psuBright: Color(0xFF8A6900),
    cluster: Color(0xFF5A3DDB),
    coreBorder: Color(0xFF0E8C7E),
    coreFill: Color(0xFFD4F2EE),
    selected: Color(0xFFA8540A),
    token: Color(0xFF8F5B00),
    users: Color(0xFF2853D6),
    usersLight: Color(0xFF3D62D8),
    request: Color(0xFF2A63D6),
    heat: Color(0xFFB8178F),
    temp: Color(0xFF0A7399),
    danger: Color(0xFFCC2424),
    bottleneck: Color(0xFFB84A12),
    cardBg: Color(0xFFFFFFFF),
    cardBorder: Color(0xFFD3DAE6),
    disabledFill: Color(0xFFE4E8EF),
    scrim: Color(0x590F141F),
  );

  /// Neon panel in dark mode, soft card with neutral shadow in light mode.
  BoxDecoration panel(Color c, {double radius = Tokens.rPanel, bool glow = true}) => BoxDecoration(
        color: Color.alphaBlend(c.withValues(alpha: isDark ? 0.06 : 0.05), rigPanelBg),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c, width: 1.5),
        boxShadow: !glow
            ? null
            : isDark
                ? [BoxShadow(color: c.withValues(alpha: 0.3), blurRadius: 10)]
                : const [BoxShadow(color: Color(0x140F141F), blurRadius: 8, offset: Offset(0, 2))],
      );

  @override
  RigColors copyWith() => this;

  @override
  RigColors lerp(ThemeExtension<RigColors>? other, double t) => t < 0.5 ? this : (other as RigColors? ?? this);
}

extension RigContext on BuildContext {
  RigColors get rig => Theme.of(this).extension<RigColors>()!;

  /// Scale factor from the 390-wide design.
  double get sc => MediaQuery.sizeOf(this).width / Tokens.baseWidth;
}

/// Radii, base size and fonts (CLAUDE.md 10.2).
abstract final class Tokens {
  static const rPanel = 10.0;
  static const rCard = 10.0;
  static const rPill = 999.0;
  static const rCore = 2.0;
  static const baseWidth = 390.0;

  static TextStyle ui({double size = 14, FontWeight weight = FontWeight.w500, Color? color, double? letterSpacing}) =>
      GoogleFonts.geist(fontSize: size, fontWeight: weight, color: color, letterSpacing: letterSpacing);

  static TextStyle mono({double size = 14, FontWeight weight = FontWeight.w600, Color? color, double? letterSpacing}) =>
      GoogleFonts.geistMono(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

ThemeData buildTheme(RigColors c) {
  final base = ThemeData(
    brightness: c.isDark ? Brightness.dark : Brightness.light,
    useMaterial3: true,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  return base.copyWith(
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    dividerColor: c.divider,
    colorScheme: (c.isDark ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
      surface: c.bg,
      primary: c.cyan,
      secondary: c.money,
      error: c.danger,
      onSurface: c.text,
    ),
    textTheme: GoogleFonts.geistTextTheme(base.textTheme).apply(bodyColor: c.text, displayColor: c.text),
    extensions: [c],
  );
}
