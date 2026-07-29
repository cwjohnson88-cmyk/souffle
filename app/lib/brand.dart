import 'package:flutter/material.dart';

/// Palette + text styles carried over from the printed book, now theme-aware.
/// [dark] is set from the user's theme choice before the tree builds; the color
/// getters return the light or dark value accordingly.
class Brand {
  static bool dark = false;

  // warm cream in light, warm charcoal in dark — never pure black/white
  static Color get paper => dark ? const Color(0xFF191712) : const Color(0xFFFBFAF6);
  static Color get ink => dark ? const Color(0xFFECEAE0) : const Color(0xFF1C1F1B);
  static Color get inkSoft => dark ? const Color(0xFFD8D5CA) : const Color(0xFF2A2E28);
  static Color get inkQuiet => dark ? const Color(0xFFC6C3B8) : const Color(0xFF33372F);
  static Color get leaf => dark ? const Color(0xFF9DBE9A) : const Color(0xFF2E4A33);
  static Color get chili => dark ? const Color(0xFFE0876B) : const Color(0xFFA83A2B);
  static Color get gold => dark ? const Color(0xFFE0BE5C) : const Color(0xFFD9B44A);
  static Color get muted => dark ? const Color(0xFF9A968B) : const Color(0xFF71756C);
  static Color get rule => dark ? const Color(0xFF34322A) : const Color(0xFFDEDCD3);
  static Color get wash => dark ? const Color(0xFF221F19) : const Color(0xFFF1F0E6);

  static ThemeData themeFor(bool d) {
    final bg = d ? const Color(0xFF191712) : const Color(0xFFFBFAF6);
    final fg = d ? const Color(0xFFECEAE0) : const Color(0xFF1C1F1B);
    final base = ThemeData(
      useMaterial3: true,
      brightness: d ? Brightness.dark : Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF2E4A33),
        brightness: d ? Brightness.dark : Brightness.light,
      ).copyWith(surface: bg),
      scaffoldBackgroundColor: bg,
      fontFamily: 'Georgia',
    );
    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: bg,
        foregroundColor: fg,
        elevation: 0,
        centerTitle: true,
      ),
      textTheme: base.textTheme.apply(bodyColor: fg, displayColor: fg),
    );
  }

  static TextStyle get display => TextStyle(
      fontFamily: 'Georgia', fontWeight: FontWeight.w500, color: ink, height: 1.05);
  static TextStyle get eyebrow => TextStyle(
      fontSize: 11, letterSpacing: 2.4, color: muted, fontWeight: FontWeight.w600);
  static TextStyle get thai => TextStyle(color: leaf, height: 1.6);

  /// A gold that stays legible on its background: deep antique-gold on the light
  /// paper, bright gold on the dark charcoal.
  static Color get wordGold =>
      dark ? const Color(0xFFE6C05E) : const Color(0xFF9A7A1E);

  /// The "Hungry for Thailand" wordmark, in the book's Fraunces display serif
  /// with the Thai sub-title beneath. Used on the home header (and later the
  /// splash). [size] drives the Latin cap height; the Thai scales with it.
  static Widget wordmark({double size = 22, bool thai = true}) {
    final g = wordGold;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(
        'Tastebook',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'Fraunces',
          fontVariations: const [
            FontVariation('opsz', 72),   // display optical size — lush contrast
            FontVariation('wght', 560),
            FontVariation('SOFT', 0),
          ],
          fontSize: size,
          height: 1.02,
          letterSpacing: 0.2,
          color: g,
        ),
      ),
      if (thai) ...[
        SizedBox(height: size * 0.14),
        Text(
          'food, remembered',
          textAlign: TextAlign.center,
          style: TextStyle(
              color: leaf,
              fontSize: size * 0.34,
              letterSpacing: 1.5,
              fontStyle: FontStyle.italic,
              height: 1.0),
        ),
      ],
    ]);
  }
}
