import 'package:flutter/material.dart';
import '../brand.dart';
import '../models.dart';
import '../store.dart';
import 'widgets.dart';
import 'recipe_screen.dart';
import 'search_screen.dart';
import 'saved_screen.dart';
import 'collections_screen.dart';
import 'new_recipe.dart';

/// Recipes tab — the user's cookbook. Search, Saved, and Books are one tap
/// away in the app bar; the "+" adds a recipe five ways.
class RecipesScreen extends StatelessWidget {
  const RecipesScreen({super.key});

  void _create(BuildContext context) => showNewRecipeSheet(context);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: const Text('Recipes',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 24)),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Search',
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SearchScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.auto_stories_outlined),
            tooltip: 'Recipe books',
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CollectionsScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.bookmark_border),
            tooltip: 'Saved',
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SavedScreen())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context),
        backgroundColor: Brand.leafFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New recipe'),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final recipes = store.recipesByNewest;
          if (recipes.isEmpty) return _empty(context);
          final resume =
              store.bookmark != null ? store.byId(store.bookmark!) : null;
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              if (resume != null) _ResumeCard(resume),
              for (var i = 0; i < recipes.length; i++)
                RecipeTile(recipes, i, swipeList: recipes),
            ],
          );
        },
      ),
    );
  }

  Widget _empty(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.menu_book_outlined, size: 56, color: Brand.muted),
            const SizedBox(height: 16),
            Text('Your cookbook is empty',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
            const SizedBox(height: 8),
            Text(
              'Snap a dish, look one up, or create a recipe from scratch — '
              'they’ll all live here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
              onPressed: () => _create(context),
              icon: const Icon(Icons.add),
              label: const Text('Create a recipe'),
            ),
          ]),
        ),
      );
}

class _ResumeCard extends StatelessWidget {
  final Recipe recipe;
  const _ResumeCard(this.recipe);
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
      child: Material(
        color: Brand.wash,
        child: ListTile(
        leading: RecipeThumb(recipe, size: 54),
        title: Text('Continue where you left off', style: Brand.eyebrow),
        subtitle: Text(recipe.name.isEmpty ? 'Untitled recipe' : recipe.name,
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 17, color: Brand.ink)),
        trailing: Icon(Icons.arrow_forward, color: Brand.leaf),
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => RecipeScreen.single(recipe))),
      ),
      ),
    );
  }
}
