
import 'package:flutter/painting.dart';

import '../../ui/theme/tokens.dart';

/// Shared paints, text cache and panel drawing for the rig (CLAUDE.md 10).
/// Reused across frames so `render` does not allocate much.
class RigPaint {
  RigPaint(this.c, this.s);

  final RigColors c;
  final double s;

  final _fill = Paint()..style = PaintingStyle.fill;
  final _stroke = Paint()..style = PaintingStyle.stroke;
  final _glow = Paint()
    ..style = PaintingStyle.stroke
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
  final _text = <String, TextPainter>{};
  final _styles = <int, TextStyle>{};

  Paint fill(Color color) => _fill..color = color;

  Paint stroke(Color color, [double width = 1]) => _stroke
    ..color = color
    ..strokeWidth = width * s;

  /// Neon panel in dark mode, flat bordered card in light mode (10.1).
  void panel(Canvas canvas, Rect r, Color color, {double radius = 8, double tint = 0.07, bool dashed = false}) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(radius * s));
    canvas.drawRRect(rr, fill(Color.alphaBlend(color.withValues(alpha: c.isDark ? tint : tint * 0.7), c.rigPanelBg)));
    if (dashed) {
      dashedRRect(canvas, rr, color.withValues(alpha: 0.7));
      return;
    }
    if (c.isDark) {
      _glow
        ..color = color.withValues(alpha: 0.35)
        ..strokeWidth = 4 * s;
      canvas.drawRRect(rr, _glow);
    }
    canvas.drawRRect(rr, stroke(color, 1.5));
  }

  void dashedRRect(Canvas canvas, RRect rr, Color color) {
    final path = Path()..addRRect(rr);
    final p = stroke(color, 1.2);
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 4 * s), p);
        d += 7 * s;
      }
    }
  }

  TextStyle style(double size, Color color, {bool mono = true, FontWeight weight = FontWeight.w700}) {
    final key = Object.hash(size, color, mono, weight);
    return _styles[key] ??= mono
        ? Tokens.mono(size: size * s, color: color, weight: weight)
        : Tokens.ui(size: size * s, color: color, weight: weight, letterSpacing: 0.6);
  }

  /// Draw [text] with [align] relative to [at]: 0 = left, 0.5 = center, 1 = right.
  /// Returns the text size.
  Size text(
    Canvas canvas,
    String text,
    Offset at,
    TextStyle style, {
    double align = 0,
    double vAlign = 0,
    double? maxWidth,
  }) {
    final key = '$text|${style.hashCode}|$maxWidth';
    final tp = _text[key] ??= _layout(text, style, maxWidth);
    if (_text.length > 600) _text.clear();
    tp.paint(canvas, Offset(at.dx - tp.width * align, at.dy - tp.height * vAlign));
    return tp.size;
  }

  TextPainter _layout(String text, TextStyle style, double? maxWidth) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: maxWidth == null ? null : '…',
  )..layout(maxWidth: maxWidth ?? double.infinity);

  /// Small caps label in the panel's color.
  void label(
    Canvas canvas,
    String t,
    Offset at,
    Color color, {
    double size = 8.5,
    double align = 0,
    double? maxWidth,
  }) => text(
    canvas,
    t,
    at,
    style(size, color, mono: false, weight: FontWeight.w800),
    align: align,
    maxWidth: maxWidth,
  );

  /// Horizontal bar: background track + fill fraction.
  void bar(Canvas canvas, Rect r, double frac, Color color, {Color? track}) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));
    canvas.drawRRect(rr, fill(track ?? c.divider));
    final f = frac.clamp(0.0, 1.0);
    if (f <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(r.left, r.top, r.width * f, r.height), Radius.circular(r.height / 2)),
      fill(color),
    );
  }
}
