import 'dart:io';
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
  late List<String> _tags;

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
    Navigator.of(context).pop();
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
    final path = await pickImagePath(camera: camera);
    if (path != null) {
      final dst = await store.storePhoto(_draft.id, path);
      setState(() => _draft.photos.add(dst));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.edit == null ? 'New recipe' : 'Edit recipe',
            style: const TextStyle(fontFamily: 'Georgia', fontSize: 20)),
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
                backgroundColor: Brand.leaf,
                minimumSize: const Size.fromHeight(50)),
            onPressed: _save,
            child: Text(widget.edit == null ? 'Save recipe' : 'Save changes'),
          ),
        ],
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
                onTap: () => setState(() {
                  _draft.photos.remove(p);
                  store.deletePhotoFile(p);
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
            ? const TextStyle(fontFamily: 'Georgia', fontSize: 22)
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
                backgroundColor: Brand.leaf.withValues(alpha: 0.12),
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
                        fontFamily: 'Georgia',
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
                  : () => setState(() {
                        rows.removeAt(i).dispose();
                      }),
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
