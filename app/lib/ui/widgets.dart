import 'dart:io';
import 'package:flutter/material.dart';
import '../brand.dart';
import '../models.dart';
import 'recipe_screen.dart';

/// Row of red chilis for the heat rating (0 shows an em dash).
class HeatMarks extends StatelessWidget {
  final int heat;
  final double size;
  const HeatMarks(this.heat, {super.key, this.size = 14});
  @override
  Widget build(BuildContext context) {
    if (heat <= 0) {
      return Text('—', style: TextStyle(color: Brand.muted, fontSize: size));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        heat,
        (_) => Text('🌶️', style: TextStyle(fontSize: size * 0.92)),
      ),
    );
  }
}

/// A small square recipe thumbnail — the cover photo, or a placeholder.
class RecipeThumb extends StatelessWidget {
  final Recipe recipe;
  final double size;
  const RecipeThumb(this.recipe, {super.key, this.size = 52});
  @override
  Widget build(BuildContext context) {
    final cover = recipe.coverPhoto;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: (cover != null && File(cover).existsSync())
          ? Image.file(File(cover), width: size, height: size, fit: BoxFit.cover)
          : Container(
              width: size,
              height: size,
              color: Brand.wash,
              child: Icon(Icons.restaurant_menu,
                  color: Brand.muted, size: size * 0.42),
            ),
    );
  }
}

/// A tappable recipe row: cover thumbnail, name, a line of context + heat.
/// Carries its sibling [recipes] + [index] so the detail view can swipe.
class RecipeTile extends StatelessWidget {
  final List<Recipe> recipes;
  final int index;
  final String? subtitle;
  final List<Recipe>? swipeList;
  const RecipeTile(this.recipes, this.index,
      {super.key, this.subtitle, this.swipeList});

  Recipe get recipe => recipes[index];

  String get _sub {
    if (subtitle != null) return subtitle!;
    final parts = [
      if (recipe.restaurant.isNotEmpty) recipe.restaurant,
      if (recipe.subtitle.isNotEmpty) recipe.subtitle,
    ];
    if (parts.isNotEmpty) return parts.join('  ·  ');
    if (recipe.ingredientCount > 0) return '${recipe.ingredientCount} ingredients';
    return recipe.createdDate;
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: RecipeThumb(recipe),
      title: Text(recipe.name.isEmpty ? 'Untitled recipe' : recipe.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
              fontFamily: Brand.displayFace, fontSize: 16, fontWeight: FontWeight.w500)),
      subtitle: Text(_sub,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Brand.muted, fontSize: 12.5)),
      trailing: HeatMarks(recipe.heat, size: 12),
      onTap: () {
        final list = swipeList ?? recipes;
        final i = swipeList == null
            ? index
            : list.indexWhere((r) => r.id == recipe.id);
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => RecipeScreen(list, i < 0 ? 0 : i)),
        );
      },
    );
  }
}

/// Small caps section label used across screens.
class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    Theme.of(context); // re-color on a light/dark toggle
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      // Marcellus 11 caps, track 0.20em, in the brass small-text value —
      // the package defines #7A5C24 specifically for brass used at this size.
      child: Text(text.toUpperCase(), style: Brand.eyebrow),
    );
  }
}
