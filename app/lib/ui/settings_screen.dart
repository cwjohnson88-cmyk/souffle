import 'package:flutter/material.dart';
import '../brand.dart';
import '../export_service.dart';
import '../store.dart';
import 'bookings_screen.dart';
import 'business_screen.dart';
import 'clients_screen.dart';
import 'collections_screen.dart';
import 'converter_screen.dart';
import 'inventory_screen.dart';
import 'menus_screen.dart';
import 'pricebook_screen.dart';
import 'people_screen.dart';
import 'products_screen.dart';
import 'widgets.dart';

/// "More" tab — everything that isn't a primary destination: organizers
/// (books, household, kit), kitchen tools, backup/export, and app settings.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: const Text('More', style: TextStyle(fontFamily: 'Georgia', fontSize: 24)),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SectionLabel('Organize'),
            _tile(context, Icons.auto_stories_outlined, 'Recipe Books',
                'Group recipes into collections',
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const CollectionsScreen()))),
            _tile(context, Icons.groups_outlined, 'Household',
                'Who you cook for — diets & spice',
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const PeopleScreen()))),
            _tile(context, Icons.shopping_bag_outlined, 'My Kitchen Kit',
                'Products & links you love',
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const ProductsScreen()))),
            const SizedBox(height: 26),
            const SectionLabel('Catering & business'),
            _tile(context, Icons.badge_outlined, 'Clients',
                'Contacts, diets & booking history',
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const ClientsScreen()))),
            _tile(context, Icons.calendar_month_outlined, 'Booking calendar',
                'Every event by date, with deposit reminders',
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const BookingsScreen()))),
            _tile(context, Icons.calculate_outlined, 'Business & Overhead',
                'Costs, overhead & the pricing math',
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const BusinessScreen()))),
            _tile(context, Icons.menu_book_outlined, 'Menus',
                'Tasting, prix-fixe & seasonal menus',
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const MenusScreen()))),
            _tile(context, Icons.sell_outlined, 'Ingredient Price Book',
                'Track what you pay, keep costs current',
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const PriceBookScreen()))),
            _tile(context, Icons.inventory_2_outlined, 'Inventory & par levels',
                'On-hand stock with a reorder list',
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const InventoryScreen()))),
            const SizedBox(height: 26),
            const SectionLabel('Kitchen tools'),
            _tile(context, Icons.straighten, 'Unit converter',
                'Cups, grams, ounces, °F/°C, gas mark',
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const ConverterScreen()))),
            const SizedBox(height: 26),
            const SectionLabel('Backup & export'),
            _tile(context, Icons.picture_as_pdf_outlined, 'Export as PDF cookbook',
                'A printable book of all your recipes',
                () => _run(context, exportPdf, 'Building your cookbook…')),
            _tile(context, Icons.backup_outlined, 'Back up (JSON)',
                'Save or move all your data',
                () => _run(context, exportJson, 'Preparing backup…', needsRecipes: false)),
            _tile(context, Icons.restore, 'Restore from backup',
                'Import a .json backup (merges in)',
                () => _restore(context)),
            const SizedBox(height: 26),
            const SectionLabel('Appearance'),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 1, label: Text('Light')),
                  ButtonSegment(value: 2, label: Text('Dark')),
                ],
                // Legacy 0 (old "System") shows as Light.
                selected: {store.themeMode == 2 ? 2 : 1},
                onSelectionChanged: (s) => store.setThemeMode(s.first),
                style: ButtonStyle(
                  foregroundColor: WidgetStateProperty.resolveWith((st) =>
                      st.contains(WidgetState.selected) ? Colors.white : Brand.ink),
                  backgroundColor: WidgetStateProperty.resolveWith((st) =>
                      st.contains(WidgetState.selected) ? Brand.leaf : null),
                ),
              ),
            ),
            const SizedBox(height: 26),
            const SectionLabel('Font size'),
            Text(
              'Make everything bigger or smaller — recipes, ingredients, and amounts scale together.',
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Text('A', style: TextStyle(fontSize: 14, color: Brand.muted)),
              Expanded(
                child: Slider(
                  value: store.textScale,
                  min: 0.85,
                  max: 1.8,
                  divisions: 19,
                  activeColor: Brand.leaf,
                  label: '${(store.textScale * 100).round()}%',
                  onChanged: (v) => store.setTextScale(v),
                ),
              ),
              Text('A', style: TextStyle(fontSize: 26, color: Brand.muted)),
            ]),
            Center(
              child: Text('${(store.textScale * 100).round()}%  of normal',
                  style: TextStyle(color: Brand.muted)),
            ),
            if ((store.textScale - 1.0).abs() > 0.001)
              Center(
                child: TextButton(
                  onPressed: () => store.setTextScale(1.0),
                  child: const Text('Reset to default'),
                ),
              ),
            const SizedBox(height: 24),
            const SectionLabel('Preview'),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: Brand.wash, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Garlic Butter Steak',
                    style: TextStyle(
                        fontFamily: 'Georgia', fontSize: 22, fontWeight: FontWeight.w600)),
                SizedBox(height: 8),
                Text('• 2 filet mignon steaks',
                    style: TextStyle(color: Brand.inkSoft, height: 1.5)),
                Text('• 4 tbsp butter, 4 cloves garlic',
                    style: TextStyle(color: Brand.inkSoft, height: 1.5)),
                SizedBox(height: 8),
                Text(
                    '1. Pat the steaks dry and season well, then sear in a hot '
                    'pan until a deep crust forms.',
                    style: TextStyle(color: Brand.inkSoft, height: 1.5)),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, IconData icon, String title, String sub,
          VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Material(
          color: Brand.wash,
          borderRadius: BorderRadius.circular(12),
          child: ListTile(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            leading: Icon(icon, color: Brand.leaf),
            title: Text(title,
                style: const TextStyle(fontFamily: 'Georgia', fontSize: 16)),
            subtitle: Text(sub,
                style: TextStyle(color: Brand.muted, fontSize: 12.5)),
            trailing: Icon(Icons.chevron_right, color: Brand.muted),
            onTap: onTap,
          ),
        ),
      );

  Future<void> _restore(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final r = await restoreFromBackup();
      if (r == null) return; // cancelled
      if (r.isEmpty) {
        messenger.showSnackBar(
            const SnackBar(content: Text('That backup was empty')));
        return;
      }
      // "12 recipes, 3 clients and 2 events"
      final parts = r.entries.map((e) => '${e.value} ${e.key}').toList();
      final summary = parts.length == 1
          ? parts.first
          : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
      messenger.showSnackBar(SnackBar(content: Text('Restored $summary')));
    } catch (e) {
      messenger.showSnackBar(const SnackBar(
          content: Text("That didn't look like a Tastebook backup")));
    }
  }

  /// Run an export, guarding the empty case and surfacing both success and
  /// failure — on desktop we can name the exact file we wrote.
  Future<void> _run(
      BuildContext context, Future<String?> Function() job, String busy,
      {bool needsRecipes = true}) async {
    final messenger = ScaffoldMessenger.of(context);
    if (needsRecipes && store.recipes.isEmpty) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Add a recipe first')));
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(busy)));
    try {
      final path = await job();
      messenger.hideCurrentSnackBar();
      if (path != null) {
        messenger.showSnackBar(SnackBar(
          content: Text('Saved to $path'),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'Open folder',
            onPressed: () => revealInFolder(path),
          ),
        ));
      }
    } catch (e) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }
}
