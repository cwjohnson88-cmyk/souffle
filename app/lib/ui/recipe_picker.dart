import 'package:flutter/material.dart';
import '../brand.dart';
import '../models.dart';
import '../repo.dart';
import 'widgets.dart';

/// A searchable list of every recipe; tapping one pops with that [Recipe].
/// Used by the meal planner ("tap a day → pick a recipe for it").
class RecipePicker extends StatefulWidget {
  final String title;
  const RecipePicker({super.key, this.title = 'Choose a recipe'});

  /// Opens the picker and returns the chosen recipe (or null if dismissed).
  static Future<Recipe?> show(BuildContext context, {String? title}) {
    return Navigator.of(context).push<Recipe>(MaterialPageRoute(
      builder: (_) => RecipePicker(title: title ?? 'Choose a recipe'),
      fullscreenDialog: true,
    ));
  }

  @override
  State<RecipePicker> createState() => _RecipePickerState();
}

class _RecipePickerState extends State<RecipePicker> {
  final _ctrl = TextEditingController();
  late List<Recipe> _results = Repo.I.recipes;

  void _onChanged(String q) {
    setState(() =>
        _results = q.trim().isEmpty ? Repo.I.recipes : Repo.I.search(q));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(58),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: TextField(
              controller: _ctrl,
              autofocus: false,
              onChanged: _onChanged,
              decoration: InputDecoration(
                hintText: 'Search recipes…',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Brand.wash,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),
        ),
      ),
      body: ListView.builder(
        itemCount: _results.length,
        itemBuilder: (_, i) {
          final r = _results[i];
          return ListTile(
            leading: RecipeThumb(r, size: 48),
            title: Text(r.name.isEmpty ? 'Untitled recipe' : r.name,
                style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 15)),
            subtitle: r.subtitle.isEmpty
                ? null
                : Text(r.subtitle, style: TextStyle(color: Brand.muted, fontSize: 12)),
            onTap: () => Navigator.of(context).pop(r),
          );
        },
      ),
    );
  }
}
