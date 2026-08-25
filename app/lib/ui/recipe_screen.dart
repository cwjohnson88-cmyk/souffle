import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../ai_service.dart';
import '../brand.dart';
import '../format.dart';
import '../image_pick.dart';
import '../models.dart';
import '../quantity.dart';
import '../entitlement.dart';
import '../store.dart';
import 'pro_sheet.dart';
import '../share_recipe.dart';
import 'costing_screen.dart';
import 'widgets.dart';
import 'collections_screen.dart';
import 'cook_mode_screen.dart';
import 'create_recipe_screen.dart';

/// Recipe detail — the Hungry for Thailand layout (photo on top, everything
/// stacked below), now showing a USER recipe with edit / delete / photos.
/// Swipe left/right to move through the list you came from (loops).
class RecipeScreen extends StatefulWidget {
  final List<Recipe> recipes;
  final int initialIndex;
  const RecipeScreen(this.recipes, this.initialIndex, {super.key});
  RecipeScreen.single(Recipe r, {super.key})
      : recipes = [r],
        initialIndex = 0;

  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  late final PageController _pc;
  late int _i;

  @override
  void initState() {
    super.initState();
    _i = widget.initialIndex;
    _pc = PageController(initialPage: _i);
    store.setBookmark(widget.recipes[_i].id);
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  String get _curId => widget.recipes[_i % widget.recipes.length].id;

  @override
  Widget build(BuildContext context) {
    final n = widget.recipes.length;
    final loop = n > 1;
    return Scaffold(
      body: PageView.builder(
        controller: _pc,
        itemCount: loop ? null : n,
        onPageChanged: (page) {
          final idx = page % n;
          setState(() => _i = idx);
          store.setBookmark(widget.recipes[idx].id);
        },
        itemBuilder: (_, page) => _RecipePage(widget.recipes[page % n].id),
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final r = store.byId(_curId);
          return r == null ? const SizedBox.shrink() : _ActionBar(r);
        },
      ),
    );
  }
}

// ------------------------------------------------------------ one page

class _RecipePage extends StatelessWidget {
  final String recipeId;
  const _RecipePage(this.recipeId);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final r = store.byId(recipeId);
        if (r == null) return const SizedBox.shrink(); // deleted
        final cover = r.coverPhoto;
        return CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: false,
              expandedHeight: 300,
              backgroundColor: Brand.paper,
              foregroundColor: Colors.white,
              actions: [_menu(context, r)],
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(fit: StackFit.expand, children: [
                  if (cover != null && File(cover).existsSync())
                    Image.file(File(cover), fit: BoxFit.cover)
                  else
                    Container(
                      color: Brand.leafFill,
                      child: Icon(Icons.restaurant_menu,
                          size: 90, color: Colors.white.withValues(alpha: 0.5)),
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black26, Colors.transparent, Colors.black38],
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            SliverToBoxAdapter(child: _Body(r)),
          ],
        );
      },
    );
  }

  /// Spell out what else a delete takes with it — this recipe may be on a
  /// booked event's menu or a printed menu.
  static String _deleteWarning(Recipe r) {
    final u = store.recipeUsage(r.id);
    final name = r.name.isEmpty ? 'This recipe' : '“${r.name}”';
    final bits = <String>[
      if (u.events > 0) '${u.events} catering event${u.events == 1 ? '' : 's'}',
      if (u.menus > 0) '${u.menus} menu${u.menus == 1 ? '' : 's'}',
      if (u.planned > 0) '${u.planned} planned meal${u.planned == 1 ? '' : 's'}',
    ];
    if (bits.isEmpty) return '$name will be permanently deleted.';
    final where = bits.length == 1
        ? bits.first
        : '${bits.sublist(0, bits.length - 1).join(', ')} and ${bits.last}';
    return '$name is used in $where. Deleting it removes it from there too.';
  }

  Widget _menu(BuildContext context, Recipe r) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert),
      onSelected: (v) async {
        if (v == 'edit') {
          await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => CreateRecipeScreen(edit: r)));
        } else if (v == 'book') {
          showAddToCollectionSheet(context, r.id);
        } else if (v == 'event') {
          await _addToEvent(context, r);
        } else if (v == 'share') {
          await shareRecipe(r);
        } else if (v == 'delete') {
          final yes = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: Brand.paper,
              title: const Text('Delete recipe?'),
              content: Text(_deleteWarning(r)),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel')),
                TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text('Delete', style: TextStyle(color: Brand.chili))),
              ],
            ),
          );
          if (yes == true) {
            store.deleteRecipe(r.id);
            if (context.mounted) Navigator.of(context).pop();
          }
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'edit', child: Text('Edit')),
        PopupMenuItem(value: 'book', child: Text('Add to book')),
        PopupMenuItem(value: 'event', child: Text('Add to catering event')),
        PopupMenuItem(value: 'share', child: Text('Share')),
        PopupMenuItem(value: 'delete', child: Text('Delete')),
      ],
    );
  }
}

