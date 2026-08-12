import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../ai_service.dart';
import '../brand.dart';
import '../image_pick.dart';
import '../models.dart';
import '../store.dart';
import 'ai_lookup_screen.dart';
import 'create_recipe_screen.dart';
import 'import_url_screen.dart';
import 'recipe_screen.dart';

/// The three ways to start a recipe, offered from the home "+" button:
///   • Snap a dish   — photograph a meal, auto-date it, label dish + place
///   • Look it up     — describe a dish, AI builds the recipe
///   • From scratch   — the blank editor
Future<void> showNewRecipeSheet(BuildContext context) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Brand.paper,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Add to your cookbook',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
          ),
        ),
        _opt(ctx, Icons.photo_camera_outlined, 'Snap a dish',
            'Photograph a meal and label it', 'snap'),
        _opt(ctx, Icons.document_scanner_outlined, 'Scan a recipe',
            'Photo of a card or cookbook — AI reads it', 'scan'),
        _opt(ctx, Icons.auto_awesome, 'Look it up',
            'Describe a dish — AI builds the recipe', 'ai'),
        _opt(ctx, Icons.link, 'Import from a link',
            'Paste a recipe URL — AI pulls it in', 'url'),
        _opt(ctx, Icons.edit_note, 'Create from scratch',
            'Write your own recipe', 'scratch'),
        const SizedBox(height: 10),
      ]),
    ),
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case 'snap':
      await _snapADish(context);
    case 'scan':
      await _scanARecipe(context);
    case 'ai':
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const AiLookupScreen()));
    case 'url':
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const ImportUrlScreen()));
    case 'scratch':
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const CreateRecipeScreen()));
  }
}

Widget _opt(BuildContext ctx, IconData icon, String title, String sub,
        String val) =>
    ListTile(
      leading: CircleAvatar(
          radius: 22,
          backgroundColor: Brand.wash,
          child: Icon(icon, color: Brand.leaf)),
      title: Text(title,
          style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 17)),
      subtitle: Text(sub,
          style: TextStyle(color: Brand.muted, fontSize: 12.5, height: 1.3)),
      onTap: () => Navigator.pop(ctx, val),
    );

/// Snap → auto-date → quick label (dish + place + heat) → save → open it.
Future<void> _snapADish(BuildContext context) async {
  final path = await pickImagePath(camera: true);
  if (path == null || !context.mounted) return;

  final draft = store.newDraft();
  final stored = await store.storePhoto(draft.id, path);
  draft.photos.add(stored);
  if (!context.mounted) return;

  final saved = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Brand.paper,
    isScrollControlled: true,
    builder: (_) => _LabelSheet(draft: draft),
  );

  if (saved == true) {
    store.saveRecipe(draft);
    if (context.mounted) {
      Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => RecipeScreen.single(draft)));
    }
  } else {
    // Discarded — don't leave an orphan photo on disk.
    store.deletePhotoFile(stored);
  }
}

/// Ask where the recipe is going before the camera opens.
///
/// It is asked first on purpose: you know what you are photographing when you
/// are standing in front of it, and answering afterwards means reading the
/// whole card again to remember. The answer also wins over anything the model
/// infers — the person holding the card is the authority on where it belongs.
///
/// Returns the chosen category, '' for "decide later", or null if cancelled.
Future<String?> _askCategory(BuildContext context) => showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.paper,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Where does this one go?',
                style: TextStyle(
                    fontFamily: Brand.displayFace,
                    fontSize: 20,
                    color: Brand.ink)),
            const SizedBox(height: 4),
            Text('Pick the course, then photograph the card.',
                style: TextStyle(color: Brand.muted, fontSize: 13)),
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in Recipe.categories)
                    ActionChip(
                      label: Text(c),
                      backgroundColor: Brand.wash,
                      side: BorderSide(color: Brand.rule),
                      labelStyle: TextStyle(color: Brand.ink, fontSize: 13),
                      onPressed: () => Navigator.pop(ctx, c),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.pop(ctx, ''),
              child: Text('Decide later',
                  style: TextStyle(color: Brand.muted)),
            ),
          ]),
        ),
      ),
    );

