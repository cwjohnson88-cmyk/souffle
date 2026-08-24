import 'package:flutter/material.dart';
import '../brand.dart';
import '../entitlement.dart';
import '../format.dart';
import '../models.dart';
import '../store.dart';
import 'widgets.dart';
import 'pro_sheet.dart';
import 'recipe_screen.dart';
import 'events_screen.dart';
import 'collections_screen.dart';
import 'people_screen.dart';
import 'products_screen.dart';
import 'converter_screen.dart';
import 'new_recipe.dart';

/// Home — the dashboard that ties everything together. Quick actions plus live
/// glances into recipes, the meal plan, and catering events, with shortcuts to
/// the organizers. [onNavigate] switches the bottom-nav tab
/// (0 Home · 1 Recipes · 2 Planner · 3 Catering · 4 More).
class HomeScreen extends StatelessWidget {
  final void Function(int tab) onNavigate;
  const HomeScreen({super.key, required this.onNavigate});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 92,
        title: Brand.wordmark(size: 28),
        actions: [
          IconButton(
            icon: const Icon(Icons.grid_view),
            tooltip: 'More',
            onPressed: () => onNavigate(4),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            _quickActions(context),
            const SizedBox(height: 22),
            _recentRecipes(context),
            const SizedBox(height: 22),
            _thisWeek(context),
            const SizedBox(height: 22),
            // Catering is Pro — a free user has no events, so the home glance
            // is hidden rather than shown empty. The Catering tab does the
            // upselling.
            if (store.isPro) ...[
              _upcomingEvents(context),
              const SizedBox(height: 22),
            ],
            _shortcuts(context),
          ],
        ),
      ),
    );
  }

  // ---- quick actions ----
  Widget _quickActions(BuildContext context) => Row(children: [
        Expanded(
          child: _action(context, Icons.add, 'Add a recipe', Brand.leafFill,
              () => showNewRecipeSheet(context)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _action(
              context, Icons.celebration_outlined, 'New event', Brand.wordGold,
              () async {
            if (!await ensurePro(context, Feature.catering)) return;
            if (!context.mounted) return;
            final e = store.newEvent();
            final ok = await showEventEdit(context, e, isNew: true);
            if (ok == true && context.mounted) {
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => EventDetailScreen(e.id)));
            }
          }),
        ),
      ]);

  Widget _action(BuildContext context, IconData icon, String label, Color color,
          VoidCallback onTap) =>
      Builder(builder: (context) {
        // Palette rule: paper on the greens, ink green on the metals.
        final fg = Brand.onFill(color);
        return Material(
        color: color,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
            child: Column(children: [
              Icon(icon, color: fg, size: 26),
              const SizedBox(height: 8),
              Text(label,
                  style: TextStyle(
                      color: fg,
                      fontFamily: Brand.displayFace,
                      fontSize: 15,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
      });

  // ---- section header with a "see all" affordance ----
  Widget _header(String title, String action, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Text(title,
              style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                  color: Brand.leaf)),
          const Spacer(),
          InkWell(
            onTap: onTap,
            child: Row(children: [
              Text(action, style: TextStyle(color: Brand.muted, fontSize: 12.5)),
              Icon(Icons.chevron_right, size: 16, color: Brand.muted),
            ]),
          ),
        ]),
      );

  // ---- recent recipes (horizontal) ----
  Widget _recentRecipes(BuildContext context) {
    final recipes = store.recipesByNewest;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _header('RECENT RECIPES', recipes.isEmpty ? 'Add' : 'See all',
          () => onNavigate(1)),
      if (recipes.isEmpty)
        _emptyCard(context, Icons.menu_book_outlined,
            'No recipes yet — tap "Add a recipe" to start your cookbook.',
            () => showNewRecipeSheet(context))
      else
        SizedBox(
          height: 174,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final r in recipes.take(10))
              GestureDetector(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => RecipeScreen.single(r))),
                child: Container(
                  width: 120,
                  margin: const EdgeInsets.only(right: 10),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: RecipeThumb(r, size: 120),
                        ),
                        const SizedBox(height: 6),
                        Flexible(
                          child: Text(r.name.isEmpty ? 'Untitled' : r.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontFamily: Brand.displayFace,
                                  fontSize: 13,
                                  height: 1.2)),
                        ),
                      ]),
                ),
              ),
          ]),
        ),
    ]);
  }

  // ---- this week's plan ----
  Widget _thisWeek(BuildContext context) {
    final meals = _upcomingMeals();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _header('THIS WEEK’S PLAN', 'Planner', () => onNavigate(2)),
      if (meals.isEmpty)
        _emptyCard(context, Icons.event_note,
            'Nothing planned yet — map out your week in the Planner.',
            () => onNavigate(2))
      else
        Container(
          decoration: BoxDecoration(
              color: Brand.wash, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            for (final m in meals)
              ListTile(
                dense: true,
                leading: RecipeThumb(m.recipe, size: 40),
                title: Text(m.recipe.name,
                    style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 15)),
                subtitle: Text('${_dayLabel(m.day)} · ${m.slot}',
                    style: TextStyle(color: Brand.muted, fontSize: 12)),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => RecipeScreen.single(m.recipe))),
              ),
          ]),
        ),
    ]);
  }

  // ---- upcoming events ----
  Widget _upcomingEvents(BuildContext context) {
    final events = store.eventsByDate.take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _header('UPCOMING EVENTS', events.isEmpty ? 'Plan' : 'All events',
          () => onNavigate(3)),
      if (events.isEmpty)
        _emptyCard(context, Icons.celebration_outlined,
            'No events yet — plan a wedding, party, or catering job.',
            () => onNavigate(3))
      else
        Container(
          decoration: BoxDecoration(
              color: Brand.wash, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            for (final e in events)
              ListTile(
                leading: CircleAvatar(
                    backgroundColor: Brand.gold.withValues(alpha: 0.2),
                    child: Icon(Icons.celebration_outlined,
                        color: Brand.wordGold)),
                title: Text(e.name.isEmpty ? 'Untitled event' : e.name,
                    style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 16)),
                subtitle: Text(
                    [
                      if (e.date.isNotEmpty) prettyDate(e.date),
                      '${e.guests} guests',
                      '${e.dishes.length} dishes'
                    ].join(' · '),
                    style: TextStyle(color: Brand.muted, fontSize: 12)),
                trailing: Icon(Icons.chevron_right, color: Brand.muted),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => EventDetailScreen(e.id))),
              ),
          ]),
        ),
    ]);
  }

  // ---- shortcuts ----
  Widget _shortcuts(BuildContext context) {
    Widget chip(IconData icon, String label, Widget screen) => InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => screen)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
                color: Brand.wash,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Brand.rule)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 18, color: Brand.leaf),
              const SizedBox(width: 8),
              Text(label,
                  style: TextStyle(color: Brand.ink, fontSize: 13.5)),
            ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _header('TOOLS & ORGANIZERS', 'More', () => onNavigate(4)),
      Wrap(spacing: 10, runSpacing: 10, children: [
        chip(Icons.auto_stories_outlined, 'Recipe Books',
            const CollectionsScreen()),
        chip(Icons.groups_outlined, 'Household', const PeopleScreen()),
        chip(Icons.shopping_bag_outlined, 'Kitchen Kit', const ProductsScreen()),
        chip(Icons.straighten, 'Converter', const ConverterScreen()),
      ]),
    ]);
  }

  Widget _emptyCard(BuildContext context, IconData icon, String text,
          VoidCallback onTap) =>
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: Brand.wash, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Icon(icon, color: Brand.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: TextStyle(color: Brand.muted, height: 1.4, fontSize: 13.5)),
            ),
            Icon(Icons.chevron_right, color: Brand.muted),
          ]),
        ),
      );

  // ---- data helpers ----
  List<({DateTime day, String slot, Recipe recipe})> _upcomingMeals() {
    final out = <({DateTime day, String slot, Recipe recipe})>[];
    final now = DateTime.now();
    for (var i = 0; i < 14 && out.length < 5; i++) {
      final d = DateTime(now.year, now.month, now.day).add(Duration(days: i));
      final key = '${d.year}-${d.month}-${d.day}';
      for (final slot in Store.mealSlots) {
        for (final id in store.planFor(key, slot)) {
          final r = store.byId(id);
          if (r != null) out.add((day: d, slot: slot, recipe: r));
        }
      }
    }
    return out.take(5).toList();
  }

  String _dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = d.difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return wd[d.weekday - 1];
  }
}
