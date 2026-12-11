import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens (CLAUDE.md section 10). Single source of colors, radii, fonts.
abstract final class Tokens {
  // Surfaces
  static const bg = Color(0xFF05060A);
  static const rigPanelBg = Color(0xFF07090F);
  static const rigBorder = Color(0xFF161B28);
  static const divider = Color(0xFF141824);

  // Text
  static const text = Color(0xFFEEF1F6);
  static const textDim = Color(0xFFA9B0BF);
  static const textMuted = Color(0xFF7A8294);

  // Money
  static const money = Color(0xFF9BFF4D);
  static const moneyLine = Color(0xFF5BD84A);
  static const moneyBg = Color(0xFF0C1A0A);

  // Accent (active tab, Rig nav, boost)
  static const cyan = Color(0xFF4DD7FF);
  static const cyanAlt = Color(0xFF2BB8D9);

  // Subsystems
  static const clock = Color(0xFFFF9F43);
  static const hbm = Color(0xFF9B7BFF);
  static const psu = Color(0xFFE5B92A);
  static const psuBright = Color(0xFFFFD23F);
  static const cluster = Color(0xFF7B5CFF);
  static const coreBorder = Color(0xFF2DD4BF);
  static const coreFill = Color(0xFF0F3B3A);
  static const selected = Color(0xFFFF9F43);
  static const token = Color(0xFFFFB020);
  static const users = Color(0xFF3A6BFF);
  static const usersLight = Color(0xFF7EA2FF);
  static const request = Color(0xFF4D8BFF);
  static const heat = Color(0xFFFF3DCB);
  static const temp = Color(0xFF4DD7FF);
  static const danger = Color(0xFFFF4B4B);
  static const bottleneck = Color(0xFFFF7A2F);

  // Cards
  static const cardBg = Color(0xFF0E111B);
  static const cardBorder = Color(0xFF1C2232);

  // Radii
  static const rPanel = 10.0;
  static const rCard = 10.0;
  static const rPill = 999.0;
  static const rCore = 2.0;

  /// Design base width (390x844). Scale = screenWidth / baseWidth.
  static const baseWidth = 390.0;

  /// UI font (Geist).
  static TextStyle ui({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color color = text,
    double? letterSpacing,
  }) =>
      GoogleFonts.geist(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
      );

  /// Number font (Geist Mono, tabular figures).
  static TextStyle mono({
    double size = 14,
    FontWeight weight = FontWeight.w600,
    Color color = text,
    double? letterSpacing,
  }) =>
      GoogleFonts.geistMono(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Neon panel: 1.5px subsystem border + glow, dark fill tinted with the same color.
  static BoxDecoration neonPanel(Color c, {double radius = rPanel}) =>
      BoxDecoration(
        color: Color.alphaBlend(c.withValues(alpha: 0.06), rigPanelBg),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c, width: 1.5),
        boxShadow: [BoxShadow(color: c.withValues(alpha: 0.3), blurRadius: 10)],
      );
}

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  return base.copyWith(
    scaffoldBackgroundColor: Tokens.bg,
    canvasColor: Tokens.bg,
    dividerColor: Tokens.divider,
    colorScheme: const ColorScheme.dark(
      surface: Tokens.bg,
      primary: Tokens.cyan,
      secondary: Tokens.money,
      error: Tokens.danger,
      onSurface: Tokens.text,
    ),
    textTheme: GoogleFonts.geistTextTheme(base.textTheme).apply(
      bodyColor: Tokens.text,
      displayColor: Tokens.text,
    ),
  );
}
