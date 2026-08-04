import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../brand.dart';
import '../format.dart';
import '../export_service.dart';
import '../models.dart';
import '../store.dart';
import 'recipe_screen.dart';
import 'recipe_picker.dart';
import 'widgets.dart';

/// Delegates to the shared formatter so negatives read "-$350", not "$-350".
String _money(double v) => money(v);

/// Menus — reusable tasting / prix-fixe / seasonal menus you design once and
/// apply to catering events.
class MenusScreen extends StatefulWidget {
  const MenusScreen({super.key});
  @override
  State<MenusScreen> createState() => _MenusScreenState();
}

class _MenusScreenState extends State<MenusScreen> {
  String? _season; // filter

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: const Text('Menus',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 22)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.leafFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New menu'),
        onPressed: () async {
          final m = store.newMenu();
          final ok = await showMenuEdit(context, m, isNew: true);
          if (ok == true && context.mounted) {
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => MenuDetailScreen(m.id)));
          }
        },
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.menus.isEmpty) return _empty();
          final shown = _season == null
              ? store.menus
              : store.menus.where((m) => m.season == _season).toList();
          return Column(children: [
            _seasonBar(),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Text('No $_season menus',
                          style: TextStyle(color: Brand.muted)))
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 96),
                      children: [for (final m in shown) _tile(context, m)],
                    ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _seasonBar() => SizedBox(
        height: 46,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          children: [
            for (final s in ['All', ...Menu.seasons])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(s),
                  selected: (s == 'All') ? _season == null : _season == s,
                  showCheckmark: false,
                  backgroundColor: Brand.wash,
                  selectedColor: Brand.leaf,
                  side: BorderSide(color: Brand.rule),
                  labelStyle: TextStyle(
                      color: ((s == 'All') ? _season == null : _season == s)
                          ? Colors.white
                          : Brand.ink,
                      fontSize: 13),
                  onSelected: (_) =>
                      setState(() => _season = s == 'All' ? null : s),
                ),
              ),
          ],
        ),
      );

  Widget _tile(BuildContext context, Menu m) => ListTile(
        leading: CircleAvatar(
            radius: 26,
            backgroundColor: Brand.leafFill.withValues(alpha: 0.12),
            child: Icon(Icons.menu_book_outlined, color: Brand.leaf)),
        title: Text(m.name.isEmpty ? 'Untitled menu' : m.name,
            style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 17)),
        subtitle: Text(
            [
              if (m.season.isNotEmpty) m.season,
              '${m.courses.length} courses',
              '${m.dishCount} dishes',
              if (m.pricePerHead > 0) '${_money(m.pricePerHead)}/head',
            ].join(' · '),
            style: TextStyle(color: Brand.muted, fontSize: 12.5)),
        trailing: Icon(Icons.chevron_right, color: Brand.muted),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => MenuDetailScreen(m.id))),
      );

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.menu_book_outlined, size: 54, color: Brand.muted),
            const SizedBox(height: 14),
            Text('No menus yet',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
            const SizedBox(height: 8),
            Text(
              'Design a tasting menu, a prix-fixe, or a seasonal spread once — '
              'then apply it to any event with one tap.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
          ]),
        ),
      );
}

// ------------------------------------------------------------ menu detail

