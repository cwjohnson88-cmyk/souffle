// Ingredient-quantity scaling. Given a line like "1 1/2 cups flour" and a
// factor, return "3 cups flour". Handles ints, decimals, simple and mixed
// fractions, unicode fractions (½ ⅓ …), and ranges ("2-3 cloves").
//
// It only rewrites the leading amount; the rest of the line is untouched. When
// no amount is found the line is returned unchanged.

const Map<String, double> _uni = {
  '½': 0.5, '⅓': 1 / 3, '⅔': 2 / 3, '¼': 0.25, '¾': 0.75,
  '⅕': 0.2, '⅖': 0.4, '⅗': 0.6, '⅘': 0.8,
  '⅙': 1 / 6, '⅚': 5 / 6, '⅛': 0.125, '⅜': 0.375, '⅝': 0.625, '⅞': 0.875,
};

/// Scale the leading quantity of [line] by [factor]. Ranges ("2-3") scale both
/// ends. Returns [line] unchanged if it doesn't start with a number.
String scaleIngredient(String line, double factor) {
  if (factor == 1.0) return line;
  final s = line.trimLeft();
  final lead = s.length - line.trimLeft().length; // usually 0
  // range: N-M or N–M (optionally with fractions/unicode on each side)
  final range = RegExp(r'^([\d.¼½¾⅓⅔⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚⅐⅑⅒ ]+?)\s*[-–]\s*([\d.¼½¾⅓⅔⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚⅐⅑⅒ ]+?)(\s|$)')
      .firstMatch(s);
  if (range != null) {
    final a = _parse(range.group(1)!.trim());
    final b = _parse(range.group(2)!.trim());
    if (a != null && b != null) {
      final rest = s.substring(range.end - (range.group(3)!.isEmpty ? 0 : 1));
      return '${_fmt(a * factor)}-${_fmt(b * factor)}$rest';
    }
  }
  final m = _leading(s);
  if (m == null) return line;
  final scaled = _fmt(m.$1 * factor);
  return ' ' * lead + scaled + s.substring(m.$2);
}

/// Parse the leading number of [s]; returns (value, charsConsumed) or null.
(double, int)? _leading(String s) {
  // mixed number: "1 1/2" or "1 ½"
  final mixed = RegExp(r'^(\d+)\s+(\d+)\s*/\s*(\d+)').firstMatch(s);
  if (mixed != null) {
    final v = double.parse(mixed.group(1)!) +
        double.parse(mixed.group(2)!) / double.parse(mixed.group(3)!);
    return (v, mixed.end);
  }
  final mixedUni = RegExp(r'^(\d+)\s*([¼½¾⅓⅔⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚⅐⅑⅒])').firstMatch(s);
  if (mixedUni != null && _uni.containsKey(mixedUni.group(2))) {
    return (double.parse(mixedUni.group(1)!) + _uni[mixedUni.group(2)]!,
        mixedUni.end);
  }
  final frac = RegExp(r'^(\d+)\s*/\s*(\d+)').firstMatch(s);
  if (frac != null) {
    return (double.parse(frac.group(1)!) / double.parse(frac.group(2)!),
        frac.end);
  }
  if (s.isNotEmpty && _uni.containsKey(s[0])) return (_uni[s[0]]!, 1);
  final dec = RegExp(r'^\d+(\.\d+)?').firstMatch(s);
  if (dec != null) return (double.parse(dec.group(0)!), dec.end);
  return null;
}

double? _parse(String s) {
  final m = _leading(s);
  return m?.$1;
}

/// Format a scaled amount back to a friendly string (whole, mixed fraction to
/// the nearest eighth, or one decimal as a fallback).
String _fmt(double v) {
  if (v <= 0) return '0';
  final whole = v.floor();
  final frac = v - whole;
  const eighths = {
    0: '', 1: '⅛', 2: '¼', 3: '⅜', 4: '½', 5: '⅝', 6: '¾', 7: '⅞', 8: ''
  };
  final e = (frac * 8).round();
  if (e == 0) return '$whole';
  if (e == 8) return '${whole + 1}';
  final f = eighths[e]!;
  // only trust the eighth if it's close to the real value
  if ((frac - e / 8).abs() < 0.04) {
    return whole == 0 ? f : '$whole$f';
  }
  final r = (v * 100).round() / 100;
  return r == r.roundToDouble() ? '${r.toInt()}' : '$r';
}
