import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../brand.dart';
import '../models.dart';
import '../quantity.dart';
import '../repo.dart';
import '../store.dart';
import 'people_screen.dart';
import 'recipe_screen.dart';
import 'recipe_picker.dart';
import 'widgets.dart';

/// Plan: a week-based meal planner (per-day, per meal slot) and an
/// aisle-sorted shopping list, in two tabs.
class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          centerTitle: false,
          title: const Text('Planner',
              style: TextStyle(fontFamily: Brand.displayFace, fontSize: 24)),
          bottom: TabBar(
            labelColor: Brand.leaf,
            indicatorColor: Brand.leaf,
            unselectedLabelColor: Brand.muted,
            tabs: const [Tab(text: 'Meal Planner'), Tab(text: 'Shopping')],
          ),
        ),
        body: ListenableBuilder(
          listenable: store,
          builder: (context, _) =>
              TabBarView(children: [_Planner(), _Shopping()]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ meal planner

class _Planner extends StatefulWidget {
  @override
  State<_Planner> createState() => _PlannerState();
}

class _PlannerState extends State<_Planner> {
  static const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _mon = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  late DateTime _weekStart; // Monday of the shown week

  @override
  void initState() {
    super.initState();
    _weekStart = _mondayOf(DateTime.now());
  }

  DateTime _mondayOf(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';
  bool _isToday(DateTime d) {
    final n = DateTime.now();
    return d.year == n.year && d.month == n.month && d.day == n.day;
  }

  @override
  Widget build(BuildContext context) {
    final days = List.generate(7, (i) => _weekStart.add(Duration(days: i)));
    final end = days.last;
    final range = _weekStart.month == end.month
        ? '${_mon[_weekStart.month - 1]} ${_weekStart.day} – ${end.day}'
        : '${_mon[_weekStart.month - 1]} ${_weekStart.day} – ${_mon[end.month - 1]} ${end.day}';
    final thisWeek = _weekStart == _mondayOf(DateTime.now());

    return Column(children: [
      // week navigator
      Container(
        decoration:
            BoxDecoration(border: Border(bottom: BorderSide(color: Brand.rule))),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(children: [
          IconButton(
            icon: Icon(Icons.chevron_left, color: Brand.leaf),
            onPressed: () => setState(() =>
                _weekStart = _weekStart.subtract(const Duration(days: 7))),
          ),
          Expanded(
            child: Center(
              child: Text(range,
                  style: const TextStyle(
                      fontFamily: Brand.displayFace,
                      fontSize: 16,
                      fontWeight: FontWeight.w600)),
            ),
          ),
          IconButton(
            icon: Icon(Icons.chevron_right, color: Brand.leaf),
            onPressed: () => setState(
                () => _weekStart = _weekStart.add(const Duration(days: 7))),
          ),
        ]),
      ),
      if (!thisWeek)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () =>
                setState(() => _weekStart = _mondayOf(DateTime.now())),
            icon: const Icon(Icons.today, size: 16),
            label: const Text('This week'),
            style: TextButton.styleFrom(foregroundColor: Brand.leaf),
          ),
        ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            for (final d in days) _dayCard(d),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: OutlinedButton.icon(
                onPressed: () => _addWeekToShopping(days),
                icon: const Icon(Icons.add_shopping_cart, size: 18),
                label: const Text('Add this week to shopping'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: Brand.leaf,
                    side: BorderSide(color: Brand.leaf),
                    minimumSize: const Size.fromHeight(46)),
              ),
            ),
            if (days.any((d) => store.dayHasPlan(_key(d))))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: TextButton.icon(
                  onPressed: () => _copyWeekToNext(days),
                  icon: const Icon(Icons.copy_all, size: 18),
                  label: const Text('Copy this week to next week'),
                  style: TextButton.styleFrom(foregroundColor: Brand.leaf),
                ),
              ),
          ],
        ),
      ),
    ]);
  }

  Widget _dayCard(DateTime d) {
    final key = _key(d);
    final has = store.dayHasPlan(key);
    final today = _isToday(d);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      decoration: BoxDecoration(
          color: Brand.wash,
          borderRadius: BorderRadius.circular(14),
          border: today ? Border.all(color: Brand.leaf, width: 1.5) : null),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 2),
          child: Row(children: [
            Text('${_wd[d.weekday - 1]}  ·  ${d.month}/${d.day}',
                style: TextStyle(
                    fontFamily: Brand.displayFace,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: today ? Brand.leaf : Brand.ink)),
            if (today) ...[
              const SizedBox(width: 8),
              Text('TODAY',
                  style: TextStyle(
                      fontSize: 9,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w700,
                      color: Brand.leaf)),
            ],
            const Spacer(),
            if (has)
              IconButton(
                icon: Icon(Icons.add_shopping_cart, size: 18, color: Brand.leaf),
                tooltip: 'Add this day to shopping',
                visualDensity: VisualDensity.compact,
                onPressed: () => _addDayToShopping(d),
              ),
          ]),
        ),
        for (final slot in Store.mealSlots)
          if (store.planFor(key, slot).isNotEmpty) _slotRow(key, slot),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
          child: TextButton.icon(
            onPressed: () => _addMeal(d),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add a meal'),
            style: TextButton.styleFrom(foregroundColor: Brand.leaf),
          ),
        ),
      ]),
    );
  }

  Widget _slotRow(String key, String slot) {
    final recipes = store
        .planFor(key, slot)
        .map((id) => Repo.I.byId(id))
        .whereType<Recipe>()
        .toList();
    final attendees = store
        .attendeesFor(key, slot)
        .map(store.personById)
        .whereType<Person>()
        .toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
        child: Text(slot.toUpperCase(),
            style: TextStyle(
                fontSize: 10.5,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
                color: Brand.muted)),
      ),
      for (final r in recipes) ...[
        ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          leading: RecipeThumb(r, size: 38),
          title: Text(r.name.isEmpty ? 'Untitled' : r.name,
              style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 15)),
          trailing: IconButton(
            icon: Icon(Icons.close, size: 18, color: Brand.muted),
            visualDensity: VisualDensity.compact,
            onPressed: () => store.removeFromPlan(key, slot, r.id),
          ),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => RecipeScreen.single(r))),
        ),
        ..._conflictWarnings(r, attendees),
      ],
      if (store.people.isNotEmpty) _whoRow(key, slot, recipes.length, attendees),
    ]);
  }

  /// Per-recipe dietary clash lines against the meal's attendees.
  List<Widget> _conflictWarnings(Recipe r, List<Person> attendees) {
    final lines = <Widget>[];
    for (final p in attendees) {
      final reasons = store.personConflicts(r, p);
      if (reasons.isEmpty) continue;
      lines.add(Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
        child: Row(children: [
          Icon(Icons.warning_amber_rounded, size: 15, color: Brand.chili),
          const SizedBox(width: 6),
          Expanded(
            child: Text('${p.name}: ${reasons.join(', ')}',
                style: TextStyle(color: Brand.chili, fontSize: 12)),
          ),
        ]),
      ));
    }
    return lines;
  }

  Widget _whoRow(
      String key, String slot, int recipeCount, List<Person> attendees) {
    return InkWell(
      onTap: () => _pickAttendees(key, slot),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
        child: Row(children: [
          Icon(Icons.group_outlined, size: 16, color: Brand.muted),
          const SizedBox(width: 8),
          if (attendees.isEmpty)
            Text('Who\'s eating?',
                style: TextStyle(
                    color: Brand.leaf,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600))
          else ...[
            for (final p in attendees)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: PersonAvatar(p, size: 24),
              ),
            const SizedBox(width: 4),
            Text('${attendees.length} eating',
                style: TextStyle(color: Brand.muted, fontSize: 11.5)),
          ],
        ]),
      ),
    );
  }

  Future<void> _pickAttendees(String key, String slot) async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Brand.paper,
      builder: (ctx) => SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (ctx, _) => Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Row(children: [
                Expanded(
                  child: Text('Who\'s eating this $slot?',
                      style: TextStyle(
                          fontFamily: Brand.displayFace,
                          fontSize: 18,
                          color: Brand.ink)),
                ),
                if (store.people.length > 1)
                  TextButton(
                    onPressed: () {
                      final allIn = store.people.every(
                          (p) => store.attendeesFor(key, slot).contains(p.id));
                      for (final p in store.people) {
                        final has =
                            store.attendeesFor(key, slot).contains(p.id);
                        if (allIn == has) store.toggleAttendee(key, slot, p.id);
                      }
                    },
                    style: TextButton.styleFrom(foregroundColor: Brand.leaf),
                    child: Text(
                        store.people.every((p) =>
                                store.attendeesFor(key, slot).contains(p.id))
                            ? 'Clear'
                            : 'Everyone'),
                  ),
              ]),
            ),
            for (final p in store.people)
              CheckboxListTile(
                value: store.attendeesFor(key, slot).contains(p.id),
                activeColor: Brand.leaf,
                controlAffinity: ListTileControlAffinity.leading,
                secondary: PersonAvatar(p, size: 36),
                title: Text(p.name, style: const TextStyle(fontFamily: Brand.displayFace)),
                onChanged: (_) => store.toggleAttendee(key, slot, p.id),
              ),
            ListTile(
              leading: Icon(Icons.group_add_outlined, color: Brand.leaf),
              title: Text('Manage household',
                  style: TextStyle(color: Brand.leaf)),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const PeopleScreen()));
              },
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  Future<void> _addMeal(DateTime d) async {
    HapticFeedback.selectionClick();
    final slot = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Brand.paper,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('${_wd[d.weekday - 1]} ${d.month}/${d.day} — which meal?',
                style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 17)),
          ),
          for (final s in Store.mealSlots)
            ListTile(title: Text(s), onTap: () => Navigator.pop(ctx, s)),
        ]),
      ),
    );
    if (slot == null || !mounted) return;
    final r = await RecipePicker.show(context, title: 'Add to $slot');
    if (r == null || !mounted) return;
    final weeks = await _askRepeat(slot);
    if (weeks == null) return;
    for (var w = 0; w < weeks; w++) {
      store.addToPlan(_key(d.add(Duration(days: 7 * w))), slot, r.id);
    }
    if (weeks > 1 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Added to $slot for $weeks weeks')));
    }
  }

  /// How many weeks to repeat a meal. Returns 1 for just-this-day, null if
  /// dismissed.
  Future<int?> _askRepeat(String slot) => showModalBottomSheet<int>(
        context: context,
        backgroundColor: Brand.paper,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final opt in const [
              (1, 'Just this day'),
              (4, 'Repeat weekly · 4 weeks'),
              (8, 'Repeat weekly · 8 weeks'),
              (12, 'Repeat weekly · 12 weeks'),
            ])
              ListTile(
                leading: Icon(opt.$1 == 1 ? Icons.today : Icons.repeat,
                    color: Brand.leaf),
                title: Text(opt.$2),
                onTap: () => Navigator.pop(ctx, opt.$1),
              ),
          ]),
        ),
      );

  void _copyWeekToNext(List<DateTime> days) {
    HapticFeedback.selectionClick();
    var n = 0;
    for (final d in days) {
      final destKey = _key(d.add(const Duration(days: 7)));
      for (final slot in Store.mealSlots) {
        for (final id in store.planFor(_key(d), slot)) {
          final already = store.planFor(destKey, slot).contains(id);
          store.addToPlan(destKey, slot, id);
          if (!already) n++;
        }
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(n > 0
            ? 'Copied $n ${n == 1 ? "meal" : "meals"} to next week'
            : 'Nothing planned this week to copy')));
  }

  void _addDayToShopping(DateTime d) {
    HapticFeedback.selectionClick();
    final n = _shopDay(d);
    _shopSnack(n, '${_wd[d.weekday - 1]} ${d.month}/${d.day}');
  }

  void _addWeekToShopping(List<DateTime> days) {
    HapticFeedback.selectionClick();
    var n = 0;
    for (final d in days) {
      n += _shopDay(d);
    }
    _shopSnack(n, 'this week');
  }

  /// Add a day's meals to the shopping list, scaling each recipe to the number
  /// of people eating that meal (falls back to the recipe's own servings).
  int _shopDay(DateTime d) {
    final key = _key(d);
    var n = 0;
    for (final slot in Store.mealSlots) {
      final heads = store.headcountFor(key, slot);
      for (final id in store.planFor(key, slot)) {
        final r = Repo.I.byId(id);
        if (r == null) continue;
        final factor = (heads > 0 && r.serves != null && r.serves! > 0)
            ? heads / r.serves!
            : 1.0;
        n += store.addShopping(
            r.groups.expand((g) => g.items).map((i) => scaleIngredient(i.text, factor)),
            from: r.name);
      }
    }
    return n;
  }

  void _shopSnack(int n, String label) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(n > 0
            ? 'Added $n items from $label to shopping'
            : 'Nothing new to add from $label')));
  }
}

