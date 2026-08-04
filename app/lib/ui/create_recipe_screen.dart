import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../brand.dart';
import '../image_pick.dart';
import '../models.dart';
import '../store.dart';
import 'widgets.dart';

/// Create or edit a recipe — the Hungry for Thailand box structure, editable:
/// name, subtitle, where, serves/prep/cook, heat, description, Ingredients,
/// Method, Notes, and photos.
class CreateRecipeScreen extends StatefulWidget {
  final Recipe? edit;
  const CreateRecipeScreen({super.key, this.edit});
  @override
  State<CreateRecipeScreen> createState() => _CreateRecipeScreenState();
}

class _CreateRecipeScreenState extends State<CreateRecipeScreen> {
  late final Recipe _draft;
  late final TextEditingController _name, _subtitle, _restaurant, _serves,
      _prep, _cook, _headnote, _notes;
  final List<TextEditingController> _ing = [];
  final List<TextEditingController> _steps = [];
  final _tagInput = TextEditingController();
  late int _heat;
  late String _category;
  late List<String> _tags;
  /// Photos the user removed in this session — deleted from disk only on Save.
  final List<String> _pendingPhotoDeletes = [];
  /// Photos added in this session — cleaned up if the edit is discarded, so an
  /// abandoned draft doesn't leave orphan files behind.
  final List<String> _addedPhotos = [];
  bool _saved = false;

  static const _suggestedTags = [
    'Vegetarian', 'Vegan', 'Gluten-free', 'Dairy-free', 'Quick', 'Spicy',
    'Comfort food', 'Healthy', 'Dessert', 'Breakfast', 'Dinner', 'Snack'
  ];

  @override
  void initState() {
    super.initState();
    _draft = widget.edit?.copy() ?? store.newDraft();
    _name = TextEditingController(text: _draft.name);
    _subtitle = TextEditingController(text: _draft.subtitle);
    _restaurant = TextEditingController(text: _draft.restaurant);
    _serves = TextEditingController(text: _draft.serves?.toString() ?? '');
    _prep = TextEditingController(text: _draft.prep?.toString() ?? '');
    _cook = TextEditingController(text: _draft.cook?.toString() ?? '');
    _headnote = TextEditingController(text: _draft.headnote);
    _notes = TextEditingController(text: _draft.notes);
    _heat = _draft.heat;
    _category = _draft.category;
    _tags = [..._draft.tags];
    for (final it in _draft.groups.expand((g) => g.items)) {
      _ing.add(TextEditingController(text: it.text));
    }
    if (_ing.isEmpty) _ing.add(TextEditingController());
    for (final s in _draft.method) {
      _steps.add(TextEditingController(text: s.text));
    }
    if (_steps.isEmpty) _steps.add(TextEditingController());
  }

