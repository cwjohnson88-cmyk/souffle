import 'package:flutter/material.dart';
import '../brand.dart';
import '../entitlement.dart';
import '../image_pick.dart' show isDesktop;
import '../pro_service.dart';
import '../store.dart';

/// A small "PRO" pill for a visible-but-locked entry point. Uses the butter
/// surface as a fill with computed foreground, the one readable way to paint on
/// [Brand.brass].
class ProBadge extends StatelessWidget {
  const ProBadge({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
            color: Brand.brass, borderRadius: BorderRadius.circular(999)),
        child: Text('PRO',
            style: TextStyle(
                color: Brand.onFill(Brand.brass),
                fontFamily: Brand.textFace,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0)),
      );
}

/// Guard a Pro action. Returns true if it may proceed — the feature is free,
/// this install already has Pro, or the user bought it in the sheet just now.
Future<bool> ensurePro(BuildContext context, Feature feature) async {
  if (!locked(feature)) return true;
  await showProSheet(context, feature: feature);
  return store.isPro;
}

/// The paywall. One sheet for both apps; [feature] lets it lead with the thing
/// the user just reached for.
Future<void> showProSheet(BuildContext context, {Feature? feature}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Brand.paper,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ProSheet(feature: feature),
  );
}

/// Shown in place of a whole Pro area for a free user — a visible-but-locked
/// tab. It explains the value and offers the unlock rather than hiding the tab,
/// so a free user can see what Pro is before deciding.
class ProLockScreen extends StatelessWidget {
  final Feature feature;
  final String title;
  final String headline;
  final List<String> bullets;
  const ProLockScreen({
    super.key,
    required this.feature,
    required this.title,
    required this.headline,
    required this.bullets,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          centerTitle: false,
          title: Text(title,
              style:
                  const TextStyle(fontFamily: Brand.displayFace, fontSize: 24)),
        ),
        body: ProLock(feature: feature, headline: headline, bullets: bullets),
      );
}