// ------------------------------------------------------------ shopping list

class _Shopping extends StatelessWidget {
  const _Shopping();

  @override
  Widget build(BuildContext context) {
    final aisles = store.shoppingByAisle;
    return Column(children: [
      _ManualAdd(),
      if (store.shopping.isEmpty)
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'Your shopping list is empty.\nAdd items above, plan meals, or '
                'tap "Add all" on a recipe.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Brand.muted, height: 1.5),
              ),
            ),
          ),
        )
      else
        Expanded(
          child: ListView(
            children: [
              for (final entry in aisles.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
                  child: Text(entry.key.toUpperCase(),
                      style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w700,
                          color: Brand.leaf)),
                ),
                for (final it in entry.value)
                  Dismissible(
                    key: ValueKey(identityHashCode(it)),
                    direction: DismissDirection.endToStart,
                    background: Container(
                        color: Brand.chili,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: const Icon(Icons.delete, color: Colors.white)),
                    onDismissed: (_) => store.removeShopping(it),
                    child: CheckboxListTile(
                      value: it.checked,
                      dense: true,
                      activeColor: Brand.leaf,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(it.text,
                          style: TextStyle(
                              decoration: it.checked
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: it.checked ? Brand.muted : Brand.ink)),
                      subtitle: it.from == null
                          ? null
                          : Text(it.from!,
                              style:
                                  TextStyle(fontSize: 11, color: Brand.muted)),
                      onChanged: (_) => store.toggleShopping(it),
                    ),
                  ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
      if (store.shopping.isNotEmpty) _footer(context),
    ]);
  }

  Widget _footer(BuildContext context) {
    final toBuy = store.shopping.where((e) => !e.checked).length;
    return SafeArea(
      child: Container(
        decoration:
            BoxDecoration(border: Border(top: BorderSide(color: Brand.rule))),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('$toBuy to buy', style: TextStyle(color: Brand.muted)),
          Row(children: [
            TextButton.icon(
              onPressed: store.clearCheckedShopping,
              icon: const Icon(Icons.remove_done, size: 18),
              label: const Text('Clear checked'),
              style: TextButton.styleFrom(foregroundColor: Brand.leaf),
            ),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'all') store.clearAllShopping();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'all', child: Text('Clear entire list')),
              ],
            ),
          ]),
        ]),
      ),
    );
  }
}

class _ManualAdd extends StatefulWidget {
  @override
  State<_ManualAdd> createState() => _ManualAddState();
}

class _ManualAddState extends State<_ManualAdd> {
  final _ctrl = TextEditingController();

  void _add() {
    final t = _ctrl.text.trim();
    if (t.isEmpty) return;
    store.addShopping([t]);
    _ctrl.clear();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: _ctrl,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _add(),
            decoration: InputDecoration(
              hintText: 'Add an item…',
              isDense: true,
              filled: true,
              fillColor: Brand.wash,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none),
            ),
          ),
        ),
        IconButton(
          icon: Icon(Icons.add_circle, color: Brand.leaf),
          onPressed: _add,
        ),
      ]),
    );
  }
}
