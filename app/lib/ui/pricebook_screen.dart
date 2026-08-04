import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../brand.dart';
import '../format.dart';
import '../models.dart';
import '../store.dart';

/// Delegates to the shared formatter so negatives read "-$350", not "$-350".
String _money(double v) => money(v, cents: true);

/// Ingredient price book — what you pay per unit, kept current so recipe &
/// event food costs stay accurate.
class PriceBookScreen extends StatelessWidget {
  const PriceBookScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: const Text('Price Book',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 22)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.leafFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add ingredient'),
        onPressed: () => _edit(context, store.newPriceItem(), isNew: true),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.priceBook.isEmpty) return _empty();
          final items = store.priceBookSorted;
          return ListView(
            padding: const EdgeInsets.only(bottom: 96, top: 4),
            children: [for (final p in items) _tile(context, p)],
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, PriceItem p) => ListTile(
        leading: CircleAvatar(
            backgroundColor: Brand.wash,
            child: Icon(Icons.sell_outlined, color: Brand.leaf)),
        title: Text(p.name.isEmpty ? 'Unnamed' : p.name,
            style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 16)),
        trailing: Text(
            p.unit.isEmpty
                ? _money(p.price)
                : '${_money(p.price)} / ${p.unit}',
            style: TextStyle(
                fontFamily: Brand.displayFace, fontSize: 15, color: Brand.ink)),
        onTap: () => _edit(context, p),
      );

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.sell_outlined, size: 52, color: Brand.muted),
            const SizedBox(height: 14),
            Text('No prices yet',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
            const SizedBox(height: 8),
            Text(
              'Log what you pay for ingredients (per lb, each, dozen…) so your '
              'recipe and event costs stay accurate.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
          ]),
        ),
      );

  void _edit(BuildContext context, PriceItem p, {bool isNew = false}) =>
      editPriceItemSheet(context, p, isNew: isNew);
}

/// Open the price-book add/edit sheet (reusable from the costing screen).
void editPriceItemSheet(BuildContext context, PriceItem p,
    {bool isNew = false}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Brand.paper,
    isScrollControlled: true,
    builder: (_) => _PriceEditSheet(item: p, isNew: isNew),
  );
}

class _PriceEditSheet extends StatefulWidget {
  final PriceItem item;
  final bool isNew;
  const _PriceEditSheet({required this.item, required this.isNew});
  @override
  State<_PriceEditSheet> createState() => _PriceEditSheetState();
}

class _PriceEditSheetState extends State<_PriceEditSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.item.name);
  late final TextEditingController _price = TextEditingController(
      text: widget.item.price == 0 ? '' : widget.item.price.toString());
  late final TextEditingController _unit =
      TextEditingController(text: widget.item.unit);
  late final TextEditingController _onHand = TextEditingController(
      text: widget.item.onHand == 0 ? '' : _n(widget.item.onHand));
  late final TextEditingController _par = TextEditingController(
      text: widget.item.par == 0 ? '' : _n(widget.item.par));

  static String _n(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _unit.dispose();
    _onHand.dispose();
    _par.dispose();
    super.dispose();
  }

  void _save() {
    final n = _name.text.trim();
    if (n.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Name the ingredient')));
      return;
    }
    widget.item
      ..name = n
      ..price = double.tryParse(_price.text.trim()) ?? 0
      ..unit = _unit.text.trim()
      ..onHand = double.tryParse(_onHand.text.trim()) ?? 0
      ..par = double.tryParse(_par.text.trim()) ?? 0;
    store.savePriceItem(widget.item);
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
              Text(widget.isNew ? 'Add ingredient price' : 'Edit price',
                  style: TextStyle(
                      fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
              const SizedBox(height: 14),
              _field(_name, 'Ingredient (e.g. Chicken breast)',
                  autofocus: widget.isNew),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    flex: 2,
                    child: _field(_price, 'Price (\$)', number: true)),
                const SizedBox(width: 10),
                Expanded(
                    flex: 2,
                    child: _field(_unit, 'per unit (lb, each…)')),
              ]),
              const SizedBox(height: 14),
              Text('STOCK & PAR LEVEL (optional)',
                  style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w700,
                      color: Brand.leaf)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: _field(_onHand, 'On hand', number: true)),
                const SizedBox(width: 10),
                Expanded(child: _field(_par, 'Par (reorder at)', number: true)),
              ]),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    'Set a par level and this ingredient shows on your reorder '
                    'list when stock runs low.',
                    style: TextStyle(color: Brand.muted, fontSize: 11.5)),
              ),
              const SizedBox(height: 18),
              Row(children: [
                if (!widget.isNew)
                  TextButton.icon(
                    onPressed: () async {
                      final yes = await confirmDestructive(context,
                          title: 'Delete this ingredient?',
                          message:
                              'Its price and stock level will be removed from '
                              'the price book.');
                      if (!yes || !context.mounted) return;
                      store.deletePriceItem(widget.item.id);
                      Navigator.pop(context);
                    },
                    icon: Icon(Icons.delete_outline, color: Brand.chili),
                    label: Text('Delete', style: TextStyle(color: Brand.chili)),
                  ),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
                  onPressed: _save,
                  child: const Text('Save'),
                ),
              ]),
            ]),
          ),
        ),
      );
  }

  Widget _field(TextEditingController c, String hint,
          {bool autofocus = false, bool number = false}) =>
      TextField(
        controller: c,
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
