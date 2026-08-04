import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../brand.dart';
import '../models.dart';
import '../store.dart';

/// "My Kitchen Kit" — a page of product links the user curates (the pans,
/// knives, spices, gadgets they swear by). Tapping one opens the link.
class ProductsScreen extends StatelessWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Kitchen Kit',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 22)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.leafFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add product'),
        onPressed: () => _edit(context, store.newProduct(), isNew: true),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.products.isEmpty) return _empty(context);
          final byCat = <String, List<Product>>{};
          for (final p in store.products) {
            byCat.putIfAbsent(p.category.isEmpty ? 'Other' : p.category, () => [])
                .add(p);
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 96, top: 4),
            children: [
              for (final entry in byCat.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text(entry.key.toUpperCase(),
                      style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w700,
                          color: Brand.leaf)),
                ),
                for (final p in entry.value) _tile(context, p),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, Product p) => ListTile(
        leading: CircleAvatar(
            backgroundColor: Brand.wash,
            child: Icon(Icons.shopping_bag_outlined, color: Brand.leaf)),
        title: Text(p.title.isEmpty ? 'Untitled' : p.title,
            style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 16)),
        subtitle: p.note.isEmpty
            ? (p.url.isEmpty
                ? null
                : Text(p.url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Brand.muted, fontSize: 12)))
            : Text(p.note,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Brand.muted, fontSize: 12.5)),
        trailing: p.url.isEmpty
            ? IconButton(
                icon: Icon(Icons.edit_outlined, color: Brand.muted),
                onPressed: () => _edit(context, p))
            : Icon(Icons.open_in_new, size: 18, color: Brand.leaf),
        onTap: () => p.url.isEmpty ? _edit(context, p) : _open(context, p.url),
        onLongPress: () => _edit(context, p),
      );

  Future<void> _open(BuildContext context, String url) async {
    var u = url.trim();
    if (!u.startsWith('http')) u = 'https://$u';
    final uri = Uri.tryParse(u);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Couldn\'t open that link')));
      }
    }
  }

  Widget _empty(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.shopping_bag_outlined, size: 52, color: Brand.muted),
            const SizedBox(height: 14),
            Text('Your kit is empty',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
            const SizedBox(height: 8),
            Text(
              'Save the tools, gadgets, and ingredients you love — with a link so '
              'you (or a friend) can find them again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
          ]),
        ),
      );

  void _edit(BuildContext context, Product p, {bool isNew = false}) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Brand.paper,
      isScrollControlled: true,
      builder: (_) => _ProductEditSheet(product: p, isNew: isNew),
    );
  }
}

/// The add/edit product form, as a StatefulWidget so it owns its controllers
/// and disposes them at the correct lifecycle point (disposing them manually
/// after the sheet closes crashes — the closing TextFields still use them).
class _ProductEditSheet extends StatefulWidget {
  final Product product;
  final bool isNew;
  const _ProductEditSheet({required this.product, required this.isNew});
  @override
  State<_ProductEditSheet> createState() => _ProductEditSheetState();
}

class _ProductEditSheetState extends State<_ProductEditSheet> {
  late final TextEditingController _title =
      TextEditingController(text: widget.product.title);
  late final TextEditingController _note =
      TextEditingController(text: widget.product.note);
  late final TextEditingController _url =
      TextEditingController(text: widget.product.url);
  late final TextEditingController _cat =
      TextEditingController(text: widget.product.category);

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _url.dispose();
    _cat.dispose();
    super.dispose();
  }

  void _save() {
    final t = _title.text.trim();
    if (t.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Give it a name')));
      return;
    }
    widget.product
      ..title = t
      ..note = _note.text.trim()
      ..url = _url.text.trim()
      ..category = _cat.text.trim();
    store.saveProduct(widget.product);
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
                Text(widget.isNew ? 'Add a product' : 'Edit product',
                    style: TextStyle(
                        fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
                const SizedBox(height: 16),
                _f(_title, 'Name', autofocus: widget.isNew),
                const SizedBox(height: 10),
                _f(_cat, 'Category (e.g. Knives, Spices)'),
                const SizedBox(height: 10),
                _f(_url, 'Link (Amazon or any URL)',
                    keyboard: TextInputType.url),
                const SizedBox(height: 10),
                _f(_note, 'Why you love it (optional)', lines: 2),
                const SizedBox(height: 18),
                Row(children: [
                  if (!widget.isNew)
                    TextButton.icon(
                      onPressed: () {
                        store.removeProduct(widget.product.id);
                        Navigator.pop(context);
                      },
                      icon: Icon(Icons.delete_outline, color: Brand.chili),
                      label:
                          Text('Delete', style: TextStyle(color: Brand.chili)),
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

  Widget _f(TextEditingController c, String hint,
          {int lines = 1, bool autofocus = false, TextInputType? keyboard}) =>
      TextField(
        controller: c,
        maxLines: lines,
        autofocus: autofocus,
        keyboardType: keyboard,
        textCapitalization: keyboard == TextInputType.url
            ? TextCapitalization.none
            : TextCapitalization.sentences,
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