// ------------------------------------------------------------ body

class _Body extends StatelessWidget {
  final Recipe r;
  const _Body(this.r);

  String get _eyebrow => r.restaurant.isNotEmpty
      ? r.restaurant
      : (r.createdDate.isEmpty ? 'my kitchen' : r.createdDate);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_eyebrow.toLowerCase(), style: Brand.eyebrow),
        const SizedBox(height: 6),
        Text(r.name.isEmpty ? 'Untitled recipe' : r.name,
            style: const TextStyle(
                fontFamily: Brand.displayFace,
                fontSize: 27,
                fontWeight: FontWeight.w600,
                height: 1.05)),
        if (r.subtitle.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child:
                Text(r.subtitle, style: TextStyle(color: Brand.leaf, fontSize: 16)),
          ),
        const SizedBox(height: 14),
        Divider(color: Brand.rule, height: 1),
        _metaRow(),
        Divider(color: Brand.rule, height: 1),
        const SizedBox(height: 14),
        if (r.headnote.isNotEmpty) ...[
          Text(r.headnote,
              style: TextStyle(
                  fontStyle: FontStyle.italic,
                  color: Brand.inkQuiet,
                  height: 1.55,
                  fontSize: 15)),
          const SizedBox(height: 20),
        ],
        if (r.groups.any((g) => g.items.isNotEmpty)) ...[
          _Ingredients(r),
          const SizedBox(height: 22),
        ],
        if (r.method.isNotEmpty) ...[
          _method(context),
          const SizedBox(height: 20),
        ],
        if (r.tools.isNotEmpty) ...[
          const SectionLabel('Tools'),
          ...r.tools.map((t) => Text('•  $t',
              style: TextStyle(color: Brand.inkSoft, height: 1.5))),
          const SizedBox(height: 20),
        ],
        _Cost(r),
        _Nutrition(r),
        const SizedBox(height: 20),
        _Photos(r, menu: false),
        const SizedBox(height: 16),
        _Photos(r, menu: true),
        const SizedBox(height: 16),
        if (r.notes.isNotEmpty) ...[
          const SectionLabel('Notes'),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: Brand.wash, borderRadius: BorderRadius.circular(10)),
            child: Text(r.notes,
                style: TextStyle(color: Brand.inkQuiet, height: 1.5)),
          ),
          const SizedBox(height: 16),
        ],
        if (r.tags.isNotEmpty) ...[
          const SectionLabel('Tags'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final t in r.tags)
                Chip(
                  label: Text(t),
                  backgroundColor: Brand.leafFill.withValues(alpha: 0.1),
                  side: BorderSide(color: Brand.leaf.withValues(alpha: 0.3)),
                  labelStyle: TextStyle(color: Brand.leaf, fontSize: 12.5),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 18),
        ],
        _InBooks(r),
        OutlinedButton.icon(
          onPressed: () => shareRecipe(r),
          icon: const Icon(Icons.ios_share, size: 18),
          label: const Text('Send this recipe to a friend'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Brand.leaf,
            side: BorderSide(color: Brand.leaf),
            minimumSize: const Size.fromHeight(46),
          ),
        ),
      ]),
    );
  }

  Widget _metaRow() {
    Widget cell(String k, Widget v) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(k.toUpperCase(),
                style:
                    TextStyle(fontSize: 9, letterSpacing: 1, color: Brand.muted)),
            const SizedBox(height: 3),
            DefaultTextStyle(
                style: TextStyle(
                    fontWeight: FontWeight.w600, color: Brand.ink, fontSize: 13),
                child: v),
          ],
        );
    String mins(int? m) => m == null ? '—' : '$m min';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        cell('Serves', Text(r.serves?.toString() ?? '—')),
        cell('Prep', Text(mins(r.prep))),
        cell('Cook', Text(mins(r.cook))),
        cell('Heat', HeatMarks(r.heat, size: 13)),
      ]),
    );
  }

  Widget _method(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const SectionLabel('Method'),
        const Spacer(),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => CookModeScreen(r))),
          icon: const Icon(Icons.restaurant, size: 16),
          label: const Text('Cook'),
          style: FilledButton.styleFrom(
              backgroundColor: Brand.leafFill,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ),
      ]),
      const SizedBox(height: 4),
      for (var i = 0; i < r.method.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 26,
              child: Text('${i + 1}',
                  style: TextStyle(
                      fontFamily: Brand.displayFace,
                      fontSize: 17,
                      color: Brand.leaf,
                      fontWeight: FontWeight.w600)),
            ),
            Expanded(
              child: RichText(
                text: TextSpan(
                  style: TextStyle(
                      color: Brand.inkSoft, height: 1.5, fontSize: 14.5),
                  children: [
                    if (r.method[i].lead.isNotEmpty)
                      TextSpan(
                          text: '${r.method[i].lead} ',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: Brand.ink)),
                    TextSpan(text: r.method[i].text),
                  ],
                ),
              ),
            ),
          ]),
        ),
    ]);
  }
}

