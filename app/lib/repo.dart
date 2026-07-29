import 'dart:convert';
import 'package:flutter/services.dart';
import 'models.dart';
import 'store.dart';

/// Thin read facade the screens call into. Recipes are USER-created and live in
/// the [store]; Repo just delegates + holds the small reference string table.
class Repo {
  static final Repo I = Repo._();
  Repo._();

  Map<String, dynamic> strings = const {};

  Future<void> load() async {
    try {
      final sJson = await rootBundle.loadString('assets/data/strings.json');
      strings = jsonDecode(sJson) as Map<String, dynamic>;
    } catch (_) {
      strings = const {};
    }
  }

  List<Recipe> get recipes => store.recipes;
  List<Recipe> get menuOrder => store.recipesByNewest;
  Recipe? byId(String id) => store.byId(id);

  List<Recipe> search(String q) {
    final t = q.trim().toLowerCase();
    if (t.isEmpty) return const [];
    final hits = store.recipes
        .where((r) =>
            r.name.toLowerCase().contains(t) ||
            r.subtitle.toLowerCase().contains(t) ||
            r.restaurant.toLowerCase().contains(t) ||
            r.tags.any((tag) => tag.toLowerCase().contains(t)) ||
            r.groups.any(
                (g) => g.items.any((i) => i.text.toLowerCase().contains(t))))
        .toList();
    hits.sort((a, b) {
      final as = a.name.toLowerCase().startsWith(t) ? 0 : 1;
      final bs = b.name.toLowerCase().startsWith(t) ? 0 : 1;
      return as != bs ? as - bs : a.name.compareTo(b.name);
    });
    return hits;
  }

  // string-table helpers (heat words etc.)
  String heatWord(int n) => (strings['heat'] as Map?)?['$n'] as String? ?? '';

  /// No Thai gloss in Tastebook — kept so the shopping screen still compiles.
  ({String name, String amount})? ingredientThai(String text) => null;
}
