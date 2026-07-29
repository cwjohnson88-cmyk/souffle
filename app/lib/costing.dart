// Auto-costing engine: estimate a recipe's food cost by matching its ingredient
// lines against the ingredient price book, with unit conversion where possible.
//
// It's an ESTIMATE — presented line-by-line for review, never applied silently.
import 'models.dart';

const _uni = <String, double>{
  '¼': .25, '½': .5, '¾': .75, '⅓': 1 / 3, '⅔': 2 / 3, '⅛': .125,
  '⅜': .375, '⅝': .625, '⅞': .875, '⅕': .2, '⅖': .4, '⅗': .6, '⅘': .8,
  '⅙': 1 / 6, '⅚': 5 / 6, '⅐': 1 / 7, '⅑': 1 / 9, '⅒': .1,
};

// unit -> (category, factor-to-category-base). weight base=gram, volume=ml,
// count base=each. Only same-category units convert to each other.
const _units = <String, ({String cat, double f})>{
  // weight (grams)
  'g': (cat: 'w', f: 1), 'gram': (cat: 'w', f: 1),
  'mg': (cat: 'w', f: 0.001), 'kg': (cat: 'w', f: 1000),
  'kilogram': (cat: 'w', f: 1000),
  'oz': (cat: 'w', f: 28.3495), 'ounce': (cat: 'w', f: 28.3495),
  'lb': (cat: 'w', f: 453.592), 'pound': (cat: 'w', f: 453.592),
  // volume (ml)
  'ml': (cat: 'v', f: 1), 'milliliter': (cat: 'v', f: 1),
  'millilitre': (cat: 'v', f: 1), 'cc': (cat: 'v', f: 1),
  'l': (cat: 'v', f: 1000), 'liter': (cat: 'v', f: 1000),
  'litre': (cat: 'v', f: 1000),
  'tsp': (cat: 'v', f: 4.92892), 'teaspoon': (cat: 'v', f: 4.92892),
  'tbsp': (cat: 'v', f: 14.7868), 'tablespoon': (cat: 'v', f: 14.7868),
  'tbs': (cat: 'v', f: 14.7868),
  'cup': (cat: 'v', f: 236.588),
  'floz': (cat: 'v', f: 29.5735),
  'pint': (cat: 'v', f: 473.176), 'pt': (cat: 'v', f: 473.176),
  'quart': (cat: 'v', f: 946.353), 'qt': (cat: 'v', f: 946.353),
  'gallon': (cat: 'v', f: 3785.41), 'gal': (cat: 'v', f: 3785.41),
  // generic count — these are genuinely interchangeable
  'each': (cat: 'c', f: 1), 'ea': (cat: 'c', f: 1), 'ct': (cat: 'c', f: 1),
  'piece': (cat: 'c', f: 1), 'pc': (cat: 'c', f: 1), 'pcs': (cat: 'c', f: 1),
  'dozen': (cat: 'c', f: 12), 'doz': (cat: 'c', f: 12),
  'pair': (cat: 'c', f: 2),
  // Descriptor counts each get their OWN category. A clove is not a head and a
  // slice is not a pack — letting them interconvert 1:1 produced confidently
  // wrong costs (3 slices of bacon priced as 3 whole packs).
  'clove': (cat: 'u:clove', f: 1),
  'can': (cat: 'u:can', f: 1),
  'jar': (cat: 'u:jar', f: 1),
  'bunch': (cat: 'u:bunch', f: 1),
  'stalk': (cat: 'u:stalk', f: 1),
  'sprig': (cat: 'u:sprig', f: 1),
  'leaf': (cat: 'u:leaf', f: 1),
  'slice': (cat: 'u:slice', f: 1),
  'head': (cat: 'u:head', f: 1),
  'stick': (cat: 'u:stick', f: 1),
  'sheet': (cat: 'u:sheet', f: 1),
  'packet': (cat: 'u:pack', f: 1),
  'pack': (cat: 'u:pack', f: 1),
  'bottle': (cat: 'u:bottle', f: 1),
};

const _connectors = {
  'or', 'of', 'a', 'an', 'the', 'plus', 'and', 'about', 'approx',
  'approximately', 'to', 'x', 'large', 'small', 'medium',
};