  @override
  void dispose() {
    for (final c in [
      _name, _subtitle, _restaurant, _serves, _prep, _cook, _headnote, _notes,
      _tagInput, ..._ing, ..._steps
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    _draft.name = _name.text.trim();
    if (_draft.name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Give your recipe a name first')));
      return;
    }
    _draft.subtitle = _subtitle.text.trim();
    _draft.restaurant = _restaurant.text.trim();
    _draft.serves = int.tryParse(_serves.text.trim());
    _draft.prep = int.tryParse(_prep.text.trim());
    _draft.cook = int.tryParse(_cook.text.trim());
    _draft.headnote = _headnote.text.trim();
    _draft.notes = _notes.text.trim();
    _draft.heat = _heat;
    _draft.category = _category;
    _draft.tags = _tags;
    final items = _ing
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .map((t) => Ingredient(t))
        .toList();
    _draft.groups = items.isEmpty ? [] : [IngredientGroup(items: items)];
    _draft.method = _steps
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .map((t) => MethodStep(t))
        .toList();
    store.saveRecipe(_draft);
    // Now that the change is committed, drop the files the user removed.
    for (final p in _pendingPhotoDeletes) {
      store.deletePhotoFile(p);
    }
    _pendingPhotoDeletes.clear();
    _saved = true;
    Navigator.of(context).pop();
  }

  /// True if the form differs from what's stored — drives the "discard?" prompt.
  bool get _isDirty {
    if (_pendingPhotoDeletes.isNotEmpty || _addedPhotos.isNotEmpty) return true;
    final o = widget.edit;
    String t(TextEditingController c) => c.text.trim();
    if (o == null) {
      // A brand-new recipe is dirty as soon as anything has been typed.
      return t(_name).isNotEmpty ||
          t(_subtitle).isNotEmpty ||
          t(_restaurant).isNotEmpty ||
          t(_headnote).isNotEmpty ||
          t(_notes).isNotEmpty ||
          _heat != 0 ||
          _category.isNotEmpty ||
          _tags.isNotEmpty ||
          _ing.any((c) => c.text.trim().isNotEmpty) ||
          _steps.any((c) => c.text.trim().isNotEmpty);
    }
    if (t(_name) != o.name ||
        t(_subtitle) != o.subtitle ||
        t(_restaurant) != o.restaurant ||
        t(_headnote) != o.headnote ||
        t(_notes) != o.notes ||
        _heat != o.heat ||
        _category != o.category ||
        t(_serves) != (o.serves?.toString() ?? '') ||
        t(_prep) != (o.prep?.toString() ?? '') ||
        t(_cook) != (o.cook?.toString() ?? '')) {
      return true;
    }
    if (!listEquals(_tags, o.tags)) return true;
    final ing = _ing.map((c) => c.text.trim()).where((s) => s.isNotEmpty).toList();
    if (!listEquals(
        ing, o.groups.expand((g) => g.items).map((i) => i.text).toList())) {
      return true;
    }
    final steps =
        _steps.map((c) => c.text.trim()).where((s) => s.isNotEmpty).toList();
    return !listEquals(steps, o.method.map((m) => m.text).toList());
  }

  /// Offer to save before leaving. Returns true if it's safe to pop.
  Future<bool> _confirmLeave() async {
    if (_saved || !_isDirty) return true;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Brand.paper,
        title: const Text('Keep your changes?',
            style: TextStyle(fontFamily: Brand.displayFace)),
        content: Text(
            widget.edit == null
                ? "This recipe hasn't been saved yet."
                : 'You have unsaved changes to this recipe.',
            style: TextStyle(color: Brand.inkSoft, height: 1.4)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: Text('Keep editing', style: TextStyle(color: Brand.muted))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'discard'),
              child: Text('Discard', style: TextStyle(color: Brand.chili))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (choice == 'save') {
      _save(); // pops on success; validation failure keeps us here
      return false;
    }
    if (choice == 'discard') {
      // Remove any photos this session copied in, so nothing is orphaned.
      for (final p in _addedPhotos) {
        store.deletePhotoFile(p);
      }
      return true;
    }
    return false; // cancel / dismissed
  }

  Future<void> _addPhoto() async {
    bool camera = false;
    if (!isDesktop) {
      // Mobile: let the user choose camera or gallery. Desktop goes straight
      // to a file dialog (no camera plugin there).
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
      if (src == null) return;
      camera = src == ImageSource.camera;
    }
    try {
      final path = await pickImagePath(camera: camera);
      if (path == null) return;
      final dst = await store.storePhoto(_draft.id, path);
      if (!mounted) return;
      setState(() {
        _draft.photos.add(dst);
        _addedPhotos.add(dst);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't add that photo")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(widget.edit == null ? 'New recipe' : 'Edit recipe',
            style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 20)),
        actions: [
          TextButton(
            onPressed: _save,
            child: Text('Save',
                style: TextStyle(
                    color: Brand.leaf, fontWeight: FontWeight.w700, fontSize: 15)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        children: [
          _photoStrip(),
          const SizedBox(height: 18),
          _field(_name, 'Recipe name', big: true),
          _field(_subtitle, 'Subtitle — cuisine, or the dish as named'),
          _field(_restaurant, 'Where you had it (restaurant, or blank for home)'),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _num(_serves, 'Serves')),
            const SizedBox(width: 10),
            Expanded(child: _num(_prep, 'Prep (min)')),
            const SizedBox(width: 10),
            Expanded(child: _num(_cook, 'Cook (min)')),
          ]),
          const SizedBox(height: 18),
          const SectionLabel('Category'),
          _categoryPicker(),
          const SizedBox(height: 18),
          const SectionLabel('Heat'),
          _heatPicker(),
          const SizedBox(height: 18),
          _field(_headnote, 'Description / the story', lines: 3),
          const SizedBox(height: 10),
          _dynamicSection('Ingredients', _ing, 'e.g. 2 cloves garlic, minced'),
          const SizedBox(height: 18),
          _dynamicSection('Method', _steps, 'Describe a step…', numbered: true),
          const SizedBox(height: 18),
          _tagsSection(),
          const SizedBox(height: 18),
          _field(_notes, 'Notes — substitutions, tweaks, memories', lines: 3),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Brand.leafFill,
                minimumSize: const Size.fromHeight(50)),
            onPressed: _save,
            child: Text(widget.edit == null ? 'Save recipe' : 'Save changes'),
          ),
        ],
      ),
    ),
    );
  }

  Widget _photoStrip() {
    final photos = _draft.photos.where((p) => File(p).existsSync()).toList();
    return SizedBox(
      height: 96,
      child: ListView(scrollDirection: Axis.horizontal, children: [
        GestureDetector(
          onTap: _addPhoto,
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
                color: Brand.wash,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Brand.rule)),
            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_a_photo, color: Brand.leaf),
                  const SizedBox(height: 4),
                  Text('Add photo',
                      style: TextStyle(fontSize: 11, color: Brand.muted)),
                ]),
          ),
        ),
        for (final p in photos) ...[
          const SizedBox(width: 8),
          Stack(children: [
            ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(File(p),
                    width: 96, height: 96, fit: BoxFit.cover)),
            Positioned(
              top: 2,
              right: 2,
              child: GestureDetector(
                // Stage the removal — the file is only unlinked on Save, so
                // backing out of an edit can't destroy a photo the saved
                // recipe still points at.
                onTap: () => setState(() {
                  _draft.photos.remove(p);
                  _pendingPhotoDeletes.add(p);
                }),
                child: Container(
                  decoration: const BoxDecoration(
                      color: Colors.black54, shape: BoxShape.circle),
                  padding: const EdgeInsets.all(3),
                  child: const Icon(Icons.close, size: 15, color: Colors.white),
                ),
              ),
            ),
          ]),
        ],
      ]),
    );
  }

  Widget _field(TextEditingController c, String hint,
      {int lines = 1, bool big = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        maxLines: lines,
        textCapitalization: TextCapitalization.sentences,
        style: big
            ? const TextStyle(fontFamily: Brand.displayFace, fontSize: 22)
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
      ),
    );
  }

  Widget _num(TextEditingController c, String hint) => TextField(
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: TextStyle(color: Brand.ink),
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

  void _addTag(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return;
    if (!_tags.any((e) => e.toLowerCase() == t.toLowerCase())) {
      setState(() => _tags.add(t));
    }
    _tagInput.clear();
  }

  Widget _tagsSection() {
    final unused = _suggestedTags
        .where((s) => !_tags.any((t) => t.toLowerCase() == s.toLowerCase()))
        .toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionLabel('Tags'),
      const SizedBox(height: 4),
      if (_tags.isNotEmpty)
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final t in _tags)
              Chip(
                label: Text(t),
                backgroundColor: Brand.leafFill.withValues(alpha: 0.12),
                side: BorderSide(color: Brand.leaf.withValues(alpha: 0.4)),
                labelStyle: TextStyle(color: Brand.leaf, fontSize: 13),
                deleteIconColor: Brand.leaf,
                onDeleted: () => setState(() => _tags.remove(t)),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
      TextField(
        controller: _tagInput,
        textInputAction: TextInputAction.done,
        onSubmitted: _addTag,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          hintText: 'Add a tag…',
          isDense: true,
          filled: true,
          fillColor: Brand.wash,
          suffixIcon: IconButton(
              icon: Icon(Icons.add, color: Brand.leaf),
              onPressed: () => _addTag(_tagInput.text)),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none),
        ),
      ),
      if (unused.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final s in unused)
              ActionChip(
                label: Text('+ $s'),
                backgroundColor: Brand.wash,
                side: BorderSide(color: Brand.rule),
                labelStyle: TextStyle(color: Brand.muted, fontSize: 12.5),
                onPressed: () => _addTag(s),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
      ],
    ]);
  }

  /// Dish type. The standard list plus anything the user has typed before,
  /// and an option to name a new one — the list is a starting point, not a
  /// closed set.
  Widget _categoryPicker() {
    final options = <String>{
      ...Recipe.categories,
      ...store.recipes.map((r) => r.category).where((c) => c.isNotEmpty),
      if (_category.isNotEmpty) _category,
    }.toList();
    return Row(children: [
      Expanded(
        child: DropdownButtonFormField<String>(
          initialValue: _category.isEmpty ? null : _category,
          isExpanded: true,
          decoration: InputDecoration(
            hintText: 'Choose a category',
            filled: true,
            fillColor: Brand.wash,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none),
          ),
          items: [
            const DropdownMenuItem(value: '', child: Text('Uncategorised')),
            for (final c in options)
              DropdownMenuItem(value: c, child: Text(c)),
          ],
          onChanged: (v) => setState(() => _category = v ?? ''),
        ),
      ),
      const SizedBox(width: 8),
      IconButton(
        tooltip: 'Add your own category',
        icon: Icon(Icons.add_circle_outline, color: Brand.leaf),
        onPressed: _newCategory,
      ),
    ]);
  }

  Future<void> _newCategory() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _CategoryDialog(),
    );
    if (name != null && name.isNotEmpty) setState(() => _category = name);
  }

  Widget _heatPicker() {
    return Row(children: [
      for (var i = 0; i < 5; i++)
        GestureDetector(
          onTap: () => setState(() => _heat = (_heat == i + 1) ? i : i + 1),
          child: Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Opacity(
              opacity: i < _heat ? 1 : 0.25,
              child: const Text('🌶️', style: TextStyle(fontSize: 30)),
            ),
          ),
        ),
      const SizedBox(width: 8),
      Text(_heat == 0 ? 'no heat' : '$_heat',
          style: TextStyle(color: Brand.muted)),
    ]);
  }

  Widget _dynamicSection(
      String title, List<TextEditingController> rows, String hint,
      {bool numbered = false}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionLabel(title),
      for (var i = 0; i < rows.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (numbered)
              Padding(
                padding: const EdgeInsets.only(top: 10, right: 8),
                child: Text('${i + 1}',
                    style: TextStyle(
                        fontFamily: Brand.displayFace,
                        color: Brand.leaf,
                        fontWeight: FontWeight.w600)),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 12, right: 8),
                child: Text('•', style: TextStyle(color: Brand.leaf)),
              ),
            Expanded(
              child: TextField(
                controller: rows[i],
                maxLines: numbered ? null : 1,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: hint,
                  isDense: true,
                  filled: true,
                  fillColor: Brand.wash,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none),
                ),
              ),
            ),
            IconButton(
              icon: Icon(Icons.remove_circle_outline, color: Brand.muted),
              onPressed: rows.length == 1
                  ? null
                  : () {
                      // Dispose AFTER this frame: the TextField for this row is
                      // still mounted right now, and if it holds focus the
                      // focus-change writes back through the controller —
                      // "used after being disposed".
                      final gone = rows.removeAt(i);
                      setState(() {});
                      WidgetsBinding.instance
                          .addPostFrameCallback((_) => gone.dispose());
                    },
            ),
          ]),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => rows.add(TextEditingController())),
          icon: const Icon(Icons.add, size: 18),
          label: Text('Add ${numbered ? 'step' : 'ingredient'}'),
          style: TextButton.styleFrom(foregroundColor: Brand.leaf),
        ),
      ),
    ]);
  }
}


/// "Name your own category" — a StatefulWidget so the controller is disposed
/// by the framework, never after an await on the dialog.
class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog();
  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: Brand.paper,
        title: const Text('New category',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 19)),
        content: TextField(
          controller: _c,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
              labelText: 'Category', hintText: 'e.g. Dim sum, Mezze, Braise'),
          onSubmitted: (v) => Navigator.pop(context, v.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: TextStyle(color: Brand.muted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
            onPressed: () => Navigator.pop(context, _c.text.trim()),
            child: const Text('Add'),
          ),
        ],
      );
}
