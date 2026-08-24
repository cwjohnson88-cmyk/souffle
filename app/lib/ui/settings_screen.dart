import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../ai_service.dart';
import '../brand.dart';
import '../entitlement.dart';
import '../export_service.dart';
import '../image_pick.dart' show isDesktop;
import '../pro_service.dart';
import '../store.dart';
import 'pro_sheet.dart';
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
        title: const Text('More', style: TextStyle(fontFamily: Brand.displayFace, fontSize: 24)),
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
            _proTile(context, Icons.badge_outlined, 'Clients',
                'Contacts, diets & booking history',
                Feature.clients, () => const ClientsScreen()),
            _proTile(context, Icons.calendar_month_outlined, 'Booking calendar',
                'Every event by date, with deposit reminders',
                Feature.bookings, () => const BookingsScreen()),
            _proTile(context, Icons.calculate_outlined, 'Business & Overhead',
                'Costs, overhead & the pricing math',
                Feature.business, () => const BusinessScreen()),
            _proTile(context, Icons.menu_book_outlined, 'Menus',
                'Tasting, prix-fixe & seasonal menus',
                Feature.menus, () => const MenusScreen()),
            _proTile(context, Icons.sell_outlined, 'Ingredient Price Book',
                'Track what you pay, keep costs current',
                Feature.priceBook, () => const PriceBookScreen()),
            _proTile(context, Icons.inventory_2_outlined, 'Inventory & par levels',
                'On-hand stock with a reorder list',
                Feature.inventory, () => const InventoryScreen()),
            const SizedBox(height: 26),
            const SectionLabel('AI features'),
            _tile(
                context,
                Icons.auto_awesome,
                aiAvailable ? 'AI key — connected' : 'Set up AI features',
                aiAvailable
                    ? 'Look up, scan and import recipes'
                    : 'Needed for look-up, scan & import',
                () => _aiKeySheet(context)),
            const SizedBox(height: 26),
            // Desktop Pro is a one-time licence tied to this machine; let the
            // owner free the seat to move it to another computer.
            if (isDesktop && store.proSource == ProSource.license) ...[
              const SectionLabel('Pro licence'),
              _tile(
                  context,
                  Icons.workspace_premium_outlined,
                  'Licence — active',
                  'Deactivate to move Pro to another computer',
                  () => _deactivateLicence(context)),
              const SizedBox(height: 26),
            ],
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
                      st.contains(WidgetState.selected)
                          ? Brand.onFill(Brand.leafFill)
                          : Brand.ink),
                  backgroundColor: WidgetStateProperty.resolveWith((st) =>
                      st.contains(WidgetState.selected) ? Brand.leafFill : null),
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
                        fontFamily: Brand.displayFace, fontSize: 22, fontWeight: FontWeight.w600)),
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
          VoidCallback onTap, {Widget? trailing}) =>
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
                style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 16)),
            subtitle: Text(sub,
                style: TextStyle(color: Brand.muted, fontSize: 12.5)),
            trailing: trailing ?? Icon(Icons.chevron_right, color: Brand.muted),
            onTap: onTap,
          ),
        ),
      );

  /// A More tile behind the Pro gate. Free users see a PRO badge and the tap
  /// opens the paywall; Pro users get the normal tile and navigation. The whole
  /// screen is inside a store ListenableBuilder, so the badge clears the instant
  /// Pro is granted.
  Widget _proTile(BuildContext context, IconData icon, String title, String sub,
          Feature feature, Widget Function() target) =>
      _tile(
        context,
        icon,
        title,
        sub,
        () async {
          if (await ensurePro(context, feature) && context.mounted) {
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => target()));
          }
        },
        trailing: locked(feature) ? const ProBadge() : null,
      );

  /// Release this machine's desktop licence seat, after confirming. Re-entering
  /// the key on another computer reactivates it there.
  Future<void> _deactivateLicence(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Brand.paper,
        title: const Text('Deactivate Pro on this computer?'),
        content: const Text(
            'This frees your licence so you can use it on another computer. '
            'Enter the same key there to reactivate.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Deactivate', style: TextStyle(color: Brand.chili))),
        ],
      ),
    );
    if (yes == true) await proService.deactivateLicense();
  }

  /// Let this install use its own AI key. Deliberately never bundled with the
  /// app — a key compiled into the binary is extractable by anyone who has a
  /// copy, and they'd be spending the owner's quota.
  void _aiKeySheet(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        backgroundColor: Brand.paper,
        isScrollControlled: true,
        builder: (_) => const _AiKeySheet(),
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
          content: Text("That didn't look like a Soufflé backup")));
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

/// Paste-your-own-AI-key sheet. Owns its controller (never dispose one after
/// an await on a sheet — that's the "used after being disposed" crash).
class _AiKeySheet extends StatefulWidget {
  const _AiKeySheet();
  @override
  State<_AiKeySheet> createState() => _AiKeySheetState();
}

class _AiKeySheetState extends State<_AiKeySheet> {
  late final TextEditingController _key =
      TextEditingController(text: store.aiKey);
  bool _hide = true;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AI features',
                    style: TextStyle(
                        fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
                const SizedBox(height: 8),
                Text(
                  'Recipe look-up, photo scanning, link import and nutrition '
                  'estimates run on Google Gemini. Add your own free key so '
                  'usage is yours — nothing is shared with anyone else.',
                  style: TextStyle(color: Brand.muted, height: 1.5, fontSize: 13),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _key,
                  obscureText: _hide,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    labelText: 'Gemini API key',
                    hintText: 'Paste your key',
                    filled: true,
                    fillColor: Brand.wash,
                    suffixIcon: IconButton(
                      icon: Icon(_hide ? Icons.visibility_off : Icons.visibility,
                          color: Brand.muted),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      await launchUrl(
                          Uri.parse('https://aistudio.google.com/apikey'),
                          mode: LaunchMode.externalApplication);
                    } catch (_) {
                      messenger.showSnackBar(const SnackBar(
                          content:
                              Text('Visit aistudio.google.com/apikey')));
                    }
                  },
                  icon: Icon(Icons.open_in_new, size: 18, color: Brand.leaf),
                  label: Text('Get a free key',
                      style: TextStyle(color: Brand.leaf)),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  if (store.aiKey.isNotEmpty)
                    TextButton(
                      onPressed: () {
                        store.setAiKey('');
                        Navigator.pop(context);
                      },
                      child:
                          Text('Remove', style: TextStyle(color: Brand.chili)),
                    ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
                    onPressed: () {
                      store.setAiKey(_key.text);
                      Navigator.pop(context);
                    },
                    child: const Text('Save'),
                  ),
                ]),
              ],
            ),
          ),
        ),
      );
}