// ------------------------------------------------------------ ingredients

/// Ingredients with a servings scaler: change "serves N" and every amount
/// recomputes. "Add all" adds the scaled lines to the shopping list.
class _Ingredients extends StatefulWidget {
  final Recipe r;
  const _Ingredients(this.r);
  @override
  State<_Ingredients> createState() => _IngredientsState();
}

class _IngredientsState extends State<_Ingredients> {
  late int? _serves = widget.r.serves;

  double get _factor {
    final base = widget.r.serves;
    if (base == null || base <= 0 || _serves == null) return 1.0;
    return _serves! / base;
  }

  String _scaled(String text) => scaleIngredient(text, _factor);

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final canScale = r.serves != null && r.serves! > 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const SectionLabel('Ingredients'),
        TextButton.icon(
          onPressed: () {
            HapticFeedback.selectionClick();
            final n = store.addShopping(
                r.groups.expand((g) => g.items).map((i) => _scaled(i.text)),
                from: r.name.isEmpty ? 'A recipe' : r.name);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(n > 0
                    ? 'Added $n ${n == 1 ? "item" : "items"} to shopping list'
                    : 'Already on your shopping list')));
          },
          icon: const Icon(Icons.add_shopping_cart, size: 18),
          label: const Text('Add all'),
          style: TextButton.styleFrom(foregroundColor: Brand.leaf),
        ),
      ]),
      if (canScale) _servesStepper(),
      for (final g in r.groups)
        if (g.items.isNotEmpty)
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (g.label != null && g.label!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 4),
                child: Text(g.label!.toUpperCase(),
                    style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1,
                        color: Brand.muted,
                        fontWeight: FontWeight.w600)),
              ),
            ...g.items.map((it) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('•  ', style: TextStyle(color: Brand.leaf)),
                        Expanded(
                            child: Text(_scaled(it.text),
                                style: TextStyle(
                                    color: Brand.inkSoft, height: 1.4))),
                      ]),
                )),
          ]),
    ]);
  }

  Widget _servesStepper() {
    final changed = _serves != widget.r.serves;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 2),
      child: Row(children: [
        Container(
          decoration: BoxDecoration(
              color: Brand.wash, borderRadius: BorderRadius.circular(22)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _round(Icons.remove, () {
              if ((_serves ?? 1) > 1) setState(() => _serves = _serves! - 1);
            }),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text('serves $_serves',
                  style: TextStyle(
                      fontFamily: Brand.displayFace,
                      fontSize: 15,
                      color: Brand.ink)),
            ),
            _round(Icons.add, () {
              if ((_serves ?? 1) < 99) setState(() => _serves = (_serves ?? 1) + 1);
            }),
          ]),
        ),
        if (changed)
          TextButton(
            onPressed: () => setState(() => _serves = widget.r.serves),
            child: Text('reset', style: TextStyle(color: Brand.muted)),
          ),
      ]),
    );
  }

  Widget _round(IconData icon, VoidCallback onTap) => InkWell(
        customBorder: const CircleBorder(),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 20, color: Brand.leaf),
        ),
      );
}

