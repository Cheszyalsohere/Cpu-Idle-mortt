import 'dart:math' as math;
import 'dart:ui';

import '../../core/economy/format.dart';
import '../layout.dart';
import '../rig_frame.dart';
import 'rig_paint.dart';

/// Center bottom: TOKENIZER bar, queue zone (legend, DITOLAK, funnel, status), USERS bar.
abstract final class PipelinePainter {
  static final _funnel = Path();

  static void paint(Canvas canvas, RigLayout l, RigFrame f, RigPaint p, double shownQueue) {
    _tokenizer(canvas, l.tokenizer, f, p);
    _queue(canvas, l.queueZone, f, p, shownQueue);
    _users(canvas, l.users, f, p);
  }

  static void _tokenizer(Canvas canvas, Rect r, RigFrame f, RigPaint p) {
    final s = p.s;
    final c = p.c.token;
    p.panel(canvas, r, c, radius: 6, tint: 0.1);
    p.label(canvas, 'TOKENIZER', Offset(r.left + 7 * s, r.center.dy - 5 * s), c);
    p.text(
      canvas,
      '1 req → ${f.tokPerReq} tok',
      Offset(r.right - 7 * s, r.center.dy),
      p.style(9.5, p.c.text),
      align: 1,
      vAlign: 0.5,
    );
  }

  static void _queue(Canvas canvas, Rect r, RigFrame f, RigPaint p, double shownQueue) {
    final s = p.s;
    final green = p.c.moneyLine;

    // Legend (top-left) and DITOLAK (top-right).
    final ly = r.top + 2 * s;
    canvas.drawCircle(Offset(r.left + 4 * s, ly + 5 * s), 3 * s, p.fill(p.c.request));
    p.label(canvas, '50 req', Offset(r.left + 10 * s, ly), p.c.textMuted, size: 7.5);
    canvas.drawCircle(Offset(r.left + 4 * s, ly + 16 * s), 3 * s, p.fill(p.c.token));
    p.label(canvas, '100 tok', Offset(r.left + 10 * s, ly + 11 * s), p.c.textMuted, size: 7.5);

    final rejecting = f.rejected > 0.005;
    p.label(canvas, 'DITOLAK', Offset(r.right, ly), rejecting ? p.c.danger : p.c.textMuted, size: 7.5, align: 1);
    p.text(
      canvas,
      '${Fmt.compact(f.rejected)}/s',
      Offset(r.right, ly + 10 * s),
      p.style(10, rejecting ? p.c.danger : p.c.textMuted),
      align: 1,
    );

    // Funnel: wide top, narrow bottom.
    final fw = math.min(r.width * 0.42, 90 * s);
    final top = r.top + 4 * s;
    final bottom = r.bottom - 2 * s;
    final cx = r.center.dx;
    final nb = fw * 0.36;
    _funnel
      ..reset()
      ..moveTo(cx - fw / 2, top)
      ..lineTo(cx + fw / 2, top)
      ..lineTo(cx + nb / 2, bottom)
      ..lineTo(cx - nb / 2, bottom)
      ..close();
    canvas.drawPath(_funnel, p.fill(Color.alphaBlend(green.withValues(alpha: 0.06), p.c.rigPanelBg)));
    canvas.drawPath(_funnel, p.stroke(green, 1.5));

    // Blue column in the middle rises with queueFill.
    final frac = f.queueCap <= 0 ? 0.0 : (shownQueue / f.queueCap).clamp(0.0, 1.0);
    final colW = nb * 0.55;
    final colH = (bottom - top - 6 * s) * frac;
    if (colH > 0.5) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - colW / 2, bottom - 3 * s - colH, colW, colH),
          Radius.circular(2 * s),
        ),
        p.fill(p.c.request.withValues(alpha: 0.85)),
      );
    }

    // Status text left of the funnel bottom, rate right.
    final full = frac >= 0.999;
    final empty = f.queueFill < 0.5;
    final sx = cx - fw / 2 - 4 * s;
    p.text(
      canvas,
      '${f.queueFill.round()} / ${f.queueCap}',
      Offset(sx, bottom - 22 * s),
      p.style(10, p.c.text),
      align: 1,
    );
    p.label(
      canvas,
      full ? 'PENUH' : (empty ? 'KOSONG' : 'ANTRE'),
      Offset(sx, bottom - 10 * s),
      full ? p.c.danger : green,
      size: 7.5,
      align: 1,
    );
    final ex = cx + fw / 2 + 4 * s;
    p.text(canvas, '+${Fmt.compact(f.admitted)}/s', Offset(ex, bottom - 22 * s), p.style(10, p.c.request));
    p.label(
      canvas,
      'next ${f.queueDrainSeconds.toStringAsFixed(1)}s',
      Offset(ex, bottom - 10 * s),
      p.c.textMuted,
      size: 7.5,
    );
  }

  static void _users(Canvas canvas, Rect r, RigFrame f, RigPaint p) {
    final s = p.s;
    final c = p.c.users;
    p.panel(canvas, r, c, radius: 6, tint: 0.12);

    // Phone · laptop · phone icons.
    final y = r.center.dy;
    var x = r.left + 8 * s;
    final ic = p.stroke(p.c.usersLight, 1.3);
    void phone() {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y - 6 * s, 7 * s, 12 * s), Radius.circular(1.5 * s)),
        ic,
      );
      x += 11 * s;
    }

    phone();
    canvas
      ..drawRect(Rect.fromLTWH(x, y - 5 * s, 13 * s, 8 * s), ic)
      ..drawLine(Offset(x - 2 * s, y + 5 * s), Offset(x + 15 * s, y + 5 * s), ic);
    x += 19 * s;
    phone();

    p.label(canvas, 'USERS', Offset(x + 2 * s, y - 5 * s), p.c.usersLight);
    p.text(
      canvas,
      '${Fmt.compact(f.demand)} req/s',
      Offset(r.right - 8 * s, y),
      p.style(10.5, p.c.text),
      align: 1,
      vAlign: 0.5,
    );
  }
}
