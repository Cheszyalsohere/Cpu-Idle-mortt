import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';

OverlayEntry? _current;

/// Short celebration over the screen: a card that pops in plus a burst of dots
/// (job done, chip active). Taps pass through; it removes itself.
void showCelebration(
  BuildContext context, {
  required String title,
  required String subtitle,
  required Color color,
  IconData icon = Icons.check_circle_outline,
  bool big = false,
}) {
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  HapticFeedback.mediumImpact();
  _current?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Celebration(
      title: title,
      subtitle: subtitle,
      color: color,
      icon: icon,
      big: big,
      onDone: () {
        if (_current == entry) _current = null;
        if (entry.mounted) entry.remove();
      },
    ),
  );
  _current = entry;
  overlay.insert(entry);
}

class _Celebration extends StatefulWidget {
  const _Celebration({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.icon,
    required this.big,
    required this.onDone,
  });

  final String title, subtitle;
  final Color color;
  final IconData icon;
  final bool big;
  final VoidCallback onDone;

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.big ? 2600 : 1800),
  )..forward().whenComplete(widget.onDone);

  // Burst directions and speeds, fixed per celebration.
  late final List<(double, double, double)> _dots = () {
    final r = math.Random();
    return [
      for (var i = 0; i < (widget.big ? 36 : 22); i++)
        (r.nextDouble() * math.pi * 2, 0.6 + r.nextDouble() * 0.4, 2.5 + r.nextDouble() * 2.5),
    ];
  }();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return IgnorePointer(
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: _a,
          builder: (context, _) {
            final t = _a.value;
            // Pop in over the first 15%, hold, fade out over the last 20%.
            final inT = Curves.easeOutBack.transform((t / 0.15).clamp(0.0, 1.0));
            final fade = t < 0.8 ? 1.0 : 1 - (t - 0.8) / 0.2;
            return Align(
              alignment: const Alignment(0, -0.25),
              child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                if (!calm)
                  CustomPaint(
                    size: Size.square(260 * sc),
                    painter: _BurstPainter(_dots, t, widget.color, sc),
                  ),
                Opacity(
                  opacity: fade.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: calm ? 1 : 0.6 + 0.4 * inT,
                    child: Container(
                      width: (widget.big ? 300 : 260) * sc,
                      padding: EdgeInsets.fromLTRB(16 * sc, 14 * sc, 16 * sc, 14 * sc),
                      decoration: BoxDecoration(
                        color: c.cardBg,
                        borderRadius: BorderRadius.circular(14 * sc),
                        border: Border.all(color: widget.color, width: 1.8),
                        boxShadow: [
                          BoxShadow(
                            color: c.isDark ? widget.color.withValues(alpha: 0.35) : const Color(0x220F141F),
                            blurRadius: c.isDark ? 22 : 10,
                          ),
                        ],
                      ),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(widget.icon, size: (widget.big ? 34 : 26) * sc, color: widget.color),
                        SizedBox(height: 6 * sc),
                        Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          style: Tokens.mono(
                            size: (widget.big ? 18 : 15) * sc,
                            weight: FontWeight.w800,
                            color: widget.color,
                            letterSpacing: 1.5,
                          ),
                        ),
                        SizedBox(height: 4 * sc),
                        Text(
                          widget.subtitle,
                          textAlign: TextAlign.center,
                          style: Tokens.ui(size: 13 * sc, color: c.text),
                        ),
                      ]),
                    ),
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.dots, this.t, this.color, this.sc);
  final List<(double, double, double)> dots;
  final double t;
  final Color color;
  final double sc;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final p = Paint();
    // Dots fly out during the first half and fade.
    final k = (t / 0.55).clamp(0.0, 1.0);
    if (k >= 1) return;
    final dist = Curves.easeOutCubic.transform(k) * size.width / 2;
    for (final (angle, speed, radius) in dots) {
      final o = center + Offset(math.cos(angle), math.sin(angle)) * dist * speed;
      p.color = color.withValues(alpha: (1 - k) * 0.9);
      canvas.drawCircle(o, radius * sc, p);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
