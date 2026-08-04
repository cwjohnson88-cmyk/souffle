// Shared display formatting + common confirm dialogs.
//
// Every screen used to carry its own `_money`, `_todayIso` and month tables,
// which drifted: the same $12,500 rendered as "$12,500", "$12500" and
// "$12500.00" on three screens a client sees in one sitting. Import this
// instead of writing another local helper.
import 'package:flutter/material.dart';
import 'brand.dart';

/// Money for display. Whole amounts drop the cents ($1,250); fractional
/// amounts keep two places ($1,250.75). Negatives read "-$450", never "$-450".
/// Pass [cents] to force two decimal places (unit prices, per-serving costs).
String money(num value, {bool cents = false}) {
  final v = value.toDouble();
  final neg = v < 0;
  final a = neg ? -v : v;
  final showCents = cents || a != a.roundToDouble();
  final s = _group(a.toStringAsFixed(showCents ? 2 : 0));
  return '${neg ? '-' : ''}\$$s';
}

/// Money with no cents ever — for big summary numbers.
String moneyRound(num value) {
  final v = value.toDouble();
  final neg = v < 0;
  final s = _group((neg ? -v : v).toStringAsFixed(0));
  return '${neg ? '-' : ''}\$$s';
}

/// Insert thousands separators into a plain decimal string.
String _group(String s) {
  final dot = s.indexOf('.');
  var whole = dot < 0 ? s : s.substring(0, dot);
  final rest = dot < 0 ? '' : s.substring(dot);
  final b = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) b.write(',');
    b.write(whole[i]);
  }
  return '${b.toString()}$rest';
}

/// A plain number: 4 not 4.0, 4.5 stays 4.5.
String qty(num value) {
  final v = value.toDouble();
  return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}

const _monthsAbbr = [
  '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];
const _monthsFull = [
  '', 'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];

/// "2026-08-22" -> "Aug 22, 2026". Empty/garbage in, empty out.
String prettyDate(String iso) {
  final p = iso.split('-');
  if (p.length != 3) return '';
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (y == null || m == null || d == null || m < 1 || m > 12) return iso;
  return '${_monthsAbbr[m]} $d, $y';
}

/// "2026-08-22" -> "August 2026" (month grouping headers).
String monthLabel(String iso) {
  final p = iso.split('-');
  if (p.length < 2) return 'Undated';
  final m = int.tryParse(p[1]);
  if (m == null || m < 1 || m > 12) return 'Undated';
  return '${_monthsFull[m]} ${p[0]}';
}

/// Today as ISO yyyy-MM-dd.
String todayIso() => DateTime.now().toIso8601String().split('T').first;

/// Format a DateTime as ISO yyyy-MM-dd.
String isoOf(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}'
    '-${d.day.toString().padLeft(2, '0')}';

/// Whole days from today to [iso]; negative means overdue. Null if unparseable.
int? daysUntil(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return null;
  final now = DateTime.now();
  return DateTime(d.year, d.month, d.day)
      .difference(DateTime(now.year, now.month, now.day))
      .inDays;
}

/// Ask before destroying something. Returns true only on explicit confirm.
///
/// Use for anything the user can't undo — deleting an event with its payment
/// history, a menu with its courses, a client, a recipe.
Future<bool> confirmDestructive(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Delete',
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Brand.paper,
      title: Text(title,
          style: TextStyle(fontFamily: Brand.displayFace, color: Brand.ink)),
      content: Text(message,
          style: TextStyle(color: Brand.inkSoft, height: 1.45)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('Cancel', style: TextStyle(color: Brand.muted)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Brand.chili),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}
