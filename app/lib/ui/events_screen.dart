import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../brand.dart';
import '../entitlement.dart';
import '../export_service.dart';
import '../format.dart';
import '../models.dart';
import '../store.dart';
import 'bookings_screen.dart';
import 'menus_screen.dart';
import 'pro_sheet.dart';
import 'recipe_picker.dart';
import 'recipe_screen.dart';
import 'widgets.dart';

/// Delegates to the shared formatter so negatives read "-$350", not "$-350".
String _money(double v) => money(v);
String _num(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// The Catering tab. Catering is Soufflé's Pro core, so a free user sees a
/// locked upsell in its place; a Pro user gets the real thing. Wrapped in a
/// store listener so it flips the instant Pro is granted, with no restart.
class CateringTab extends StatelessWidget {
  const CateringTab({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (_, _) => locked(Feature.catering)
            ? const ProLockScreen(
                feature: Feature.catering,
                title: 'Catering',
                headline: 'Run your catering business.',
                bullets: [
                  'Events with menus scaled to the guest count',
                  'Clients, diets and allergy records',
                  'Proposals, invoices and run sheets as PDFs',
                  'Costs, overhead and the pricing math',
                ],
              )
            : const EventsScreen(),
      );
}

/// Catering — the user's events / banquets / big jobs.
class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: const Text('Catering',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 24)),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'Booking calendar',
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BookingsScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.menu_book_outlined),
            tooltip: 'Menus',
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const MenusScreen())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.leafFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New event'),
        onPressed: () async {
          final e = store.newEvent();
          final ok = await showEventEdit(context, e, isNew: true);
          if (ok == true && context.mounted) {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => EventDetailScreen(e.id)));
          }
        },
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.events.isEmpty) return _empty();
          return ListView(
            padding: const EdgeInsets.only(bottom: 96, top: 4),
            children: [
              for (final e in store.eventsByDate) _tile(context, e),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, CateringEvent e) => ListTile(
        leading: CircleAvatar(
            radius: 26,
            backgroundColor: Brand.gold.withValues(alpha: 0.2),
            child: Icon(Icons.celebration_outlined, color: Brand.wordGold)),
        title: Text(e.name.isEmpty ? 'Untitled event' : e.name,
            style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 17)),
        subtitle: Text(
            [
              if (e.date.isNotEmpty) prettyDate(e.date),
              '${e.guests} guests',
              '${e.dishes.length} ${e.dishes.length == 1 ? "dish" : "dishes"}'
            ].join(' · '),
            style: TextStyle(color: Brand.muted, fontSize: 12.5)),
        trailing: Icon(Icons.chevron_right, color: Brand.muted),
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => EventDetailScreen(e.id))),
      );

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.celebration_outlined, size: 54, color: Brand.muted),
            const SizedBox(height: 14),
            Text('No events yet',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
            const SizedBox(height: 8),
            Text(
              'Plan a wedding, a party, or a catering job. Build a menu from '
              'your recipes, scale it to the guest count, and get one shopping '
              'list for the whole event.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
          ]),
        ),
      );
}

// ------------------------------------------------------------ event detail