class MenuDetailScreen extends StatelessWidget {
  final String menuId;
  const MenuDetailScreen(this.menuId, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final m = store.menuById(menuId);
        if (m == null) return const Scaffold();
        return Scaffold(
          appBar: AppBar(
            title: Text(m.name.isEmpty ? 'Menu' : m.name,
                style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 20)),
            actions: [
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (v) async {
                  switch (v) {
                    case 'edit':
                      showMenuEdit(context, m);
                    case 'print':
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Building menu…')));
                      try {
                        await exportMenu(m);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Export failed: $e')));
                        }
                      }
                    case 'apply':
                      _applyToEvent(context, m);
                    case 'delete':
                      store.deleteMenu(m.id);
                      Navigator.of(context).pop();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit details')),
                  PopupMenuItem(
                      value: 'print', child: Text('Print / export menu (PDF)')),
                  PopupMenuItem(
                      value: 'apply', child: Text('Apply to an event')),
                  PopupMenuItem(value: 'delete', child: Text('Delete menu')),
                ],
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: Brand.leafFill,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.playlist_add),
            label: const Text('Add course'),
            onPressed: () => _addCourse(context, m),
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              _summary(m),
              if (m.courses.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                  child: Text(
                      'No courses yet. Tap "Add course" to build your menu — '
                      'e.g. Amuse-bouche, First, Main, Dessert.',
                      style: TextStyle(color: Brand.muted, height: 1.5)),
                )
              else
                for (var i = 0; i < m.courses.length; i++)
                  _courseBlock(context, m, i),
              if (m.notes.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: SectionLabel('Notes'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(m.notes,
                      style: TextStyle(color: Brand.inkQuiet, height: 1.5)),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _summary(Menu m) => Container(
        margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Brand.wash, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          if (m.season.isNotEmpty) ...[
            Chip(
              label: Text(m.season),
              backgroundColor: Brand.leafFill.withValues(alpha: 0.12),
              labelStyle: TextStyle(color: Brand.leaf, fontSize: 12.5),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(width: 10),
          ],
          Text('${m.courses.length} courses · ${m.dishCount} dishes',
              style: TextStyle(color: Brand.inkQuiet)),
          const Spacer(),
          if (m.pricePerHead > 0)
            Text('${_money(m.pricePerHead)}/head',
                style: TextStyle(
                    fontFamily: Brand.displayFace,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Brand.ink)),
        ]),
      );

  Widget _courseBlock(BuildContext context, Menu m, int i) {
    final c = m.courses[i];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 2),
        child: Row(children: [
          Expanded(
            child: Text(
                (c.label.isEmpty ? 'Course ${i + 1}' : c.label).toUpperCase(),
                style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w700,
                    color: Brand.leaf)),
          ),
          IconButton(
            icon: Icon(Icons.close, size: 18, color: Brand.muted),
            tooltip: 'Remove course',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              m.courses.removeAt(i);
              store.saveMenu(m);
            },
          ),
        ]),
      ),
      for (final it in c.items)
        Builder(builder: (context) {
          final r = store.byId(it.recipeId);
          return ListTile(
            dense: true,
            leading: r == null ? null : RecipeThumb(r, size: 38),
            title: Text(r?.name.isEmpty ?? true ? 'Recipe removed' : r!.name,
                style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 15)),
            subtitle: r != null && r.subtitle.isNotEmpty
                ? Text(r.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Brand.muted, fontSize: 12))
                : null,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              InkWell(
                onTap: () => _setItemPrice(context, m, it, r),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(it.price > 0 ? _money(it.price) : 'price',
                      style: TextStyle(
                          fontFamily: Brand.displayFace,
                          fontSize: 15,
                          color: it.price > 0 ? Brand.ink : Brand.leaf)),
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, size: 18, color: Brand.muted),
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  c.items.remove(it);
                  store.saveMenu(m);
                },
              ),
            ]),
            onTap: r == null
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => RecipeScreen.single(r))),
          );
        }),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
        child: TextButton.icon(
          onPressed: () async {
            final r = await RecipePicker.show(context, title: 'Add a dish');
            if (r != null) {
              // seed the à-la-carte price from the recipe's cost @ 30%.
              final seed = r.costPerServing > 0
                  ? (r.costPerServing / 0.30 * 100).roundToDouble() / 100
                  : 0.0;
              c.items.add(MenuItem(recipeId: r.id, price: seed));
              store.saveMenu(m);
            }
          },
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Add dish'),
          style: TextButton.styleFrom(foregroundColor: Brand.leaf),
        ),
      ),
    ]);
  }

  Future<void> _setItemPrice(
      BuildContext context, Menu m, MenuItem it, Recipe? r) async {
    final ctrl =
        TextEditingController(text: it.price == 0 ? '' : it.price.toString());
    final suggested = (r?.costPerServing ?? 0) > 0
        ? (r!.costPerServing / 0.30 * 100).roundToDouble() / 100
        : 0.0;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Brand.paper,
        title: const Text('Menu price', style: TextStyle(fontFamily: Brand.displayFace)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
            ],
            decoration: const InputDecoration(prefixText: '\$ '),
          ),
          if (suggested > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => ctrl.text = suggested.toString(),
                child: Text('Suggest ${_money(suggested)} (cost @ 30%)',
                    style: TextStyle(color: Brand.leaf, fontSize: 12.5)),
              ),
            ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: Brand.muted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
            onPressed: () {
              it.price = double.tryParse(ctrl.text.trim()) ?? 0;
              store.saveMenu(m);
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _addCourse(BuildContext context, Menu m) async {
    final ctrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Brand.paper,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Name this course',
                    style: TextStyle(
                        fontFamily: Brand.displayFace, fontSize: 18, color: Brand.ink)),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    hintText: 'e.g. Amuse-bouche, First, Main…',
                    filled: true,
                    fillColor: Brand.wash,
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final s in const [
                    'Amuse-bouche', 'First', 'Second', 'Fish', 'Main', 'Cheese',
                    'Dessert', 'Appetizer', 'Side', 'Drink'
                  ])
                    ActionChip(
                      label: Text(s),
                      backgroundColor: Brand.wash,
                      side: BorderSide(color: Brand.rule),
                      labelStyle: TextStyle(color: Brand.ink, fontSize: 12.5),
                      onPressed: () {
                        m.courses.add(MenuCourse(label: s));
                        store.saveMenu(m);
                        Navigator.pop(ctx);
                      },
                    ),
                ]),
                const SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: Brand.leafFill,
                      minimumSize: const Size.fromHeight(48)),
                  onPressed: () {
                    m.courses.add(MenuCourse(label: ctrl.text.trim()));
                    store.saveMenu(m);
                    Navigator.pop(ctx);
                  },
                  child: const Text('Add course'),
                ),
              ]),
        ),
      ),
    );
  }

  Future<void> _applyToEvent(BuildContext context, Menu m) async {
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
            child: Text('Apply to which event?',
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
    if (event == null) return;
    var n = 0;
    for (final c in m.courses) {
      for (final it in c.items) {
        final r = store.byId(it.recipeId);
        event.dishes.add(EventDish(
          recipeId: it.recipeId,
          course: c.label.isEmpty ? 'Other' : c.label,
          servings: event.guests,
          costPerServing: r?.costPerServing ?? 0,
        ));
        n++;
      }
    }
    if (m.pricePerHead > 0 && event.pricePerHead == 0) {
      event.pricePerHead = m.pricePerHead;
    }
    store.saveEvent(event);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Added $n dishes from ${m.name} to ${event.name}')));
    }
  }
}

