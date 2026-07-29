import 'package:flutter/material.dart';
import '../brand.dart';
import '../costing.dart';
import '../models.dart';
import '../store.dart';
import 'pricebook_screen.dart' show editPriceItemSheet;

String _money(double v) => '\$${v.toStringAsFixed(2)}';

/// Reviewable auto-cost of a recipe from the ingredient price book. Shows every
/// ingredient line matched to a price (with unit conversion), a running total,
/// and an "Apply" that writes the per-serving figure onto the recipe.
class CostingScreen extends StatelessWidget {
  final Recipe recipe;
  const CostingScreen(this.recipe, {super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cost from price book',
            style: TextStyle(fontFamily: 'Georgia', fontSize: 20)),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.priceBook.isEmpty) return _noBook(context);
          final rc = costRecipe(recipe, store.priceBook);
          final per = rc.perServing(recipe.serves);
          return Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  _summary(rc, per),
                  const SizedBox(height: 14),
                  Text('INGREDIENTS',
                      style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w700,
                          color: Brand.leaf)),
                  const SizedBox(height: 4),
                  for (final l in rc.lines) _lineTile(context, l),
                ],
              ),
            ),
            _applyBar(context, rc, per),
          ]);
        },
      ),
    );
  }

  Widget _summary(RecipeCost rc, double per) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            color: Brand.wash, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('ESTIMATED FOOD COST',
              style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700,
                  color: Brand.leaf)),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            _big(_money(rc.total), 'whole recipe'),
            const SizedBox(width: 24),
            if (recipe.serves != null && recipe.serves! > 0)
              _big(_money(per), 'per serving (÷ ${recipe.serves})'),
          ]),
          const SizedBox(height: 10),
          Text(
            '${rc.costed} of ${rc.lines.length} ingredients priced'
            '${rc.needsAttention > 0 ? " · ${rc.needsAttention} need a price or matching unit" : ""}.',
            style: TextStyle(color: Brand.muted, fontSize: 12.5, height: 1.4),
          ),
        ]),
      );

  Widget _big(String value, String label) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value,
              style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: Brand.ink)),
          Text(label, style: TextStyle(color: Brand.muted, fontSize: 11.5)),
        ],
      );

  Widget _lineTile(BuildContext context, LineCost l) {
    final ok = l.status == 'ok';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(ok ? Icons.check_circle_outline : Icons.help_outline,
            size: 18, color: ok ? Brand.leaf : Brand.muted),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.text,
                style: TextStyle(color: Brand.ink, fontSize: 14, height: 1.3)),
            const SizedBox(height: 2),
            _sub(context, l),
          ]),
        ),
        const SizedBox(width: 8),
        if (l.cost != null)
          Text(_money(l.cost!),
              style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Brand.ink))
        else
          _addPriceButton(context, l),
      ]),
    );
  }

  Widget _sub(BuildContext context, LineCost l) {
    switch (l.status) {
      case 'ok':
        return Text(
            '${l.match!.name} @ ${_money(l.match!.price)}'
            '${l.match!.unit.isNotEmpty ? "/${l.match!.unit}" : ""}',
            style: TextStyle(color: Brand.muted, fontSize: 12));
      case 'unit':
        return Text(
            'matched ${l.match!.name}, but can\'t convert to '
            '"${l.match!.unit}"',
            style: TextStyle(color: Brand.gold, fontSize: 12));
      case 'no-amount':
        return Text('no amount to cost',
            style: TextStyle(color: Brand.muted, fontSize: 12));
      default:
        return Text(
            l.name.isEmpty ? 'no price on file' : 'no price for "${l.name}"',
            style: TextStyle(color: Brand.muted, fontSize: 12));
    }
  }

  Widget _addPriceButton(BuildContext context, LineCost l) => TextButton(
        style: TextButton.styleFrom(
            foregroundColor: Brand.leaf,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8)),
        onPressed: () {
          final item = store.newPriceItem()..name = l.name;
          editPriceItemSheet(context, item, isNew: true);
        },
        child: Text(l.status == 'unit' ? 'Fix' : '+ Price',
            style: const TextStyle(fontSize: 13)),
      );

  Widget _applyBar(BuildContext context, RecipeCost rc, double per) {
    final canApply = rc.costed > 0;
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 10, 16, 10 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
          color: Brand.paper,
          border: Border(top: BorderSide(color: Brand.rule))),
      child: Row(children: [
        Expanded(
          child: Text(
            canApply
                ? 'Sets food cost to ${_money(per)}/serving'
                : 'Add prices to your ingredients first',
            style: TextStyle(color: Brand.muted, fontSize: 12.5),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: Brand.leaf,
              minimumSize: const Size(0, 46),
              padding: const EdgeInsets.symmetric(horizontal: 20)),
          onPressed: canApply
              ? () {
                  recipe.costPerServing = per;
                  store.saveRecipe(recipe);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content:
                          Text('Food cost set to ${_money(per)}/serving')));
                  Navigator.pop(context);
                }
              : null,
          child: const Text('Apply'),
        ),
      ]),
    );
  }

  Widget _noBook(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.sell_outlined, size: 52, color: Brand.muted),
            const SizedBox(height: 14),
            Text('Your price book is empty',
                style: TextStyle(
                    fontFamily: 'Georgia', fontSize: 20, color: Brand.ink)),
            const SizedBox(height: 8),
            Text(
              'Add what you pay for ingredients (More → Ingredient Price Book), '
              'then this screen auto-costs any recipe from its ingredients.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
          ]),
        ),
      );
}
