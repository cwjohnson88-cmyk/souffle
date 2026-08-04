import 'package:flutter/material.dart';
import '../ai_service.dart';
import '../brand.dart';
import 'create_recipe_screen.dart';
import 'widgets.dart';

/// "Look it up" — describe a dish and let the AI build the recipe, then hand it
/// straight to the editor (pre-filled) so the user reviews/tweaks before saving.
class AiLookupScreen extends StatefulWidget {
  const AiLookupScreen({super.key});
  @override
  State<AiLookupScreen> createState() => _AiLookupScreenState();
}

class _AiLookupScreenState extends State<AiLookupScreen> {
  final _dish = TextEditingController();
  final _where = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _dish.dispose();
    _where.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final dish = _dish.text.trim();
    if (dish.isEmpty) {
      setState(() => _error = 'Describe the dish first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final recipe = await lookUpRecipe(dish, restaurant: _where.text.trim());
      if (!mounted) return;
      // Replace this screen with the editor so Back returns to the cookbook.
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
        title: const Text('Look it up',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 20)),
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          children: [
            Icon(Icons.auto_awesome, size: 40, color: Brand.gold),
            const SizedBox(height: 12),
            Text('Recreate a dish',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 24, color: Brand.ink)),
            const SizedBox(height: 6),
            Text(
              'Describe something you ate and the AI will build a recipe for it — '
              'in the same format as every other recipe here, ready to edit.',
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
            const SizedBox(height: 24),
            const SectionLabel('The dish'),
            _field(_dish,
                'e.g. pad kra pao with crispy pork and a fried egg', lines: 2),
            const SizedBox(height: 14),
            const SectionLabel('Where you had it (optional)'),
            _field(_where, 'Restaurant or place — helps the AI match it'),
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
                  : const Icon(Icons.auto_awesome),
              label: Text(_busy ? 'Building your recipe…' : 'Build the recipe'),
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

  Widget _field(TextEditingController c, String hint, {int lines = 1}) =>
      TextField(
        controller: c,
        maxLines: lines,
        textCapitalization: TextCapitalization.sentences,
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