class EventDetailScreen extends StatelessWidget {
  final String eventId;
  const EventDetailScreen(this.eventId, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final e = store.eventById(eventId);
        if (e == null) return const Scaffold();
        return Scaffold(
          appBar: AppBar(
            title: Text(e.name.isEmpty ? 'Event' : e.name,
                style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 20)),
            actions: [_menu(context, e)],
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: Brand.leafFill,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.restaurant_menu),
            label: const Text('Add dish'),
            onPressed: () => _addDish(context, e),
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              _summary(context, e),
              _menuSection(context, e),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => EventShoppingScreen(eventId))),
                  icon: const Icon(Icons.shopping_cart_outlined, size: 18),
                  label: const Text('Shopping list for the whole event'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: Brand.leaf,
                      side: BorderSide(color: Brand.leaf),
                      minimumSize: const Size.fromHeight(48)),
                ),
              ),
              _costsSection(context, e),
              _paymentsSection(context, e),
              _rentalsSection(context, e),
              _staffSection(context, e),
              _allergyBanner(e),
              _dietarySection(context, e),
              _tasksSection(context, e),
              if (e.notes.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: SectionLabel('Notes'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(e.notes,
                      style: TextStyle(color: Brand.inkQuiet, height: 1.5)),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  // ---- payments & balance ----
  Widget _paymentsSection(BuildContext context, CateringEvent e) {
    if (e.revenue == 0) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 2),
        child: Row(children: [
          const SectionLabel('Payments'),
          const Spacer(),
          if (e.payments.isEmpty && e.balanceDue > 0)
            TextButton(
              onPressed: () async {
                final yes = await confirmDestructive(context,
                    title: 'Record a deposit payment?',
                    message: 'This logs ${money(e.revenue / 2)} as ALREADY '
                        'RECEIVED and it will appear as a payment on the '
                        'invoice. Only do this once the client has paid.',
                    confirmLabel: 'Record payment');
                if (!yes) return;
                e.payments.add(EventPayment(
                    label: 'Deposit (50%)', amount: e.revenue / 2));
                store.saveEvent(e);
              },
              style: TextButton.styleFrom(foregroundColor: Brand.leaf),
              child: const Text('Record 50% deposit'),
            ),
          TextButton.icon(
            onPressed: () => _addPayment(context, e),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Add'),
            style: TextButton.styleFrom(foregroundColor: Brand.leaf),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: Brand.wash, borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            _payLine('Invoiced', e.revenue, Brand.inkQuiet),
            for (final p in e.payments)
              Dismissible(
                key: ValueKey(identityHashCode(p)),
                direction: DismissDirection.endToStart,
                background: Container(
                    alignment: Alignment.centerRight,
                    child: Icon(Icons.delete, color: Brand.chili, size: 18)),
                onDismissed: (_) {
                  e.payments.remove(p);
                  store.saveEvent(e);
                },
                child: _payLine(
                    p.label.isEmpty ? 'Payment' : p.label, -p.amount,
                    Brand.leaf),
              ),
            Divider(color: Brand.rule, height: 16),
            _payLine('Balance due', e.balanceDue, Brand.ink, bold: true),
          ]),
        ),
      ),
    ]);
  }

  Widget _payLine(String label, double value, Color color, {bool bold = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label,
              style: TextStyle(
                  color: color,
                  fontSize: bold ? 15 : 14,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
          Text(_money(value),
              style: TextStyle(
                  fontFamily: Brand.displayFace,
                  fontSize: bold ? 17 : 15,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  color: color)),
        ]),
      );

  Future<void> _addPayment(BuildContext context, CateringEvent e) async {
    final label = TextEditingController();
    final amount = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Brand.paper,
        title: const Text('Record a payment',
            style: TextStyle(fontFamily: Brand.displayFace)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: label,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration:
                  const InputDecoration(labelText: 'Label (e.g. Deposit)')),
          const SizedBox(height: 8),
          TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
              ],
              decoration: const InputDecoration(labelText: 'Amount (\$)')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: Brand.muted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
            onPressed: () {
              final a = double.tryParse(amount.text.trim()) ?? 0;
              if (a <= 0) return;
              e.payments.add(EventPayment(
                  label: label.text.trim().isEmpty
                      ? 'Payment'
                      : label.text.trim(),
                  amount: a));
              store.saveEvent(e);
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // ---- rentals & equipment ----
  Widget _rentalsSection(BuildContext context, CateringEvent e) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 2),
        child: Row(children: [
          const SectionLabel('Rentals & equipment'),
          const Spacer(),
          TextButton.icon(
            onPressed: () => _suggestRentals(context, e),
            icon: const Icon(Icons.auto_awesome, size: 15),
            label: const Text('Suggest'),
            style: TextButton.styleFrom(foregroundColor: Brand.leaf),
          ),
          TextButton.icon(
            onPressed: () => _editRental(context, e, null),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Add'),
            style: TextButton.styleFrom(foregroundColor: Brand.leaf),
          ),
        ]),
      ),
      if (e.rentals.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('Tables, chairs, linens, chafing dishes, glassware…',
              style: TextStyle(color: Brand.muted, fontSize: 12.5, height: 1.4)),
        )
      else
        for (final r in e.rentals)
          ListTile(
            dense: true,
            title: Text('${r.qty} × ${r.name}',
                style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 15)),
            subtitle: r.unitCost > 0
                ? Text('${_money(r.unitCost)} each', style: TextStyle(color: Brand.muted, fontSize: 12))
                : null,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (r.cost > 0)
                Text(_money(r.cost),
                    style: TextStyle(color: Brand.ink, fontSize: 14)),
              IconButton(
                icon: Icon(Icons.close, size: 18, color: Brand.muted),
                onPressed: () {
                  e.rentals.remove(r);
                  store.saveEvent(e);
                },
              ),
            ]),
            onTap: () => _editRental(context, e, r),
          ),
    ]);
  }

  Future<void> _editRental(
      BuildContext context, CateringEvent e, EventRental? existing) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final qty = TextEditingController(text: '${existing?.qty ?? 1}');
    final cost = TextEditingController(
        text: (existing?.unitCost ?? 0) == 0 ? '' : '${existing!.unitCost}');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Brand.paper,
        title: Text(existing == null ? 'Add rental item' : 'Edit item',
            style: const TextStyle(fontFamily: Brand.displayFace)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Item')),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                  controller: qty,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Qty')),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                  controller: cost,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                  ],
                  decoration: const InputDecoration(labelText: 'Cost each')),
            ),
          ]),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: Brand.muted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
            onPressed: () {
              final n = name.text.trim();
              if (n.isEmpty) return;
              final item = existing ?? EventRental(name: n);
              item.name = n;
              item.qty = int.tryParse(qty.text.trim()) ?? 1;
              item.unitCost = double.tryParse(cost.text.trim()) ?? 0;
              if (existing == null) e.rentals.add(item);
              store.saveEvent(e);
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  /// Add standard place-settings & equipment scaled to the guest count
  /// (skips items already on the list).
  void _suggestRentals(BuildContext context, CateringEvent e) {
    final g = e.guests;
    final tables = (g / 8).ceil();
    final hotDishes = e.dishes
        .where((d) => d.course == 'Main' || d.course == 'Side')
        .length;
    final suggestions = <({String name, int qty})>[
      (name: 'Round tables (seat 8)', qty: tables),
      (name: 'Chairs', qty: g),
      (name: 'Tablecloths', qty: tables),
      (name: 'Dinner plates', qty: g),
      (name: 'Forks', qty: g),
      (name: 'Knives', qty: g),
      (name: 'Water glasses', qty: g),
      (name: 'Napkins', qty: g),
      if (hotDishes > 0) (name: 'Chafing dishes', qty: hotDishes),
      if (hotDishes > 0) (name: 'Serving spoons', qty: hotDishes),
    ];
    var added = 0;
    for (final s in suggestions) {
      if (s.qty <= 0) continue;
      if (e.rentals.any((r) => r.name.toLowerCase() == s.name.toLowerCase())) {
        continue;
      }
      e.rentals.add(EventRental(name: s.name, qty: s.qty));
      added++;
    }
    if (added > 0) store.saveEvent(e);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(added > 0
            ? 'Added $added standard items for $g guests — fill in costs'
            : 'Standard items already added')));
  }

  // ---- staff / labor ----
  Widget _staffSection(BuildContext context, CateringEvent e) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 2),
        child: Row(children: [
          const SectionLabel('Staff & labor'),
          const Spacer(),
          TextButton.icon(
            onPressed: () => _editStaff(context, e, null),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Add staff'),
            style: TextButton.styleFrom(foregroundColor: Brand.leaf),
          ),
        ]),
      ),
      if (e.staff.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('Servers, chefs, bartenders — count × hours × rate.',
              style: TextStyle(color: Brand.muted, fontSize: 12.5, height: 1.4)),
        )
      else
        for (final s in e.staff)
          ListTile(
            dense: true,
            title: Text('${s.count} × ${s.role}',
                style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 15)),
            subtitle: Text('${_num(s.hours)}h @ ${_money(s.hourlyRate)}/h',
                style: TextStyle(color: Brand.muted, fontSize: 12)),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (s.cost > 0)
                Text(_money(s.cost),
                    style: TextStyle(color: Brand.ink, fontSize: 14)),
              IconButton(
                icon: Icon(Icons.close, size: 18, color: Brand.muted),
                onPressed: () {
                  e.staff.remove(s);
                  store.saveEvent(e);
                },
              ),
            ]),
            onTap: () => _editStaff(context, e, s),
          ),
    ]);
  }

  Future<void> _editStaff(
      BuildContext context, CateringEvent e, EventStaff? existing) async {
    final role = TextEditingController(text: existing?.role ?? '');
    final count = TextEditingController(text: '${existing?.count ?? 1}');
    final hours = TextEditingController(
        text: (existing?.hours ?? 0) == 0 ? '' : '${existing!.hours}');
    final rate = TextEditingController(
        text: (existing?.hourlyRate ?? 0) == 0 ? '' : '${existing!.hourlyRate}');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Brand.paper,
        title: Text(existing == null ? 'Add staff' : 'Edit staff',
            style: const TextStyle(fontFamily: Brand.displayFace)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: role,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Role (e.g. Server)')),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                  controller: count,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'How many')),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                  controller: hours,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                  ],
                  decoration: const InputDecoration(labelText: 'Hours')),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                  controller: rate,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                  ],
                  decoration: const InputDecoration(labelText: '\$/h')),
            ),
          ]),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: Brand.muted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
            onPressed: () {
              final r = role.text.trim();
              if (r.isEmpty) return;
              final item = existing ?? EventStaff(role: r);
              item.role = r;
              item.count = int.tryParse(count.text.trim()) ?? 1;
              item.hours = double.tryParse(hours.text.trim()) ?? 0;
              item.hourlyRate = double.tryParse(rate.text.trim()) ?? 0;
              if (existing == null) e.staff.add(item);
              store.saveEvent(e);
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // ---- dietary headcounts ----
  /// A linked client's allergies, front and centre. These used to live only on
  /// the client profile — the kitchen never saw them.
  Widget _allergyBanner(CateringEvent e) {
    if (e.clientId.isEmpty) return const SizedBox.shrink();
    final c = store.clientById(e.clientId);
    if (c == null || c.allergies.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Brand.chili.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Brand.chili.withValues(alpha: 0.45)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.warning_amber_rounded, color: Brand.chili, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ALLERGIES — ${c.name}',
                style: TextStyle(
                    color: Brand.chili,
                    fontSize: 11,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(c.allergies.join(' · '),
                style: TextStyle(
                    color: Brand.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }

  Widget _dietarySection(BuildContext context, CateringEvent e) {
    const diets = ['Vegetarian', 'Vegan', 'Gluten-free', 'Dairy-free', 'Nut-free'];
    final active = diets.where((d) => (e.dietaryCounts[d] ?? 0) > 0).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 2),
        child: Row(children: [
          const SectionLabel('Dietary needs'),
          const Spacer(),
          TextButton.icon(
            onPressed: () => _editDietary(context, e),
            icon: const Icon(Icons.tune, size: 16),
            label: const Text('Set counts'),
            style: TextButton.styleFrom(foregroundColor: Brand.leaf),
          ),
        ]),
      ),
      if (active.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('No special diets logged. Tap "Set counts" to note how '
              'many guests need each.',
              style: TextStyle(color: Brand.muted, fontSize: 12.5, height: 1.4)),
        )
      else
        for (final d in active) _dietRow(e, d),
    ]);
  }

  Widget _dietRow(CateringEvent e, String diet) {
    final count = e.dietaryCounts[diet] ?? 0;
    final suitable = e.dishes
        .map((x) => store.byId(x.recipeId))
        .whereType<Recipe>()
        .where((r) => store.recipeSuitsDiet(r, diet))
        .length;
    final ok = suitable > 0 || e.dishes.isEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(children: [
        Icon(ok ? Icons.check_circle_outline : Icons.warning_amber_rounded,
            size: 18, color: ok ? Brand.leaf : Brand.chili),
        const SizedBox(width: 10),
        Expanded(
          child: Text('$count $diet',
              style: TextStyle(fontFamily: Brand.displayFace, color: Brand.ink)),
        ),
        Text(
            e.dishes.isEmpty
                ? 'add dishes'
                : '$suitable ${suitable == 1 ? "dish" : "dishes"} suit',
            style: TextStyle(
                color: ok ? Brand.muted : Brand.chili, fontSize: 12.5)),
      ]),
    );
  }

  void _editDietary(BuildContext context, CateringEvent e) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Brand.paper,
      isScrollControlled: true,
      builder: (_) => _DietarySheet(event: e),
    );
  }

  // ---- timeline & prep (tasks grouped by phase) ----
  Widget _tasksSection(BuildContext context, CateringEvent e) {
    // phase -> tasks, in phase order; anything else under "Other".
    final byPhase = <String, List<EventTask>>{};
    for (final t in e.tasks) {
      final key = CateringEvent.taskPhases.contains(t.when) ? t.when : 'Other';
      byPhase.putIfAbsent(key, () => []).add(t);
    }
    final order = [...CateringEvent.taskPhases, 'Other'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 2),
        child: Row(children: [
          const SectionLabel('Timeline & prep'),
          const Spacer(),
          TextButton.icon(
            onPressed: () => _addTask(context, e),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Add task'),
            style: TextButton.styleFrom(foregroundColor: Brand.leaf),
          ),
        ]),
      ),
      if (e.tasks.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('Build your run sheet — order the cake, hire staff, shop, '
              'cook ahead, plate, serve…',
              style: TextStyle(color: Brand.muted, fontSize: 12.5, height: 1.4)),
        )
      else
        for (final phase in order)
          if (byPhase[phase] != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(phase.toUpperCase(),
                  style: TextStyle(
                      fontSize: 10.5,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w700,
                      color: Brand.muted)),
            ),
            for (final t in byPhase[phase]!)
              CheckboxListTile(
                value: t.done,
                dense: true,
                activeColor: Brand.leaf,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(t.text,
                    style: TextStyle(
                        decoration: t.done ? TextDecoration.lineThrough : null,
                        color: t.done ? Brand.muted : Brand.ink)),
                secondary: IconButton(
                  icon: Icon(Icons.close, size: 18, color: Brand.muted),
                  onPressed: () {
                    e.tasks.remove(t);
                    store.saveEvent(e);
                  },
                ),
                onChanged: (v) {
                  t.done = v ?? false;
                  store.saveEvent(e);
                },
              ),
          ],
    ]);
  }

  Future<void> _addTask(BuildContext context, CateringEvent e) async {
    final ctrl = TextEditingController();
    var phase = CateringEvent.taskPhases.first;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: Brand.paper,
          title:
              const Text('New task', style: TextStyle(fontFamily: Brand.displayFace)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'e.g. Order the cake'),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('WHEN',
                  style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w700,
                      color: Brand.leaf)),
            ),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final p in CateringEvent.taskPhases)
                ChoiceChip(
                  label: Text(p, style: const TextStyle(fontSize: 12)),
                  selected: phase == p,
                  showCheckmark: false,
                  backgroundColor: Brand.wash,
                  selectedColor: Brand.leaf,
                  labelStyle: TextStyle(
                      color: phase == p ? Colors.white : Brand.ink),
                  onSelected: (_) => setLocal(() => phase = p),
                ),
            ]),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('Cancel', style: TextStyle(color: Brand.muted))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
              onPressed: () {
                final t = ctrl.text.trim();
                if (t.isNotEmpty) {
                  e.tasks.add(EventTask(text: t, when: phase));
                  store.saveEvent(e);
                }
                Navigator.pop(ctx);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menu(BuildContext context, CateringEvent e) =>
      PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert),
        onSelected: (v) async {
          switch (v) {
            case 'edit':
              await showEventEdit(context, e);
            case 'addbook':
              await _addBookToMenu(context, e);
            case 'duplicate':
              final id = store.duplicateEvent(e.id);
              if (id != null && context.mounted) {
                Navigator.of(context).pushReplacement(MaterialPageRoute(
                    builder: (_) => EventDetailScreen(id)));
              }
            case 'proposal':
              await _export(context, () => exportEventProposal(e),
                  'Building proposal…');
            case 'invoice':
              await _export(
                  context, () => exportEventInvoice(e), 'Building invoice…');
            case 'runsheet':
              await _export(
                  context, () => exportEventRunSheet(e), 'Building run sheet…');
            case 'shopping':
              await _export(
                  context, () => exportEventShopping(e), 'Building list…');
            case 'delete':
              final yes = await confirmDestructive(context,
                  title: 'Delete this event?',
                  message: "Everything on this event — menu, staff, rentals, "
                      "payments and prep list — will be deleted. "
                      "This can't be undone.",
                  confirmLabel: 'Delete event');
              if (!yes) return;
              store.deleteEvent(e.id);
              if (context.mounted) Navigator.of(context).pop();
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Edit details')),
          PopupMenuItem(
              value: 'addbook', child: Text('Add a recipe book to menu')),
          PopupMenuItem(
              value: 'duplicate', child: Text('Duplicate as template')),
          PopupMenuItem(value: 'proposal', child: Text('Export proposal (PDF)')),
          PopupMenuItem(value: 'invoice', child: Text('Export invoice (PDF)')),
          PopupMenuItem(
              value: 'runsheet', child: Text('Export run sheet (PDF)')),
          PopupMenuItem(
              value: 'shopping', child: Text('Export shopping list (PDF)')),
          PopupMenuItem(value: 'delete', child: Text('Delete event')),
        ],
      );

  Future<void> _export(
      BuildContext context, Future<void> Function() job, String busy) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(busy)));
    try {
      await job();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  Widget _summary(BuildContext context, CateringEvent e) {
    Widget stat(String v, String label) => Column(children: [
          Text(v,
              style: TextStyle(
                  fontFamily: Brand.displayFace,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Brand.ink)),
          Text(label, style: TextStyle(color: Brand.muted, fontSize: 11)),
        ]);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Brand.wash, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (e.date.isNotEmpty || e.client.isNotEmpty || e.venue.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
                [
                  if (e.date.isNotEmpty) prettyDate(e.date),
                  if (e.client.isNotEmpty) e.client,
                  if (e.venue.isNotEmpty) e.venue,
                ].join('  ·  '),
                style: TextStyle(color: Brand.inkQuiet, fontSize: 13)),
          ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          stat('${e.guests}', 'guests'),
          stat('${e.dishes.length}', 'dishes'),
          if (e.pricePerHead > 0) stat(_money(e.pricePerHead), 'per head'),
          if (e.pricePerHead > 0) stat(_money(e.revenue), 'revenue'),
        ]),
      ]),
    );
  }

  /// Costs & profit breakdown (food + rentals + labor).
  Widget _costsSection(BuildContext context, CateringEvent e) {
    if (!e.hasCosts && e.revenue == 0) return const SizedBox.shrink();
    Widget line(String label, double value, {bool bold = false, Color? color}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(label,
                style: TextStyle(
                    color: color ?? Brand.inkQuiet,
                    fontSize: bold ? 15 : 14,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
            Text(_money(value),
                style: TextStyle(
                    fontFamily: Brand.displayFace,
                    fontSize: bold ? 17 : 15,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                    color: color ?? Brand.ink)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Brand.wash, borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          Align(
              alignment: Alignment.centerLeft,
              child: Text('COSTS & PROFIT',
                  style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w700,
                      color: Brand.leaf))),
          const SizedBox(height: 6),
          if (e.revenue > 0) line('Revenue', e.revenue),
          if (e.foodCost > 0) line('Food', -e.foodCost),
          if (e.rentalsCost > 0) line('Rentals & equipment', -e.rentalsCost),
          if (e.laborCost > 0) line('Staff / labor', -e.laborCost),
          if (store.overheadPerCover > 0)
            line('Overhead (${e.guests} × ${_money(store.overheadPerCover)})',
                -(store.overheadPerCover * e.guests)),
          Divider(color: Brand.rule, height: 16),
          Builder(builder: (context) {
            final overheadAlloc = store.overheadPerCover * e.guests;
            final trueProfit = e.profit - overheadAlloc;
            return Column(children: [
              line('Profit', trueProfit,
                  bold: true,
                  color: trueProfit >= 0 ? Brand.leaf : Brand.chili),
              if (e.revenue > 0)
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                      '${(trueProfit / e.revenue * 100).round()}% margin'
                      '${store.overheadPerCover > 0 ? ' · after overhead' : ''}',
                      style: TextStyle(color: Brand.muted, fontSize: 12)),
                ),
            ]);
          }),
          if (e.foodCost > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _priceHelper(context, e),
                icon: const Icon(Icons.calculate_outlined, size: 16),
                label: const Text('Price from target food-cost %'),
                style: TextButton.styleFrom(
                    foregroundColor: Brand.leaf,
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact),
              ),
            ),
        ]),
      ),
    );
  }

  /// Suggest a price-per-head from a target food-cost % (food cost ÷ target%),
  /// and optionally set it as the event's price.
  Future<void> _priceHelper(BuildContext context, CateringEvent e) async {
    final g = e.guests < 1 ? 1 : e.guests;
    final foodPerHead = e.foodCost / g;
    final laborPerHead = e.laborCost / g;
    final rentalPerHead = e.rentalsCost / g;
    final overheadPerHead = store.overheadPerCover;
    final allIn =
        foodPerHead + laborPerHead + rentalPerHead + overheadPerHead;
    final pct = TextEditingController(text: '30');
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final target = (double.tryParse(pct.text.trim()) ?? 0) / 100;
          final byFood = target > 0 ? foodPerHead / target : 0.0;
          final margin = store.bizTargetProfitPct / 100;
          final costPlus = margin < 1 ? allIn / (1 - margin) : allIn;
          Widget bd(String label, double v) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(label,
                          style:
                              TextStyle(color: Brand.muted, fontSize: 12.5)),
                      Text(_money(v),
                          style: TextStyle(color: Brand.ink, fontSize: 12.5)),
                    ]),
              );
          Widget suggestion(String label, double v, VoidCallback onSet) =>
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: Brand.wash, borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label,
                              style: TextStyle(
                                  color: Brand.muted, fontSize: 11.5)),
                          Text('${_money(v)}/head',
                              style: TextStyle(
                                  fontFamily: Brand.displayFace,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: Brand.leaf)),
                        ]),
                  ),
                  TextButton(
                      onPressed: onSet,
                      style: TextButton.styleFrom(foregroundColor: Brand.leaf),
                      child: const Text('Set')),
                ]),
              );
          void set(double v) {
            e.pricePerHead = (v * 100).roundToDouble() / 100;
            store.saveEvent(e);
            Navigator.pop(ctx);
          }

          return AlertDialog(
            backgroundColor: Brand.paper,
            title: const Text('Price this event',
                style: TextStyle(fontFamily: Brand.displayFace)),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                bd('Food / head', foodPerHead),
                if (laborPerHead > 0) bd('Labor / head', laborPerHead),
                if (rentalPerHead > 0) bd('Rentals / head', rentalPerHead),
                if (overheadPerHead > 0) bd('Overhead / head', overheadPerHead),
                Divider(color: Brand.rule, height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('All-in cost / head',
                      style: TextStyle(
                          color: Brand.ink, fontWeight: FontWeight.w700)),
                  Text(_money(allIn),
                      style: TextStyle(
                          fontFamily: Brand.displayFace,
                          fontWeight: FontWeight.w700,
                          color: Brand.ink)),
                ]),
                const SizedBox(height: 10),
                TextField(
                  controller: pct,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                  ],
                  onChanged: (_) => setLocal(() {}),
                  decoration: const InputDecoration(
                      labelText: 'Target food-cost %', suffixText: '%'),
                ),
                suggestion('By food-cost % (food only)', byFood.toDouble(),
                    () => set(byFood.toDouble())),
                if (overheadPerHead > 0 || laborPerHead > 0)
                  suggestion(
                      'Cost-plus — all-in + ${store.bizTargetProfitPct.round()}% margin',
                      costPlus,
                      () => set(costPlus)),
              ]),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('Close', style: TextStyle(color: Brand.muted))),
            ],
          );
        },
      ),
    );
  }

  Widget _menuSection(BuildContext context, CateringEvent e) {
    if (e.dishes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
        child: Text(
          'No dishes yet. Tap "Add dish" to build the menu — each dish scales '
          'to your ${e.guests} guests automatically.',
          style: TextStyle(color: Brand.muted, height: 1.5),
        ),
      );
    }
    // Standard courses first (in canonical order), then any custom course
    // names (e.g. from an applied tasting menu), in first-appearance order.
    final courses = <String>[
      ...CateringEvent.courses.where((c) => e.dishesInCourse(c).isNotEmpty),
      ...{
        for (final d in e.dishes)
          if (!CateringEvent.courses.contains(d.course)) d.course
      },
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final course in courses)
        if (e.dishesInCourse(course).isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
            child: Text(course.toUpperCase(),
                style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w700,
                    color: Brand.leaf)),
          ),
          for (final d in e.dishesInCourse(course)) _dishRow(context, e, d),
        ],
    ]);
  }

  Widget _dishRow(BuildContext context, CateringEvent e, EventDish d) {
    final r = store.byId(d.recipeId);
    return ListTile(
      dense: true,
      leading: r == null ? null : RecipeThumb(r, size: 40),
      title: Text(r?.name.isEmpty ?? true ? 'Recipe removed' : r!.name,
          style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 15)),
      subtitle: Text('${d.servings} servings',
          style: TextStyle(color: Brand.muted, fontSize: 12)),
      onTap: r == null
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => RecipeScreen.single(r))),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          icon: Icon(Icons.tune, size: 18, color: Brand.leaf),
          tooltip: 'Servings',
          visualDensity: VisualDensity.compact,
          onPressed: () => _editServings(context, e, d),
        ),
        IconButton(
          icon: Icon(Icons.close, size: 18, color: Brand.muted),
          visualDensity: VisualDensity.compact,
          onPressed: () {
            e.dishes.remove(d);
            store.saveEvent(e);
          },
        ),
      ]),
    );
  }

  /// Bulk-add every recipe in a chosen recipe book to a course.
  Future<void> _addBookToMenu(BuildContext context, CateringEvent e) async {
    if (store.collections.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('No recipe books yet — make one in More → Recipe Books')));
      return;
    }
    final book = await showModalBottomSheet<Collection>(
      context: context,
      backgroundColor: Brand.paper,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Text('Add which book?',
                style: TextStyle(fontFamily: Brand.displayFace, fontSize: 17)),
          ),
          for (final c in store.collections)
            ListTile(
              leading: Icon(Icons.auto_stories_outlined, color: Brand.leaf),
              title: Text(c.name.isEmpty ? 'Untitled' : c.name),
              subtitle: Text('${c.recipeIds.length} recipes',
                  style: TextStyle(color: Brand.muted, fontSize: 12)),
              onTap: () => Navigator.pop(ctx, c),
            ),
        ]),
      ),
    );
    if (book == null || !context.mounted) return;
    final course = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Brand.paper,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Text('As which course?',
                style: TextStyle(fontFamily: Brand.displayFace, fontSize: 17)),
          ),
          for (final c in CateringEvent.courses)
            ListTile(title: Text(c), onTap: () => Navigator.pop(ctx, c)),
        ]),
      ),
    );
    if (course == null) return;
    final recipes = store.recipesInCollection(book.id);
    for (final r in recipes) {
      e.dishes.add(EventDish(
          recipeId: r.id,
          course: course,
          servings: e.guests,
          costPerServing: r.costPerServing));
    }
    store.saveEvent(e);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Added ${recipes.length} dishes from ${book.name}')));
    }
  }

  Future<void> _addDish(BuildContext context, CateringEvent e) async {
    final r = await RecipePicker.show(context, title: 'Add a dish');
    if (r == null || !context.mounted) return;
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
    e.dishes.add(EventDish(
        recipeId: r.id,
        course: course,
        servings: e.guests,
        costPerServing: r.costPerServing));
    store.saveEvent(e);
  }

  Future<void> _editServings(
      BuildContext context, CateringEvent e, EventDish d) async {
    final servings = TextEditingController(text: '${d.servings}');
    final cost = TextEditingController(
        text: d.costPerServing == 0 ? '' : d.costPerServing.toString());
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Brand.paper,
        title: const Text('Servings & cost',
            style: TextStyle(fontFamily: Brand.displayFace)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: servings,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Servings to make'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: cost,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
            ],
            decoration:
                const InputDecoration(labelText: 'Food cost per serving (\$)'),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: Brand.muted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
            onPressed: () {
              d.servings = int.tryParse(servings.text.trim()) ?? d.servings;
              d.costPerServing = double.tryParse(cost.text.trim()) ?? 0;
              store.saveEvent(e);
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ event shopping

class EventShoppingScreen extends StatefulWidget {
  final String eventId;
  const EventShoppingScreen(this.eventId, {super.key});
  @override
  State<EventShoppingScreen> createState() => _EventShoppingScreenState();
}

class _EventShoppingScreenState extends State<EventShoppingScreen> {
  /// Ticked-off lines for this shopping trip.
  final Set<String> _done = {};

  @override
  Widget build(BuildContext context) {
    final eventId = widget.eventId;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final e = store.eventById(eventId);
        if (e == null) return const Scaffold();
        final aisles = store.eventShoppingByAisle(e);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Event shopping',
                style: TextStyle(fontFamily: Brand.displayFace, fontSize: 20)),
            actions: [
              IconButton(
                icon: const Icon(Icons.ios_share),
                tooltip: 'Export PDF',
                onPressed: () => exportEventShopping(e),
              ),
            ],
          ),
          body: aisles.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text('Add dishes to the menu first.',
                        style: TextStyle(color: Brand.muted)),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Text(
                          'Everything for ${e.name.isEmpty ? "this event" : e.name} '
                          '(${e.guests} guests), by aisle.',
                          style: TextStyle(color: Brand.muted, height: 1.4)),
                    ),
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
                        CheckboxListTile(
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          activeColor: Brand.leaf,
                          value: _done.contains(it.text),
                          onChanged: (on) => setState(() => on == true
                              ? _done.add(it.text)
                              : _done.remove(it.text)),
                          title: Text(it.text,
                              style: TextStyle(color: Brand.ink, fontSize: 14.5)),
                          subtitle: Text(it.from,
                              style:
                                  TextStyle(color: Brand.muted, fontSize: 11)),
                        ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

// ------------------------------------------------------------ dietary sheet

class _DietarySheet extends StatefulWidget {
  final CateringEvent event;
  const _DietarySheet({required this.event});
  @override
  State<_DietarySheet> createState() => _DietarySheetState();
}

class _DietarySheetState extends State<_DietarySheet> {
  static const _diets = [
    'Vegetarian', 'Vegan', 'Gluten-free', 'Dairy-free', 'Nut-free'
  ];
  late final Map<String, TextEditingController> _ctrls = {
    for (final d in _diets)
      d: TextEditingController(
          text: (widget.event.dietaryCounts[d] ?? 0) == 0
              ? ''
              : '${widget.event.dietaryCounts[d]}')
  };

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    for (final d in _diets) {
      final n = int.tryParse(_ctrls[d]!.text.trim()) ?? 0;
      if (n > 0) {
        widget.event.dietaryCounts[d] = n;
      } else {
        widget.event.dietaryCounts.remove(d);
      }
    }
    store.saveEvent(widget.event);
    Navigator.pop(context);
  }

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
                Text('Guests by diet',
                    style: TextStyle(
                        fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
                const SizedBox(height: 12),
                for (final d in _diets)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(children: [
                      Expanded(child: Text(d)),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: _ctrls[d],
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly
                          ],
                          textAlign: TextAlign.center,
                          decoration: InputDecoration(
                            hintText: '0',
                            isDense: true,
                            filled: true,
                            fillColor: Brand.wash,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                    ]),
                  ),
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: Brand.leafFill,
                      minimumSize: const Size.fromHeight(48)),
                  onPressed: _save,
                  child: const Text('Save'),
                ),
              ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ edit sheet

/// Create/edit an event's details. Returns true if saved.
Future<bool?> showEventEdit(BuildContext context, CateringEvent e,
        {bool isNew = false}) =>
    showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Brand.paper,
      isScrollControlled: true,
      builder: (_) => _EventEditSheet(event: e, isNew: isNew),
    );

