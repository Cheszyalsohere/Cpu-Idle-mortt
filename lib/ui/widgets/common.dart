import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';

/// One-line toast floating above the bottom area (~2.5 s).
void showToast(BuildContext context, String text, {Color? accent, double bottom = 250}) {
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  final c = context.rig;
  final sc = context.sc;
  _currentToast?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Positioned(
      left: 16 * sc,
      right: 16 * sc,
      bottom: bottom * sc,
      child: IgnorePointer(
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12 * sc, vertical: 9 * sc),
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(Tokens.rCard),
              border: Border(left: BorderSide(color: accent ?? c.cyan, width: 3)),
              boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 12, offset: Offset(0, 4))],
            ),
            child: Text(text, style: Tokens.ui(size: 13 * sc, color: c.text)),
          ),
        ),
      ),
    ),
  );
  _currentToast = entry;
  overlay.insert(entry);
  Timer(const Duration(milliseconds: 2500), () {
    if (_currentToast == entry) _currentToast = null;
    if (entry.mounted) entry.remove();
  });
}

OverlayEntry? _currentToast;

void showSoon(BuildContext context, String what) => showToast(context, '$what: Segera');

/// Green price button. Long-press repeats [onTap] while held (8.1).
class BuyButton extends StatefulWidget {
  const BuyButton({
    super.key,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.height = 30,
    this.icon,
  });

  final String label;
  final bool enabled;
  final bool Function() onTap;
  final double height;
  final IconData? icon;

  @override
  State<BuyButton> createState() => _BuyButtonState();
}

class _BuyButtonState extends State<BuyButton> {
  Timer? _repeat;

  void _start() {
    _repeat?.cancel();
    _repeat = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (widget.onTap()) {
        HapticFeedback.selectionClick();
      } else {
        _stop();
      }
    });
  }

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final on = widget.enabled;
    return Semantics(
      button: true,
      enabled: on,
      label: widget.label,
      child: GestureDetector(
        onTap: on
            ? () {
                if (widget.onTap()) HapticFeedback.lightImpact();
              }
            : null,
        onLongPressStart: on ? (_) => _start() : null,
        onLongPressEnd: (_) => _stop(),
        onLongPressCancel: _stop,
        child: Container(
          height: widget.height * sc,
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: 8 * sc),
          decoration: BoxDecoration(
            color: on ? c.buyFill : c.disabledFill,
            borderRadius: BorderRadius.circular(8 * sc),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 14 * sc, color: on ? c.buyText : c.textMuted),
                SizedBox(width: 4 * sc),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Tokens.mono(size: 13 * sc, weight: FontWeight.w700, color: on ? c.buyText : c.textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small label text in caps (section headers, unit labels).
class Caps extends StatelessWidget {
  const Caps(this.text, {super.key, this.color, this.size = 10});
  final String text;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Tokens.ui(
          size: size * context.sc,
          weight: FontWeight.w700,
          color: color ?? context.rig.textMuted,
          letterSpacing: 0.8,
        ),
      );
}

/// Gem icon + count.
class GemCount extends StatelessWidget {
  const GemCount(this.gems, {super.key});
  final int gems;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.diamond_outlined, size: 14 * sc, color: c.usersLight),
      SizedBox(width: 3 * sc),
      Text('$gems', style: Tokens.mono(size: 12 * sc, color: c.text)),
    ]);
  }
}
