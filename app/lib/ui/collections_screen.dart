import 'package:flutter/material.dart';
import '../brand.dart';
import '../models.dart';
import '../entitlement.dart';
import '../store.dart';
import 'pro_sheet.dart';
import 'widgets.dart';

/// Recipe books — the user's collections. Tap one to see its recipes.
class CollectionsScreen extends StatelessWidget {
  const CollectionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recipe Books',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 22)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.leafFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New book'),
        onPressed: () => _createDialog(context),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.collections.isEmpty) return _empty();
          return ListView(
            padding: const EdgeInsets.only(bottom: 96, top: 4),
            children: [
              for (final c in store.collections) _tile(context, c),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, Collection c) {
    final recipes = store.recipesInCollection(c.id);
    final cover = recipes.isEmpty ? null : recipes.first;
    return ListTile(
      leading: cover == null
          ? Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                  color: Brand.wash, borderRadius: BorderRadius.circular(10)),
              child: Icon(Icons.auto_stories_outlined, color: Brand.leaf))
          : RecipeThumb(cover, size: 54),
      title: Text(c.name.isEmpty ? 'Untitled book' : c.name,
          style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 17)),
      subtitle: Text(
          '${recipes.length} ${recipes.length == 1 ? 'recipe' : 'recipes'}',
          style: TextStyle(color: Brand.muted, fontSize: 12.5)),
      trailing: Icon(Icons.chevron_right, color: Brand.muted),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => CollectionDetailScreen(c.id))),
      onLongPress: () => _manageSheet(context, c),
    );
  }

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.auto_stories_outlined, size: 52, color: Brand.muted),
            const SizedBox(height: 14),
            Text('No recipe books yet',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
            const SizedBox(height: 8),
            Text(
              'Group recipes into books — "Weeknight dinners", a trip, a theme. '
              'Add recipes to a book from any recipe.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
          ]),
        ),
      );

  void _manageSheet(BuildContext context, Collection c) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Brand.paper,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: Icon(Icons.edit_outlined, color: Brand.leaf),
            title: const Text('Rename'),
            onTap: () {
              Navigator.pop(ctx);
              _createDialog(context, existing: c);
            },
          ),
          ListTile(
            leading: Icon(Icons.delete_outline, color: Brand.chili),
            title: Text('Delete book', style: TextStyle(color: Brand.chili)),
            subtitle: const Text('Recipes are not deleted'),
            onTap: () {
              store.deleteCollection(c.id);
              Navigator.pop(ctx);
            },
          ),
        ]),
      ),
    );
  }

  static void _createDialog(BuildContext context, {Collection? existing}) {
    final ctrl = TextEditingController(text: existing?.name ?? '');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Brand.paper,
        title: Text(existing == null ? 'New recipe book' : 'Rename book',
            style: const TextStyle(fontFamily: Brand.displayFace)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Book name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: Brand.muted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              final c = existing ?? store.newCollection();
              c.name = name;
              store.saveCollection(c);
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

/// One recipe book's recipes.
class CollectionDetailScreen extends StatelessWidget {
  final String collectionId;
  const CollectionDetailScreen(this.collectionId, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        Collection? c;
        for (final e in store.collections) {
          if (e.id == collectionId) c = e;
        }
        if (c == null) return const Scaffold();
        final recipes = store.recipesInCollection(collectionId);
        final book = c;
        return Scaffold(
          appBar: AppBar(
            title: Text(book.name.isEmpty ? 'Recipe book' : book.name,
                style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 20)),
            actions: [
              if (recipes.isNotEmpty)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.playlist_add),
                  tooltip: 'Add all',
                  onSelected: (v) {
                    if (v == 'plan') _addAllToPlan(context, recipes);
                    if (v == 'event') _addAllToEvent(context, recipes, book);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: 'plan', child: Text('Add all to meal plan')),
                    PopupMenuItem(
                        value: 'event',
                        child: Text('Add all to a catering event')),
                  ],
                ),
            ],
          ),
          body: recipes.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(36),
                    child: Text(
                      'This book is empty.\nOpen a recipe and tap "Add to book".',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Brand.muted, height: 1.5),
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    for (var i = 0; i < recipes.length; i++)
                      RecipeTile(recipes, i, swipeList: recipes),
                  ],
                ),
        );
      },
    );
  }

  /// Spread every recipe in the book across consecutive days' Dinner slots,
  /// starting from a chosen date (meal-prep style).
  Future<void> _addAllToPlan(
      BuildContext context, List<Recipe> recipes) async {
    final now = DateTime.now();
    final start = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
      helpText: 'Start these dinners on…',
    );
    if (start == null) return;
    for (var i = 0; i < recipes.length; i++) {
      final d = start.add(Duration(days: i));
      store.addToPlan('${d.year}-${d.month}-${d.day}', 'Dinner', recipes[i].id);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Added ${recipes.length} dinners to the planner from '
              '${start.month}/${start.day}')));
    }
  }

  /// Bulk-add every recipe in the book to a catering event's menu.
  Future<void> _addAllToEvent(
      BuildContext context, List<Recipe> recipes, Collection book) async {
    if (!await ensurePro(context, Feature.catering)) return;
    if (!context.mounted) return;
    if (store.events.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('No events yet — create one in the Catering tab')));
      return;
    }
    final event = await showModalBottomSheet<CateringEvent>(
      context: context,
      backgroundColor: Brand.paper,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Text('Add to which event?',
                style: TextStyle(fontFamily: Brand.displayFace, fontSize: 17)),
          ),
          for (final e in store.eventsByDate)
            ListTile(
              leading: Icon(Icons.celebration_outlined, color: Brand.wordGold),
              title: Text(e.name.isEmpty ? 'Untitled event' : e.name),
              subtitle: Text('${e.guests} guests',
                  style: TextStyle(color: Brand.muted, fontSize: 12)),
              onTap: () => Navigator.pop(ctx, e),
            ),
        ]),
      ),
    );
    if (event == null || !context.mounted) return;
    final course = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Brand.paper,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Text('As which course?',
                style: TextStyle(fontFamily: Brand.displayFace, fontSize: 17)),
          ),
          for (final c in CateringEvent.courses)
            ListTile(title: Text(c), onTap: () => Navigator.pop(ctx, c)),
        ]),
      ),
    );
    if (course == null) return;
    for (final r in recipes) {
      event.dishes.add(EventDish(
          recipeId: r.id,
          course: course,
          servings: event.guests,
          costPerServing: r.costPerServing));
    }
    store.saveEvent(event);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Added ${recipes.length} dishes to ${event.name}')));
    }
  }
}

