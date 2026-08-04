import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../brand.dart';
import '../models.dart';
import '../store.dart';
import 'pricebook_screen.dart' show editPriceItemSheet;

String _n(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// "Inventory" — on-hand stock against par levels, with a reorder list. Shares
/// the ingredient price book (each priced ingredient can also track stock).
class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 22)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.leafFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add ingredient'),
        onPressed: () =>
            editPriceItemSheet(context, store.newPriceItem(), isNew: true),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.priceBook.isEmpty) return _empty();
          final tracked =
              store.priceBookSorted.where((p) => p.tracksStock).toList();
          final untracked =
              store.priceBookSorted.where((p) => !p.tracksStock).toList();
          final reorder = store.belowPar;
          return ListView(
            padding: const EdgeInsets.only(bottom: 96, top: 4),
            children: [
              if (reorder.isNotEmpty) _reorderBanner(reorder),
              if (tracked.isEmpty && reorder.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: Text(
                    'No par levels set yet. Add a "par" to any ingredient below '
                    '(or in the price book) to start tracking stock.',
                    style: TextStyle(color: Brand.muted, height: 1.5),
                  ),
                ),
              if (tracked.isNotEmpty) ...[
                _label('Tracked stock'),
                for (final p in tracked) _tile(context, p, tracked: true),
              ],
              if (untracked.isNotEmpty) ...[
                _label('Not tracked'),
                for (final p in untracked) _tile(context, p, tracked: false),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
        child: Text(t.toUpperCase(),
            style: TextStyle(
                fontSize: 11,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
                color: Brand.leaf)),
      );

  Widget _reorderBanner(List<PriceItem> reorder) => Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Brand.chili.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Brand.chili.withValues(alpha: 0.35))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.production_quantity_limits, size: 18, color: Brand.chili),
            const SizedBox(width: 8),
            Text('Reorder — ${reorder.length} below par',
                style:
                    TextStyle(color: Brand.chili, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          for (final p in reorder)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                  '• ${p.name}: ${_n(p.onHand)} on hand, par ${_n(p.par)}  '
                  '→ order ${_n(p.shortfall)} ${p.unit}',
                  style: TextStyle(color: Brand.inkSoft, fontSize: 13)),
            ),
        ]),
      );

  Widget _tile(BuildContext context, PriceItem p, {required bool tracked}) {
    final low = p.belowPar;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => editPriceItemSheet(context, p),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(
                      child: Text(p.name.isEmpty ? 'Unnamed' : p.name,
                          style: const TextStyle(
                              fontFamily: Brand.displayFace, fontSize: 16)),
                    ),
                    if (low) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                            color: Brand.chili.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6)),
                        child: Text('LOW',
                            style: TextStyle(
                                color: Brand.chili,
                                fontSize: 10,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ]),
                  Text(
                      tracked
                          ? 'par ${_n(p.par)} ${p.unit}'
                          : (p.unit.isEmpty ? 'no par set' : 'per ${p.unit}'),
                      style: TextStyle(color: Brand.muted, fontSize: 12)),
                ],
              ),
            ),
            // on-hand stepper
            _stepBtn(Icons.remove, () => store.setOnHand(p.id, p.onHand - 1)),
            GestureDetector(
              onTap: () => _setDialog(context, p),
              child: Container(
                constraints: const BoxConstraints(minWidth: 46),
                alignment: Alignment.center,
                child: Text(_n(p.onHand),
                    style: TextStyle(
                        fontFamily: Brand.displayFace,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: low ? Brand.chili : Brand.ink)),
              ),
            ),
            _stepBtn(Icons.add, () => store.setOnHand(p.id, p.onHand + 1)),
          ]),
        ),
      ),
    );
  }

  Widget _stepBtn(IconData icon, VoidCallback onTap) => InkResponse(
        onTap: onTap,
        radius: 22,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 20, color: Brand.leaf),
        ),
      );

  Future<void> _setDialog(BuildContext context, PriceItem p) async {
    final ctrl = TextEditingController(text: _n(p.onHand));
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Brand.paper,
        title: Text('${p.name} — on hand',
            style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 18)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          decoration: InputDecoration(suffixText: p.unit),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: Brand.muted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
            onPressed: () {
              store.setOnHand(p.id, double.tryParse(ctrl.text.trim()) ?? 0);
              Navigator.pop(ctx);
            },
            child: const Text('Set'),
          ),
        ],
      ),
    );
  }

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.inventory_2_outlined, size: 54, color: Brand.muted),
            const SizedBox(height: 14),
            Text('No ingredients yet',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
            const SizedBox(height: 8),
            Text(
              'Add ingredients with a par level to track stock and get a reorder '
              'list. Ingredients are shared with the price book.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
          ]),
        ),
      );
}