/// The body of a locked area — no Scaffold, so it also drops straight into a
/// tab that already has one (e.g. the Planner's "Bake days" sub-tab).
class ProLock extends StatelessWidget {
  final Feature feature;
  final String headline;
  final List<String> bullets;
  const ProLock({
    super.key,
    required this.feature,
    required this.headline,
    required this.bullets,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ProBadge(),
            const SizedBox(height: 16),
            Text(headline,
                style: TextStyle(
                    fontFamily: Brand.displayFace,
                    fontSize: 28,
                    color: Brand.ink,
                    height: 1.1)),
            const SizedBox(height: 10),
            Text('A one-time unlock, no subscription.',
                style: TextStyle(color: Brand.muted, height: 1.5)),
            const SizedBox(height: 22),
            for (final b in bullets)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 3, right: 12),
                        child: Icon(Icons.check_circle,
                            size: 18, color: Brand.leaf),
                      ),
                      Expanded(
                          child: Text(b,
                              style: TextStyle(
                                  color: Brand.inkSoft, height: 1.4))),
                    ]),
              ),
            const SizedBox(height: 26),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: Brand.leafFill,
                    foregroundColor: Brand.onFill(Brand.leafFill),
                    padding: const EdgeInsets.symmetric(vertical: 15)),
                onPressed: () => showProSheet(context, feature: feature),
                child: const Text('Unlock Pro'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const Map<Feature, String> _featureLabel = {
  Feature.priceBook: 'The price book',
  Feature.inventory: 'Inventory',
  Feature.costingEngine: 'Automatic costing',
  Feature.catering: 'Catering events',
  Feature.clients: 'Client records',
  Feature.bookings: 'The booking calendar',
  Feature.business: 'Business & overhead',
  Feature.menus: 'Reusable menus',
  Feature.orders: 'Orders',
  Feature.production: 'Bake-day planning',
  Feature.wholesaleMenus: 'Wholesale menus',
};

// Sticker prices. The Play price is ultimately whatever the Play Console lists
// (shown in the buyer's local currency); these strings are the USD anchors and
// the desktop licence price sold through the site.
const String _kPriceMobile = '\$24.99';
const String _kPriceDesktop = '\$59';

const List<String> _included = [
  'Track orders and events, scaled and costed',
  'Clients, inventory and the pricing math',
  'A price book that costs every recipe automatically',
  'Branded invoices, proposals and run sheets',
];

class _ProSheet extends StatefulWidget {
  final Feature? feature;
  const _ProSheet({this.feature});
  @override
  State<_ProSheet> createState() => _ProSheetState();
}

class _ProSheetState extends State<_ProSheet> {
  final _key = TextEditingController();
  bool _busy = false;
  String? _msg;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    await action();
    if (mounted) setState(() => _busy = false);
    // A successful grant flips store.isPro; close on the way out.
    if (mounted && store.isPro) Navigator.of(context).pop();
  }

  Future<void> _buy() => _run(() async {
        final r = await proService.buyPro();
        if (r == PurchaseOutcome.unavailable) {
          _msg = 'Purchases are not switched on in this build yet.';
        } else if (r == PurchaseOutcome.error) {
          _msg = 'That did not go through. Try again in a moment.';
        }
      });

  Future<void> _restore() => _run(() async {
        final r = await proService.restore();
        if (r != PurchaseOutcome.success) {
          _msg = 'Nothing to restore on this account yet.';
        }
      });

  Future<void> _activate() => _run(() async {
        final r = await proService.activateLicense(_key.text.trim());
        if (!r.ok) _msg = r.reason ?? 'That key did not activate.';
      });

  @override
  Widget build(BuildContext context) {
    final lead = widget.feature == null ? null : _featureLabel[widget.feature];
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 4, 24, 24 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ProBadge(),
            const SizedBox(height: 14),
            Text('Everything you need to run it.',
                style: TextStyle(
                    fontFamily: Brand.displayFace,
                    fontSize: 26,
                    color: Brand.ink,
                    height: 1.1)),
            const SizedBox(height: 8),
            Text(
                lead == null
                    ? 'The business layer — a one-time unlock, no subscription.'
                    : '$lead is part of Pro — a one-time unlock, no subscription.',
                style: TextStyle(color: Brand.muted, height: 1.5)),
            const SizedBox(height: 20),
            for (final line in _included)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3, right: 12),
                    child: Icon(Icons.check_circle, size: 18, color: Brand.leaf),
                  ),
                  Expanded(
                      child: Text(line,
                          style: TextStyle(color: Brand.inkSoft, height: 1.4))),
                ]),
              ),
            const SizedBox(height: 8),
            Text(
                isDesktop
                    ? 'One-time — $_kPriceDesktop licence, yours forever.'
                    : 'One-time — $_kPriceMobile, yours forever. No subscription.',
                style: TextStyle(
                    fontFamily: Brand.textFace,
                    fontSize: 13,
                    color: Brand.muted)),
            const SizedBox(height: 20),
            if (_msg != null) ...[
              Text(_msg!, style: TextStyle(color: Brand.chili, fontSize: 13.5)),
              const SizedBox(height: 12),
            ],
            if (isDesktop) ..._license() else ..._store(),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                child: Text('Maybe later',
                    style: TextStyle(color: Brand.muted)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Mobile / tablet: buy through the store, plus the required Restore.
  List<Widget> _store() => [
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Brand.leafFill,
                foregroundColor: Brand.onFill(Brand.leafFill),
                padding: const EdgeInsets.symmetric(vertical: 15)),
            onPressed: _busy ? null : _buy,
            child: _busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Unlock Pro'),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: TextButton(
            onPressed: _busy ? null : _restore,
            child: Text('Restore purchase',
                style: TextStyle(color: Brand.leaf)),
          ),
        ),
      ];

  // Desktop: paste a licence key bought on the store.
  List<Widget> _license() => [
        TextField(
          controller: _key,
          enabled: !_busy,
          decoration: InputDecoration(
            hintText: 'Paste your licence key',
            filled: true,
            fillColor: Brand.wash,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Brand.leafFill,
                foregroundColor: Brand.onFill(Brand.leafFill),
                padding: const EdgeInsets.symmetric(vertical: 15)),
            onPressed: _busy ? null : _activate,
            child: _busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Activate'),
          ),
        ),
      ];
}