String _singular(String w) {
  if (w.length > 3 && w.endsWith('ies')) {
    return '${w.substring(0, w.length - 3)}y'; // berries -> berry
  }
  if (w.length > 4 && (w.endsWith('oes') || w.endsWith('ches') ||
      w.endsWith('shes') || w.endsWith('xes') || w.endsWith('sses'))) {
    return w.substring(0, w.length - 2); // tomatoes -> tomato, glasses -> glass
  }
  // length > 2 so "lbs"/"kgs"/"ozs" singularise to real units
  if (w.length > 2 && w.endsWith('s') && !w.endsWith('ss')) {
    return w.substring(0, w.length - 1);
  }
  return w;
}

/// Look a unit token up (singularised) in the table.
({String cat, double f})? _unitInfo(String raw) {
  var u = raw.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  if (u.isEmpty) return _units['each'];
  return _units[u] ?? _units[_singular(u)];
}

/// Value of a quantity token like "1", "1.5", "1/2", "1 1/2", "½", "1½".
double? _fracVal(String tokRaw) {
  var tok = tokRaw.trim();
  if (tok.isEmpty) return null;
  double total = 0;
  bool any = false;
  final um = RegExp(r'([¼½¾⅓⅔⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚⅐⅑⅒])$').firstMatch(tok);
  if (um != null) {
    total += _uni[um.group(1)] ?? 0;
    any = true;
    tok = tok.substring(0, um.start).trim();
  }
  if (tok.isNotEmpty) {
    final mm = RegExp(r'^(\d+)\s+(\d+)\s*/\s*(\d+)$').firstMatch(tok);
    final fm = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(tok);
    if (mm != null) {
      final den = double.parse(mm.group(3)!);
      if (den == 0) return null;
      total += double.parse(mm.group(1)!) + double.parse(mm.group(2)!) / den;
      any = true;
    } else if (fm != null) {
      final den = double.parse(fm.group(2)!);
      if (den == 0) return null;
      total += double.parse(fm.group(1)!) / den;
      any = true;
    } else {
      final d = double.tryParse(tok);
      if (d != null) {
        total += d;
        any = true;
      }
    }
  }
  if (!any || !total.isFinite) return null;
  return total;
}

/// Parse the leading amount + unit from an ingredient line. Handles ranges
/// (averaged), unicode fractions, mixed numbers, and "10 oz or …" (takes the
/// first amount+unit). Returns (amount|null, normalisedUnit '' if none).
(double?, String) parseAmountUnit(String raw) {
  final s = raw.replaceFirst(RegExp(r'^[\s•\-\*]+'), '');
  final m = RegExp(
          r'^((?:\d+\s+\d+\s*/\s*\d+)|(?:\d+\s*/\s*\d+)|(?:\d+(?:\.\d+)?)|(?:[¼½¾⅓⅔⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚⅐⅑⅒]))\s*([¼½¾⅓⅔⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚⅐⅑⅒])?')
      .firstMatch(s);
  if (m == null) return (null, '');
  var amt = _fracVal('${m.group(1)}${m.group(2) ?? ''}');
  if (amt == null) return (null, '');
  var rest = s.substring(m.end).trimLeft();
  // range: "2-3" -> average
  final rng =
      RegExp(r'^[-–]\s*((?:\d+(?:\.\d+)?)|[¼½¾⅓⅔⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚⅐⅑⅒])').firstMatch(rest);
  if (rng != null) {
    final hi = _fracVal(rng.group(1)!);
    if (hi != null) amt = (amt + hi) / 2;
    rest = rest.substring(rng.end).trimLeft();
  }
  // multiword units first
  if (RegExp(r'^fl\.?\s*oz', caseSensitive: false).hasMatch(rest)) {
    return (amt, 'floz');
  }
  if (RegExp(r'^fluid\s+ounce', caseSensitive: false).hasMatch(rest)) {
    return (amt, 'floz');
  }
  final um = RegExp(r'^([a-zA-Z]+)').firstMatch(rest);
  if (um != null) {
    final info = _unitInfo(um.group(1)!);
    if (info != null && _units.containsKey(_singular(um.group(1)!.toLowerCase()))) {
      return (amt, _singular(um.group(1)!.toLowerCase()));
    }
    if (_units.containsKey(um.group(1)!.toLowerCase())) {
      return (amt, um.group(1)!.toLowerCase());
    }
  }
  return (amt, '');
}

