import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../brand.dart';
import '../models.dart';
import '../store.dart';
import 'widgets.dart';

/// Money with thousands separators.
String money(double v) {
  final s = v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2);
  final parts = s.split('.');
  final intPart = parts[0]
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  return '\$$intPart${parts.length > 1 ? '.${parts[1]}' : ''}';
}

/// Business & overhead — capture every recurring cost, then the P&L math table
/// shows overhead per cover / % of revenue so pricing covers the whole business.
class BusinessScreen extends StatelessWidget {
  const BusinessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: const Text('Business & Overhead',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 20)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.leafFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add cost'),
        onPressed: () => _editOverhead(context, store.newOverhead(), isNew: true),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
          children: [
            _mathTable(context),
            const SizedBox(height: 8),
            _targets(context),
            const SizedBox(height: 8),
            _overheadList(context),
          ],
        ),
      ),
    );
  }

  // ---- the math table (P&L) ----
  Widget _mathTable(BuildContext context) {
    final oh = store.overheadMonthly;
    Widget row(String label, String value, {bool bold = false, Color? color}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(label,
                style: TextStyle(
                    color: color ?? Brand.inkQuiet,
                    fontSize: bold ? 15 : 13.5,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
            Text(value,
                style: TextStyle(
                    fontFamily: Brand.displayFace,
                    fontSize: bold ? 20 : 15,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                    color: color ?? Brand.ink)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Brand.wash, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('THE MATH',
            style: TextStyle(
                fontSize: 12,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700,
                color: Brand.leaf)),
        const SizedBox(height: 8),
        row('Monthly overhead', money(oh), bold: true),
        if (store.bizMonthlyRevenue > 0)
          row('Overhead % of revenue',
              '${(store.overheadPct * 100).round()}%'),
        if (store.bizCoversPerMonth > 0)
          row('Covers / month', '${store.bizCoversPerMonth}'),
        Divider(color: Brand.rule, height: 20),
        if (store.bizCoversPerMonth > 0)
          Row(children: [
            Expanded(
              child: Text('Overhead per cover',
                  style: TextStyle(
                      color: Brand.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
            ),
            Text(money(store.overheadPerCover),
                style: TextStyle(
                    fontFamily: Brand.displayFace,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Brand.leaf)),
          ])
        else
          Text('Set your covers/month below to get an overhead-per-cover '
              'figure to build into every quote.',
              style: TextStyle(color: Brand.muted, fontSize: 12.5, height: 1.4)),
        if (store.bizCoversPerMonth > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Add this to every plate & quote — on top of food and '
                'labor — before your margin.',
                style:
                    TextStyle(color: Brand.muted, fontSize: 12, height: 1.4)),
          ),
      ]),
    );
  }

  // ---- targets ----
  Widget _targets(BuildContext context) {
    Widget detailRow(BuildContext c, String label, String value, VoidCallback tap) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        title: Text(label,
            style: TextStyle(color: Brand.muted, fontSize: 12.5)),
        subtitle: Text(value,
            style: TextStyle(color: Brand.ink, fontSize: 14.5, height: 1.35)),
        trailing: Icon(Icons.edit_outlined, size: 18, color: Brand.brassText),
        onTap: tap,
      );

  Widget tile(String label, String value, VoidCallback onTap) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              decoration: BoxDecoration(
                  color: Brand.wash, borderRadius: BorderRadius.circular(12)),
              child: Column(children: [
                Text(value,
                    style: TextStyle(
                        fontFamily: Brand.displayFace,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: Brand.ink)),
                const SizedBox(height: 2),
                Text(label,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Brand.muted, fontSize: 11)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: SectionLabel('Your business'),
        ),
        // These print on every client-facing invoice.
        detailRow(context, 'Business name',
            store.bizName.isEmpty ? 'Not set — invoices show a placeholder'
                                  : store.bizName,
            () => _editText(context, 'Business name', store.bizName,
                (v) => store.setBizDetails(name: v))),
        detailRow(context, 'Address / contact',
            store.bizAddress.isEmpty ? 'Optional' : store.bizAddress,
            () => _editText(context, 'Address / contact', store.bizAddress,
                (v) => store.setBizDetails(address: v), lines: 3)),
        detailRow(context, 'Payment terms', store.bizTerms,
            () => _editText(context, 'Payment terms', store.bizTerms,
                (v) => store.setBizDetails(terms: v), lines: 2)),
        const SizedBox(height: 20),
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: SectionLabel('Targets'),
        ),
        Row(children: [
          tile(
              'monthly revenue',
              store.bizMonthlyRevenue > 0
                  ? money(store.bizMonthlyRevenue)
                  : '—', () {
            _numDialog(context, 'Monthly revenue target',
                store.bizMonthlyRevenue, (v) => store.setBusiness(revenue: v));
          }),
          tile(
              'covers / month',
              store.bizCoversPerMonth > 0 ? '${store.bizCoversPerMonth}' : '—',
              () {
            _numDialog(context, 'Covers (guests) / month',
                store.bizCoversPerMonth.toDouble(),
                (v) => store.setBusiness(covers: v.round()),
                integer: true);
          }),
          tile('target profit', '${store.bizTargetProfitPct.round()}%', () {
            _numDialog(context, 'Target net profit %', store.bizTargetProfitPct,
                (v) => store.setBusiness(targetProfit: v));
          }),
        ]),
      ]),
    );
  }

  // ---- overhead items ----
  Widget _overheadList(BuildContext context) {
    final byCat = store.overheadByCategory;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 12, 8, 6),
          child: SectionLabel('Monthly overhead'),
        ),
        if (store.overhead.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
                'Add every recurring cost — rent, utilities, salaried staff, '
                'insurance, marketing, software, loan payments…',
                style:
                    TextStyle(color: Brand.muted, fontSize: 12.5, height: 1.5)),
          )
        else
          for (final cat in byCat.keys) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 2),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(cat.toUpperCase(),
                        style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 1,
                            fontWeight: FontWeight.w700,
                            color: Brand.muted)),
                    Text(money(byCat[cat]!),
                        style: TextStyle(color: Brand.muted, fontSize: 12)),
                  ]),
            ),
            for (final o in store.overhead.where((x) => x.category == cat))
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                title: Text(o.name.isEmpty ? cat : o.name,
                    style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 15)),
                trailing: Text('${money(o.monthly)}/mo',
                    style: TextStyle(color: Brand.ink, fontSize: 14)),
                onTap: () => _editOverhead(context, o),
              ),
          ],
      ]),
    );
  }

  void _editOverhead(BuildContext context, OverheadItem o, {bool isNew = false}) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Brand.paper,
      isScrollControlled: true,
      builder: (_) => _OverheadSheet(item: o, isNew: isNew),
    );
  }

  void _numDialog(BuildContext context, String title, double current,
      void Function(double) onSave,
      {bool integer = false}) {
    final ctrl =
        TextEditingController(text: current == 0 ? '' : (integer ? current.round().toString() : current.toString()));
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Brand.paper,
        title: Text(title, style: const TextStyle(fontFamily: Brand.displayFace)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: integer
              ? TextInputType.number
              : const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(integer ? r'[0-9]' : r'[0-9.]'))
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: Brand.muted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
            onPressed: () {
              onSave(double.tryParse(ctrl.text.trim()) ?? 0);
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _OverheadSheet extends StatefulWidget {
  final OverheadItem item;
  final bool isNew;
  const _OverheadSheet({required this.item, required this.isNew});
  @override
  State<_OverheadSheet> createState() => _OverheadSheetState();
}

class _OverheadSheetState extends State<_OverheadSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.item.name);
  late final TextEditingController _amount = TextEditingController(
      text: widget.item.monthly == 0 ? '' : widget.item.monthly.toString());
  late String _cat = widget.item.category;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    widget.item
      ..name = _name.text.trim()
      ..monthly = double.tryParse(_amount.text.trim()) ?? 0
      ..category = _cat;
    if (widget.item.monthly <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter a monthly amount')));
      return;
    }
    store.saveOverhead(widget.item);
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
                Text(widget.isNew ? 'Add a monthly cost' : 'Edit cost',
                    style: TextStyle(
                        fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
                const SizedBox(height: 14),
                _field(_name, 'Name (e.g. Storefront rent)', autofocus: true),
                const SizedBox(height: 10),
                _field(_amount, 'Monthly amount (\$)', number: true),
                const SizedBox(height: 14),
                const SectionLabel('Category'),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final c in OverheadItem.categories)
                    ChoiceChip(
                      label: Text(c, style: const TextStyle(fontSize: 12.5)),
                      selected: _cat == c,
                      showCheckmark: false,
                      backgroundColor: Brand.wash,
                      selectedColor: Brand.leaf,
                      labelStyle: TextStyle(
                          color: _cat == c ? Colors.white : Brand.ink),
                      onSelected: (_) => setState(() => _cat = c),
                    ),
                ]),
                const SizedBox(height: 18),
                Row(children: [
                  if (!widget.isNew)
                    TextButton.icon(
                      onPressed: () {
                        store.deleteOverhead(widget.item.id);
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


/// Edit one of the business identity fields. StatefulWidget so the controller
/// is disposed by the framework, never after an await on the dialog.
Future<void> _editText(BuildContext context, String label, String initial,
    void Function(String) onSave, {int lines = 1}) async {
  final v = await showDialog<String>(
    context: context,
    builder: (_) => _TextEditDialog(label: label, initial: initial, lines: lines),
  );
  if (v != null) onSave(v);
}

class _TextEditDialog extends StatefulWidget {
  final String label, initial;
  final int lines;
  const _TextEditDialog(
      {required this.label, required this.initial, required this.lines});
  @override
  State<_TextEditDialog> createState() => _TextEditDialogState();
}

class _TextEditDialogState extends State<_TextEditDialog> {
  late final TextEditingController _c =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: Brand.paper,
        title: Text(widget.label,
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 19)),
        content: TextField(
          controller: _c,
          autofocus: true,
          maxLines: widget.lines,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: TextStyle(color: Brand.muted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.leafFill),
            onPressed: () => Navigator.pop(context, _c.text),
            child: const Text('Save'),
          ),
        ],
      );
}