// ------------------------------------------------------------ in books

/// Shows which recipe books this recipe belongs to, tappable to open them.
class _InBooks extends StatelessWidget {
  final Recipe r;
  const _InBooks(this.r);
  @override
  Widget build(BuildContext context) {
    final books = store.collectionsForRecipe(r.id);
    if (books.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SectionLabel('In books'),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final c in books)
            ActionChip(
              avatar: Icon(Icons.auto_stories_outlined,
                  size: 16, color: Brand.leaf),
              label: Text(c.name.isEmpty ? 'Untitled' : c.name),
              backgroundColor: Brand.wash,
              side: BorderSide(color: Brand.rule),
              labelStyle: TextStyle(color: Brand.ink, fontSize: 12.5),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => CollectionDetailScreen(c.id))),
            ),
        ]),
      ]),
    );
  }
}

// ------------------------------------------------------------ food cost

/// Per-serving food cost (chef-entered), with a suggested menu price at a
/// target food-cost %. Feeds catering events automatically when a dish is
/// added.
class _Cost extends StatefulWidget {
  final Recipe r;
  const _Cost(this.r);
  @override
  State<_Cost> createState() => _CostState();
}

class _CostState extends State<_Cost> {
  static String _money(double v) => money(v, cents: true);

  Future<void> _edit() async {
    final ctrl = TextEditingController(
        text: widget.r.costPerServing == 0
            ? ''
            : widget.r.costPerServing.toString());
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Brand.paper,
        title: const Text('Food cost per serving',
            style: TextStyle(fontFamily: Brand.displayFace)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
          ],
          decoration: const InputDecoration(
              prefixText: '\$ ', hintText: 'e.g. 3.50'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: Brand.muted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
            onPressed: () {
              widget.r.costPerServing =
                  double.tryParse(ctrl.text.trim()) ?? 0;
              store.saveRecipe(widget.r);
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cost = widget.r.costPerServing;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const SectionLabel('Food cost'),
          const Spacer(),
          TextButton.icon(
            onPressed: _edit,
            icon: Icon(cost == 0 ? Icons.add : Icons.edit_outlined, size: 16),
            label: Text(cost == 0 ? 'Set cost' : 'Edit'),
            style: TextButton.styleFrom(foregroundColor: Brand.leaf),
          ),
        ]),
        if (cost == 0)
          Text('Add a per-serving cost to power catering margins and '
              'menu pricing.',
              style: TextStyle(color: Brand.muted, fontSize: 12.5, height: 1.4))
        else
          Row(children: [
            _stat(_money(cost), 'per serving'),
            _stat(_money(cost / 0.30), 'sell @ 30%'),
            _stat(_money(cost / 0.25), 'sell @ 25%'),
          ]),
        if (widget.r.groups.any((g) => g.items.isNotEmpty)) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  foregroundColor: Brand.leaf,
                  side: BorderSide(color: Brand.rule)),
              onPressed: () async {
                if (!await ensurePro(context, Feature.costingEngine)) return;
                if (!context.mounted) return;
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => CostingScreen(widget.r)));
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.calculate_outlined, size: 18),
              label: const Text('Estimate from price book'),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _stat(String value, String label) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
              color: Brand.wash, borderRadius: BorderRadius.circular(10)),
          child: Column(children: [
            Text(value,
                style: TextStyle(
                    fontFamily: Brand.displayFace,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Brand.ink)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: Brand.muted, fontSize: 11)),
          ]),
        ),
      );
}

// ------------------------------------------------------------ nutrition

/// AI-estimated per-serving nutrition, cached on the recipe once estimated.
class _Nutrition extends StatefulWidget {
  final Recipe r;
  const _Nutrition(this.r);
  @override
  State<_Nutrition> createState() => _NutritionState();
}