Set<String> _words(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'\([^)]*\)'), ' ')
    .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
    .split(RegExp(r'\s+'))
    .where((w) => w.length > 1)
    .map(_singular)
    .toSet();

/// The ingredient's name — drop the leading quantity/unit/connector tokens and
/// any parentheticals.
String ingredientName(String raw) {
  var s = raw.replaceFirst(RegExp(r'^[\s•\-\*]+'), '');
  s = s.replaceAll(RegExp(r'\([^)]*\)'), ' ');
  final tokens = s.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  var i = 0;
  bool drop(String t) {
    final l = t.toLowerCase().replaceAll(RegExp(r'[^a-z0-9/.¼½¾⅓⅔⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚⅐⅑⅒]'), '');
    if (l.isEmpty) return true;
    if (RegExp(r'^[\d/.¼½¾⅓⅔⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚⅐⅑⅒]+$').hasMatch(l)) return true; // pure number/fraction
    if (_units.containsKey(l) || _units.containsKey(_singular(l))) return true;
    if (_connectors.contains(l)) return true;
    return false;
  }

  while (i < tokens.length && drop(tokens[i])) {
    i++;
  }
  return tokens.sublist(i).join(' ').trim();
}

double? _convert(double amt, String from, String to) {
  final f = _unitInfo(from), t = _unitInfo(to);
  if (f == null || t == null) return null;
  if (f.cat != t.cat) return null;
  return amt * f.f / t.f;
}

/// One ingredient line costed against the price book.
class LineCost {
  final String text;
  final String name;
  final double? amount;
  final String unit;
  final PriceItem? match;
  final double? cost;
  final String status; // ok | no-match | no-amount | unit
  LineCost(this.text, this.name, this.amount, this.unit, this.match, this.cost,
      this.status);
}

/// A whole recipe costed. `total` sums only the confidently-costed lines.
class RecipeCost {
  final List<LineCost> lines;
  final double total;
  RecipeCost(this.lines, this.total);
  int get costed => lines.where((l) => l.status == 'ok').length;
  int get needsAttention => lines.where((l) => l.status != 'ok').length;
  double perServing(int? serves) =>
      (serves != null && serves > 0) ? total / serves : total;
}

PriceItem? _bestMatch(String name, List<PriceItem> book) {
  final n = _words(name);
  if (n.isEmpty) return null;
  PriceItem? best;
  var bestScore = 0;
  for (final p in book) {
    final pw = _words(p.name);
    if (pw.isEmpty) continue;
    if (pw.every(n.contains) && pw.length > bestScore) {
      bestScore = pw.length;
      best = p;
    }
  }
  return best;
}

LineCost _costLine(String text, List<PriceItem> book) {
  final (amt, unit) = parseAmountUnit(text);
  final name = ingredientName(text);
  final match = _bestMatch(name, book);
  if (match == null) return LineCost(text, name, amt, unit, null, null, 'no-match');
  if (amt == null) return LineCost(text, name, null, unit, match, null, 'no-amount');
  final ru = unit.isEmpty ? 'each' : unit;
  final pu = match.unit.trim().isEmpty ? 'each' : match.unit.trim();
  final conv = _convert(amt, ru, pu);
  if (conv == null) return LineCost(text, name, amt, unit, match, null, 'unit');
  return LineCost(text, name, amt, unit, match, conv * match.price, 'ok');
}

/// Cost every ingredient line of a recipe against the price book.
RecipeCost costRecipe(Recipe r, List<PriceItem> book) {
  final lines = <LineCost>[];
  for (final g in r.groups) {
    for (final it in g.items) {
      if (it.text.trim().isEmpty) continue;
      lines.add(_costLine(it.text, book));
    }
  }
  final total =
      lines.where((l) => l.cost != null).fold(0.0, (s, l) => s + l.cost!);
  return RecipeCost(lines, total);
}
