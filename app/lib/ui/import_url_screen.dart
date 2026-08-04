import 'package:flutter/material.dart';
import '../ai_service.dart';
import '../brand.dart';
import 'create_recipe_screen.dart';
import 'widgets.dart';

/// "Import from a link" — paste a recipe URL, the AI pulls the recipe off the
/// page and hands it to the editor (pre-filled) in the same HfT format.
class ImportUrlScreen extends StatefulWidget {
  const ImportUrlScreen({super.key});
  @override
  State<ImportUrlScreen> createState() => _ImportUrlScreenState();
}

class _ImportUrlScreenState extends State<ImportUrlScreen> {
  final _url = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final url = _url.text.trim();
    if (url.isEmpty) {
      setState(() => _error = 'Paste a recipe link first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final recipe = await importRecipeFromUrl(url);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => CreateRecipeScreen(edit: recipe)));
    } on AiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Import from a link',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 20)),
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          children: [
            Icon(Icons.link, size: 40, color: Brand.gold),
            const SizedBox(height: 12),
            Text('Save a recipe from the web',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 24, color: Brand.ink)),
            const SizedBox(height: 6),
            Text(
              'Paste a link — a blog, a magazine, or a TikTok, Instagram, or '
              'YouTube post. The AI pulls the recipe into your cookbook, ready '
              'to edit.',
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
            const SizedBox(height: 24),
            const SectionLabel('Recipe link'),
            TextField(
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              textCapitalization: TextCapitalization.none,
              style: TextStyle(color: Brand.ink),
              decoration: InputDecoration(
                hintText: 'https://…',
                isDense: true,
                filled: true,
                fillColor: Brand.wash,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 24),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!,
                    style: TextStyle(color: Brand.chili, height: 1.4)),
              ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: Brand.leafFill,
                  minimumSize: const Size.fromHeight(52)),
              onPressed: _busy ? null : _go,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.download),
              label: Text(_busy ? 'Reading the page…' : 'Import recipe'),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text('You can edit everything before saving.',
                  style: TextStyle(color: Brand.muted, fontSize: 12.5)),
            ),
          ],
        ),
      ),
    );
  }
}