class _NutritionState extends State<_Nutrition> {
  bool _busy = false;

  Future<void> _estimate() async {
    setState(() => _busy = true);
    try {
      final n = await estimateNutrition(widget.r);
      widget.r.nutrition = n;
      store.saveRecipe(widget.r);
    } on AiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.r.nutrition;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const SectionLabel('Nutrition'),
        const SizedBox(width: 8),
        if (n.isNotEmpty)
          Text('per serving · estimated',
              style: TextStyle(color: Brand.muted, fontSize: 11)),
      ]),
      const SizedBox(height: 8),
      if (n.isEmpty)
        OutlinedButton.icon(
          onPressed: _busy ? null : _estimate,
          icon: _busy
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Brand.leaf))
              : const Icon(Icons.auto_awesome, size: 18),
          label: Text(_busy ? 'Estimating…' : 'Estimate with AI'),
          style: OutlinedButton.styleFrom(
              foregroundColor: Brand.leaf, side: BorderSide(color: Brand.leaf)),
        )
      else ...[
        Row(children: [
          _stat('${n['calories'] ?? 0}', 'kcal'),
          _stat('${n['protein'] ?? 0}g', 'protein'),
          _stat('${n['carbs'] ?? 0}g', 'carbs'),
          _stat('${n['fat'] ?? 0}g', 'fat'),
        ]),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _busy ? null : _estimate,
            child: Text(_busy ? 'Re-estimating…' : 'Re-estimate',
                style: TextStyle(color: Brand.muted, fontSize: 12)),
          ),
        ),
      ],
    ]);
  }

  Widget _stat(String value, String label) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
              color: Brand.wash, borderRadius: BorderRadius.circular(10)),
          child: Column(children: [
            Text(value,
                style: TextStyle(
                    fontFamily: Brand.displayFace,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Brand.ink)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: Brand.muted, fontSize: 11)),
          ]),
        ),
      );
}

// ------------------------------------------------------------ photos

class _Photos extends StatelessWidget {
  final Recipe r;
  final bool menu; // menu keepsakes vs dish photos
  const _Photos(this.r, {required this.menu});

  List<String> get _list => menu ? r.menuPhotos : r.photos;

  Future<void> _add(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    bool camera = false;
    // Desktop has no camera plugin — offering it threw a raw StateError at the
    // user. Go straight to a file dialog there.
    if (!isDesktop) {
      final src = await showModalBottomSheet<ImageSource>(
        context: context,
        backgroundColor: Brand.paper,
        builder: (ctx) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: Icon(Icons.photo_camera, color: Brand.leaf),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: Icon(Icons.photo_library, color: Brand.leaf),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ]),
        ),
      );
      if (src == null) return;
      camera = src == ImageSource.camera;
    }
    try {
      final path = await pickImagePath(camera: camera);
      if (path == null) return;
      final dst = await store.storePhoto(r.id, path);
      _list.add(dst);
      store.saveRecipe(r);
    } catch (_) {
      messenger.showSnackBar(
          const SnackBar(content: Text("Couldn't add that photo")));
    }
  }

  /// Deleting a photo is irreversible — confirm first. This used to fire on a
  /// bare long-press, which is exactly the gesture people try when looking for
  /// a zoom/preview.
  Future<void> _delete(BuildContext context, String path) async {
    final ok = await confirmDestructive(
      context,
      title: 'Delete this photo?',
      message: 'The photo will be removed from this recipe and deleted from '
          'your device. This can\'t be undone.',
    );
    if (!ok) return;
    _list.remove(path);
    store.deletePhotoFile(path);
    store.saveRecipe(r);
  }

  @override
  Widget build(BuildContext context) {
    final photos = _list.where((p) => File(p).existsSync()).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        SectionLabel(menu ? 'The Menu' : 'My Photos'),
        TextButton.icon(
          onPressed: () => _add(context),
          icon: const Icon(Icons.add_a_photo, size: 18),
          label: const Text('Add'),
          style: TextButton.styleFrom(foregroundColor: Brand.leaf),
        ),
      ]),
      if (photos.isEmpty)
        Text(
            menu
                ? 'Snap the menu to remember the place.'
                : 'Add your own shots — long-press a photo to remove it.',
            style: TextStyle(color: Brand.muted, fontStyle: FontStyle.italic))
      else
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: photos.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => GestureDetector(
              onLongPress: () => _delete(context, photos[i]),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(File(photos[i]),
                    width: 92, height: 92, fit: BoxFit.cover),
              ),
            ),
          ),
        ),
    ]);
  }
}