/// A sheet to add/remove a recipe from books (with checkboxes), plus a quick
/// "New book" action. Opened from the recipe detail.
void showAddToCollectionSheet(BuildContext context, String recipeId) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Brand.paper,
    isScrollControlled: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      maxChildSize: 0.9,
      builder: (ctx, scroll) => ListenableBuilder(
        listenable: store,
        builder: (ctx, _) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text('Add to a recipe book',
                  style: TextStyle(
                      fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
            ),
            const SizedBox(height: 8),
            for (final c in store.collections)
              CheckboxListTile(
                value: store.inCollection(c.id, recipeId),
                activeColor: Brand.leaf,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(c.name.isEmpty ? 'Untitled book' : c.name,
                    style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 16)),
                subtitle: Text('${c.recipeIds.length} recipes',
                    style: TextStyle(color: Brand.muted, fontSize: 12)),
                onChanged: (_) => store.toggleInCollection(c.id, recipeId),
              ),
            ListTile(
              leading: Icon(Icons.add, color: Brand.leaf),
              title: Text('New book', style: TextStyle(color: Brand.leaf)),
              onTap: () => _quickCreate(ctx, recipeId),
            ),
          ],
        ),
      ),
    ),
  );
}

void _quickCreate(BuildContext context, String recipeId) {
  final ctrl = TextEditingController();
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Brand.paper,
      title: const Text('New recipe book',
          style: TextStyle(fontFamily: Brand.displayFace)),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Book name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text('Cancel', style: TextStyle(color: Brand.muted)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
          onPressed: () {
            final name = ctrl.text.trim();
            if (name.isEmpty) return;
            final c = store.newCollection();
            c.name = name;
            c.recipeIds.add(recipeId);
            store.saveCollection(c);
            Navigator.pop(ctx);
          },
          child: const Text('Create & add'),
        ),
      ],
    ),
  );
}
