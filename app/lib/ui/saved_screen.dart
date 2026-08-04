import 'package:flutter/material.dart';
import '../brand.dart';
import '../models.dart';
import '../repo.dart';
import '../store.dart';
import 'widgets.dart';

/// Saved: Favorites and the Make-Next list, in two tabs.
class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Saved', style: TextStyle(fontFamily: Brand.displayFace, fontSize: 22)),
          bottom: TabBar(
            labelColor: Brand.leaf,
            indicatorColor: Brand.leaf,
            unselectedLabelColor: Brand.muted,
            tabs: [Tab(text: 'Favorites'), Tab(text: 'Make Next')],
          ),
        ),
        body: ListenableBuilder(
          listenable: store,
          builder: (context, _) => TabBarView(children: [
            _list(store.favorites, 'No favorites yet.\nTap the heart on any recipe.',
                (id) => store.toggleFavorite(id)),
            _list(store.makeNext, 'Nothing queued.\nAdd recipes to your Make-Next list.',
                (id) => store.toggleMakeNext(id)),
          ]),
        ),
      ),
    );
  }

  Widget _list(Set<String> ids, String empty, void Function(String) onRemove) {
    final recipes = ids
        .map((id) => Repo.I.byId(id))
        .whereType<Recipe>()
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    if (recipes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(empty,
              textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, height: 1.5)),
        ),
      );
    }
    return ListView.builder(
      itemCount: recipes.length,
      itemBuilder: (_, i) => Dismissible(
        key: ValueKey(recipes[i].id),
        direction: DismissDirection.endToStart,
        background: Container(
            color: Brand.chili,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            child: const Icon(Icons.close, color: Colors.white)),
        onDismissed: (_) => onRemove(recipes[i].id),
        child: RecipeTile(recipes, i),
      ),
    );
  }
}