// ------------------------------------------------------------ action bar

class _ActionBar extends StatelessWidget {
  final Recipe r;
  const _ActionBar(this.r);

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, String label, bool on, VoidCallback onTap) {
      return Expanded(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: on ? Brand.chili : Brand.muted, size: 22),
              const SizedBox(height: 2),
              Text(label,
                  style: TextStyle(
                      fontSize: 10.5, color: on ? Brand.chili : Brand.muted)),
            ]),
          ),
        ),
      );
    }

    return SafeArea(
      child: Container(
        decoration:
            BoxDecoration(border: Border(top: BorderSide(color: Brand.rule))),
        child: Row(children: [
          btn(store.isFavorite(r.id) ? Icons.favorite : Icons.favorite_border,
              'Favorite', store.isFavorite(r.id), () {
            HapticFeedback.selectionClick();
            store.toggleFavorite(r.id);
          }),
          btn(Icons.playlist_add_check, 'Make next', store.inMakeNext(r.id), () {
            HapticFeedback.selectionClick();
            store.toggleMakeNext(r.id);
          }),
          btn(Icons.calendar_month, 'Plan', false, () => _addToPlan(context, r)),
          btn(Icons.edit_outlined, 'Edit', false, () {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => CreateRecipeScreen(edit: r)));
          }),
        ]),
      ),
    );
  }
}

Future<void> _addToPlan(BuildContext context, Recipe r) async {
  HapticFeedback.selectionClick();
  final today = DateTime.now();
  final days = List.generate(31, (i) => today.add(Duration(days: i)));
  const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final pick = await showModalBottomSheet<DateTime>(
    context: context,
    backgroundColor: Brand.paper,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: Text('Add to which day?',
              style: TextStyle(fontFamily: Brand.displayFace, fontSize: 18)),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (var i = 0; i < days.length; i++)
                ListTile(
                  dense: true,
                  title: Text(i == 0
                      ? 'Today'
                      : i == 1
                          ? 'Tomorrow'
                          : '${wd[days[i].weekday - 1]} ${days[i].month}/${days[i].day}'),
                  onTap: () => Navigator.pop(ctx, days[i]),
                ),
            ],
          ),
        ),
      ]),
    ),
  );
  if (pick == null || !context.mounted) return;
  // Then pick which meal of the day.
  final slot = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Brand.paper,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: Text('Which meal?',
              style: TextStyle(fontFamily: Brand.displayFace, fontSize: 18)),
        ),
        for (final s in Store.mealSlots)
          ListTile(
            title: Text(s),
            onTap: () => Navigator.pop(ctx, s),
          ),
      ]),
    ),
  );
  if (slot == null) return;
  store.addToPlan('${pick.year}-${pick.month}-${pick.day}', slot, r.id);
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Added to $slot')));
  }
}

/// Add this recipe as a dish on a catering event's menu (pick event → course).
Future<void> _addToEvent(BuildContext context, Recipe r) async {
  if (!await ensurePro(context, Feature.catering)) return;
  if (!context.mounted) return;
  HapticFeedback.selectionClick();
  if (store.events.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('No events yet — create one in the Catering tab first')));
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
              style: TextStyle(fontFamily: Brand.displayFace, fontSize: 18)),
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
          child: Text('Which course?',
              style: TextStyle(fontFamily: Brand.displayFace, fontSize: 17)),
        ),
        for (final c in CateringEvent.courses)
          ListTile(title: Text(c), onTap: () => Navigator.pop(ctx, c)),
      ]),
    ),
  );
  if (course == null) return;
  event.dishes.add(EventDish(
      recipeId: r.id,
      course: course,
      servings: event.guests,
      costPerServing: r.costPerServing));
  store.saveEvent(event);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added to ${event.name} ($course)')));
  }
}