/// Scan a recipe: choose a course → photograph a card/cookbook page → Gemini
/// reads it → opens the editor pre-filled.
Future<void> _scanARecipe(BuildContext context) async {
  final category = await _askCategory(context);
  if (category == null || !context.mounted) return; // cancelled
  bool camera = false;
  if (!isDesktop) {
    final src = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Brand.paper,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: Icon(Icons.photo_camera, color: Brand.leaf),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera)),
          ListTile(
              leading: Icon(Icons.photo_library, color: Brand.leaf),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
        ]),
      ),
    );
    if (src == null || !context.mounted) return;
    camera = src == ImageSource.camera;
  }
  final path = await pickImagePath(camera: camera, maxWidth: 2000, quality: 90);
  if (path == null || !context.mounted) return;

  // Capture these before the await so we don't touch a stale context after.
  final nav = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);

  // Non-dismissible progress while the AI reads the photo. PopScope blocks the
  // Android back button from closing it out from under the async work.
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: Brand.paper,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Brand.leaf)),
            const SizedBox(width: 18),
            Text('Reading your recipe…',
                style: TextStyle(fontFamily: Brand.displayFace, color: Brand.ink)),
          ]),
        ),
      ),
    ),
  );

  Recipe? recipe;
  String? error;
  try {
    recipe = await scanRecipeFromImage(path);
  } on AiException catch (e) {
    error = e.message;
  } catch (_) {
    error = 'Something went wrong reading that photo.';
  }

  nav.pop(); // always close the progress dialog exactly once
  if (recipe != null) {
    // The person who took the photo already said where it goes.
    if (category.isNotEmpty) recipe.category = category;
    nav.push(MaterialPageRoute(builder: (_) => CreateRecipeScreen(edit: recipe)));
  } else {
    messenger.showSnackBar(SnackBar(content: Text(error ?? 'Scan failed')));
  }
}

/// The quick capture label form: photo preview, dish name, where, heat.
class _LabelSheet extends StatefulWidget {
  final Recipe draft;
  const _LabelSheet({required this.draft});
  @override
  State<_LabelSheet> createState() => _LabelSheetState();
}

class _LabelSheetState extends State<_LabelSheet> {
  final _name = TextEditingController();
  final _where = TextEditingController();
  int _heat = 0;

  @override
  void dispose() {
    _name.dispose();
    _where.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('What was the dish called?')));
      return;
    }
    widget.draft.name = name;
    widget.draft.restaurant = _where.text.trim();
    widget.draft.heat = _heat;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final cover = widget.draft.coverPhoto;
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  if (cover != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(File(cover),
                          width: 64, height: 64, fit: BoxFit.cover),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('Nice shot. What is it?',
                        style: TextStyle(
                            fontFamily: Brand.displayFace,
                            fontSize: 20,
                            color: Brand.ink)),
                  ),
                ]),
                const SizedBox(height: 4),
                Text('Dated ${widget.draft.createdDate} automatically.',
                    style: TextStyle(color: Brand.muted, fontSize: 12.5)),
                const SizedBox(height: 16),
                _field(_name, 'Dish name', autofocus: true, big: true),
                const SizedBox(height: 10),
                _field(_where, 'Where you had it (optional)'),
                const SizedBox(height: 16),
                Text('HEAT',
                    style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700,
                        color: Brand.leaf)),
                const SizedBox(height: 6),
                Row(children: [
                  for (var i = 0; i < 5; i++)
                    GestureDetector(
                      onTap: () => setState(
                          () => _heat = (_heat == i + 1) ? i : i + 1),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Opacity(
                          opacity: i < _heat ? 1 : 0.25,
                          child: const Text('🌶️',
                              style: TextStyle(fontSize: 28)),
                        ),
                      ),
                    ),
                ]),
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: Brand.leafFill,
                      minimumSize: const Size.fromHeight(50)),
                  onPressed: _save,
                  child: const Text('Save to cookbook'),
                ),
                const SizedBox(height: 6),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text('Discard',
                        style: TextStyle(color: Brand.muted)),
                  ),
                ),
              ]),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String hint,
          {bool autofocus = false, bool big = false}) =>
      TextField(
        controller: c,
        autofocus: autofocus,
        textCapitalization: TextCapitalization.sentences,
        style: big
            ? const TextStyle(fontFamily: Brand.displayFace, fontSize: 20)
            : TextStyle(color: Brand.ink),
        decoration: InputDecoration(
          hintText: hint,
          isDense: true,
          filled: true,
          fillColor: Brand.wash,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none),
        ),
      );
}