class _EventEditSheet extends StatefulWidget {
  final CateringEvent event;
  final bool isNew;
  const _EventEditSheet({required this.event, required this.isNew});
  @override
  State<_EventEditSheet> createState() => _EventEditSheetState();
}

class _EventEditSheetState extends State<_EventEditSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.event.name);
  late final TextEditingController _client =
      TextEditingController(text: widget.event.client);
  late final TextEditingController _venue =
      TextEditingController(text: widget.event.venue);
  late final TextEditingController _guests =
      TextEditingController(text: '${widget.event.guests}');
  late final TextEditingController _price = TextEditingController(
      text: widget.event.pricePerHead == 0
          ? ''
          : widget.event.pricePerHead.toString());
  late final TextEditingController _notes =
      TextEditingController(text: widget.event.notes);
  late String _date = widget.event.date;
  late String _depositDue = widget.event.depositDue;
  late String _clientId = widget.event.clientId;

  @override
  void dispose() {
    for (final c in [_name, _client, _venue, _guests, _price, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<String?> _pickIso(String current) async {
    final now = DateTime.now();
    final init = current.isNotEmpty ? (DateTime.tryParse(current) ?? now) : now;
    final picked = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return null;
    return '${picked.year}-${picked.month.toString().padLeft(2, '0')}'
        '-${picked.day.toString().padLeft(2, '0')}';
  }

  Future<void> _pickDate() async {
    final d = await _pickIso(_date);
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickDepositDue() async {
    final d = await _pickIso(_depositDue);
    if (d != null) setState(() => _depositDue = d);
  }

  Future<void> _pickClient() async {
    final chosen = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: Brand.paper,
      builder: (_) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(
            leading: Icon(Icons.person_off_outlined, color: Brand.muted),
            title: const Text('No linked client'),
            onTap: () => Navigator.pop(context, 'none'),
          ),
          const Divider(height: 1),
          for (final c in store.clientsSorted)
            ListTile(
              leading: CircleAvatar(
                radius: 18,
                backgroundColor: Brand.leafFill,
                child: Text(c.initial,
                    style: const TextStyle(
                        color: Colors.white, fontFamily: Brand.displayFace)),
              ),
              title: Text(c.name),
              subtitle: Text(c.kind, style: TextStyle(color: Brand.muted)),
              onTap: () => Navigator.pop(context, c),
            ),
        ]),
      ),
    );
    if (chosen == null) return;
    setState(() {
      if (chosen == 'none') {
        _clientId = '';
      } else if (chosen is Client) {
        _clientId = chosen.id;
        _client.text = chosen.name;
      }
    });
  }

  void _save() {
    final n = _name.text.trim();
    if (n.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Name the event first')));
      return;
    }
    final guests = int.tryParse(_guests.text.trim()) ?? 0;
    if (guests < 1) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Enter how many guests (at least 1)')));
      return;
    }
    widget.event
      ..name = n
      ..client = _client.text.trim()
      ..clientId = _clientId
      ..venue = _venue.text.trim()
      ..date = _date
      ..depositDue = _depositDue
      ..guests = guests
      ..pricePerHead = double.tryParse(_price.text.trim()) ?? 0
      ..notes = _notes.text.trim();
    store.saveEvent(widget.event);
    Navigator.pop(context, true);
  }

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
                Text(widget.isNew ? 'New event' : 'Event details',
                    style: TextStyle(
                        fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
                const SizedBox(height: 14),
                _field(_name, 'Event name (e.g. Chen–Lee Wedding)',
                    autofocus: widget.isNew),
                const SizedBox(height: 10),
                InkWell(
                  onTap: _pickDate,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                    decoration: BoxDecoration(
                        color: Brand.wash,
                        borderRadius: BorderRadius.circular(10)),
                    child: Row(children: [
                      Icon(Icons.event, size: 18, color: Brand.leaf),
                      const SizedBox(width: 10),
                      Text(_date.isEmpty ? 'Pick a date' : prettyDate(_date),
                          style: TextStyle(
                              color: _date.isEmpty ? Brand.muted : Brand.ink)),
                    ]),
                  ),
                ),
                const SizedBox(height: 10),
                // Link to a saved client profile (auto-fills the name; their
                // dietary needs surface on the booking).
                InkWell(
                  onTap: store.clients.isEmpty ? null : _pickClient,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 14),
                    decoration: BoxDecoration(
                        color: Brand.wash,
                        borderRadius: BorderRadius.circular(10)),
                    child: Row(children: [
                      Icon(Icons.badge_outlined, size: 18, color: Brand.leaf),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _clientId.isNotEmpty
                              ? (store.clientById(_clientId)?.name ??
                                  'Linked client')
                              : (store.clients.isEmpty
                                  ? 'No clients yet (add in More → Clients)'
                                  : 'Link a client (optional)'),
                          style: TextStyle(
                              color: _clientId.isNotEmpty
                                  ? Brand.ink
                                  : Brand.muted),
                        ),
                      ),
                      if (_clientId.isNotEmpty)
                        GestureDetector(
                          onTap: () => setState(() => _clientId = ''),
                          child: Icon(Icons.close, size: 18, color: Brand.muted),
                        )
                      else if (store.clients.isNotEmpty)
                        Icon(Icons.chevron_right, color: Brand.muted),
                    ]),
                  ),
                ),
                const SizedBox(height: 10),
                _field(_client, 'Client / contact name (optional)'),
                const SizedBox(height: 10),
                _field(_venue, 'Venue (optional)'),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                      child: _field(_guests, 'e.g. 100',
                          number: true, label: 'Guests')),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _field(_price, 'per person',
                          number: true, label: 'Price / head (\$)')),
                ]),
                const SizedBox(height: 10),
                // Deposit due date — surfaced in the booking calendar
                InkWell(
                  onTap: _pickDepositDue,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 14),
                    decoration: BoxDecoration(
                        color: Brand.wash,
                        borderRadius: BorderRadius.circular(10)),
                    child: Row(children: [
                      Icon(Icons.payments_outlined, size: 18, color: Brand.gold),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                            _depositDue.isEmpty
                                ? 'Deposit due (optional)'
                                : 'Deposit due $_depositDue',
                            style: TextStyle(
                                color: _depositDue.isEmpty
                                    ? Brand.muted
                                    : Brand.ink)),
                      ),
                      if (_depositDue.isNotEmpty)
                        GestureDetector(
                          onTap: () => setState(() => _depositDue = ''),
                          child: Icon(Icons.close, size: 18, color: Brand.muted),
                        ),
                    ]),
                  ),
                ),
                const SizedBox(height: 10),
                _field(_notes, 'Notes — dietary counts, timing, staff…',
                    lines: 3),
                const SizedBox(height: 18),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: Brand.leafFill,
                      minimumSize: const Size.fromHeight(50)),
                  onPressed: _save,
                  child: Text(widget.isNew ? 'Create event' : 'Save'),
                ),
              ]),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String hint,
          {int lines = 1,
          bool autofocus = false,
          bool number = false,
          String? label}) =>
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
          labelText: label,
          labelStyle: TextStyle(color: Brand.muted),
          floatingLabelStyle: TextStyle(color: Brand.leaf),
          isDense: true,
          filled: true,
          fillColor: Brand.wash,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none),
        ),
      );
}
