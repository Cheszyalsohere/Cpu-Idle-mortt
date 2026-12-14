// Number formatting for the UI: $2.84M, 1,940,000, 4.00 GHz, 6h 36m. Pure Dart.

import 'dart:math' as math;

abstract final class Fmt {
  static const _suffixes = ['', 'K', 'M', 'B', 'T', 'Qa', 'Qi', 'Sx', 'Sp', 'Oc', 'No', 'Dc'];

  /// Compact with 3 significant digits: 950, 9.00K, 76.7K, 129K, 2.84M.
  /// Values below 1000 are shown as whole numbers (or 2 decimals when < 10 and fractional).
  static String compact(double v) {
    if (v.isNaN) return '0';
    if (v.isInfinite) return v > 0 ? '∞' : '-∞';
    final neg = v < 0;
    final a = v.abs();
    String body;
    if (a < 1000) {
      body = (a < 10 && a != a.roundToDouble()) ? a.toStringAsFixed(2) : a.round().toString();
      if (body == '1000') body = '1.00K';
    } else {
      var tier = (math.log(a) / math.ln10 / 3).floor();
      if (tier >= _suffixes.length) return '${neg ? '-' : ''}${a.toStringAsExponential(2)}';
      var scaled = a / math.pow(1000, tier);
      // Rounding can push 999.5 → 1000; move to the next tier.
      if (double.parse(_sig3(scaled)) >= 1000 && tier + 1 < _suffixes.length) {
        tier++;
        scaled = a / math.pow(1000, tier);
      }
      body = '${_sig3(scaled)}${_suffixes[tier]}';
    }
    return '${neg ? '-' : ''}$body';
  }

  static String _sig3(double x) {
    if (x >= 100) return x.toStringAsFixed(0);
    if (x >= 10) return x.toStringAsFixed(1);
    return x.toStringAsFixed(2);
  }

  /// Money: $2.84M, $50, $0.12 for tiny values like billing.
  static String money(double v) {
    if (v >= 1e299) return '\$∞';
    if (v.abs() < 1 && v != 0) return '\$${v.toStringAsFixed(v.abs() < 0.1 ? 3 : 2)}';
    return v < 0 ? '-\$${compact(-v)}' : '\$${compact(v)}';
  }

  /// Integer with thousands separators: 1,940,000.
  static String grouped(double v) {
    final s = v.round().abs().toString();
    final b = StringBuffer(v < 0 ? '-' : '');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }

  static String ghz(double v) => '${v.toStringAsFixed(2)} GHz';

  /// Watts: 950 W, 12 kW, 1.20 MW.
  static String watts(double w) {
    if (w < 1000) return '${w.round()} W';
    if (w < 1e6) return '${_trim(w / 1000)} kW';
    return '${_trim(w / 1e6)} MW';
  }

  static String _trim(double x) => x >= 10 ? x.round().toString() : x.toStringAsFixed(1);

  /// Duration: 45s, 1m 30s, 22m, 6h 36m, 3d 13h.
  static String duration(double seconds) {
    final s = seconds.ceil().clamp(0, 1 << 31);
    if (s < 60) return '${s}s';
    final d = s ~/ 86400, h = (s % 86400) ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
    if (d > 0) return '${d}d ${h}h';
    if (h > 0) return m > 0 ? '${h}h ${m}m' : '${h}h';
    return sec > 0 ? '${m}m ${sec}s' : '${m}m';
  }
}