// ------------------------------------------------------------ edit sheet

Future<bool?> showMenuEdit(BuildContext context, Menu m, {bool isNew = false}) =>
    showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Brand.paper,
      isScrollControlled: true,
      builder: (_) => _MenuEditSheet(menu: m, isNew: isNew),
    );

class _MenuEditSheet extends StatefulWidget {
  final Menu menu;
  final bool isNew;
  const _MenuEditSheet({required this.menu, required this.isNew});
  @override
  State<_MenuEditSheet> createState() => _MenuEditSheetState();
}

class _MenuEditSheetState extends State<_MenuEditSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.menu.name);
  late final TextEditingController _price = TextEditingController(
      text: widget.menu.pricePerHead == 0
          ? ''
          : widget.menu.pricePerHead.toString());
  late final TextEditingController _notes =
      TextEditingController(text: widget.menu.notes);
  late String _season = widget.menu.season;
  String? _preset; // tasting-menu template chosen for a new menu

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final n = _name.text.trim();
    if (n.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Name the menu first')));
      return;
    }
    // A tasting template pre-fills the course structure (empty, ready for dishes).
    if (_preset != null && widget.menu.courses.isEmpty) {
      for (final label in Menu.tastingPresets[_preset]!) {
        widget.menu.courses.add(MenuCourse(label: label));
      }
    }
    widget.menu
      ..name = n
      ..season = _season
      ..pricePerHead = double.tryParse(_price.text.trim()) ?? 0
      ..notes = _notes.text.trim();
    store.saveMenu(widget.menu);
    Navigator.pop(context, true);
  }

  Widget _presetChip(String label, String? value) => ChoiceChip(
        label: Text(label),
        selected: _preset == value,
        showCheckmark: false,
        backgroundColor: Brand.wash,
        selectedColor: Brand.gold,
        side: BorderSide(color: Brand.rule),
        labelStyle: TextStyle(
            color: _preset == value ? Colors.white : Brand.ink, fontSize: 13),
        onSelected: (_) => setState(() => _preset = value),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.isNew ? 'New menu' : 'Menu details',
                    style: TextStyle(
                        fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
                const SizedBox(height: 14),
                _field(_name, 'Menu name (e.g. Spring Tasting Menu)',
                    autofocus: widget.isNew),
                if (widget.isNew) ...[
                  const SizedBox(height: 12),
                  const SectionLabel('Start from a template'),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    _presetChip('Blank', null),
                    for (final k in Menu.tastingPresets.keys)
                      _presetChip(k, k),
                  ]),
                  if (_preset != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(Menu.tastingPresets[_preset]!.join('  ·  '),
                          style: TextStyle(color: Brand.muted, fontSize: 12)),
                    ),
                ],
                const SizedBox(height: 12),
                const SectionLabel('Season'),
                const SizedBox(height: 6),
                Wrap(spacing: 8, children: [
                  for (final s in ['Year-round', ...Menu.seasons])
                    ChoiceChip(
                      label: Text(s),
                      selected:
                          (s == 'Year-round') ? _season == '' : _season == s,
                      showCheckmark: false,
                      backgroundColor: Brand.wash,
                      selectedColor: Brand.leaf,
                      labelStyle: TextStyle(
                          color: ((s == 'Year-round')
                                  ? _season == ''
                                  : _season == s)
                              ? Colors.white
                              : Brand.ink,
                          fontSize: 13),
                      onSelected: (_) =>
                          setState(() => _season = s == 'Year-round' ? '' : s),
                    ),
                ]),
                const SizedBox(height: 12),
                _field(_price, 'Price per head (\$, optional)', number: true),
                const SizedBox(height: 10),
                _field(_notes, 'Notes — pairings, allergens, timing…',
                    lines: 3),
                const SizedBox(height: 18),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: Brand.leafFill,
                      minimumSize: const Size.fromHeight(50)),
                  onPressed: _save,
                  child: Text(widget.isNew ? 'Create menu' : 'Save'),
                ),
              ]),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String hint,
          {int lines = 1, bool autofocus = false, bool number = false}) =>
      TextField(
        controller: c,
        maxLines: lines,
        autofocus: autofocus,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        inputFormatters: number
            ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
            : null,
        textCapitalization:
            number ? TextCapitalization.none : TextCapitalization.sentences,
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
}
