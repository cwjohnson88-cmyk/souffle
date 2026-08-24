import 'package:flutter/material.dart';
import '../brand.dart';
import '../format.dart';
import '../models.dart';
import '../repo.dart';
import '../store.dart';
import 'events_screen.dart';
import 'widgets.dart';

/// Universal search-as-you-type: matches recipes AND catering events, grouped
/// into sections. A tag-filter row narrows recipes.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();
  List<Recipe> _results = const [];
  String? _tag; // active tag filter (recipes only)

  void _onChanged(String q) => setState(() => _results = Repo.I.search(q));

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// Recipes to show: text results (tag-filtered) if typing, else the tag list.
  List<Recipe> get _recipes {
    if (_ctrl.text.trim().isNotEmpty) {
      return _tag == null
          ? _results
          : _results
              .where((r) =>
                  r.tags.any((t) => t.toLowerCase() == _tag!.toLowerCase()))
              .toList();
    }
    if (_tag != null) return store.recipesWithTag(_tag!);
    return const [];
  }

  List<CateringEvent> _matchEvents(String q) {
    final t = q.trim().toLowerCase();
    if (t.isEmpty) return const [];
    return store.eventsByDate
        .where((e) =>
            e.name.toLowerCase().contains(t) ||
            e.client.toLowerCase().contains(t) ||
            e.venue.toLowerCase().contains(t))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: TextField(
          controller: _ctrl,
          autofocus: false,
          onChanged: _onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search recipes & events…',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _ctrl.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _ctrl.clear();
                      _onChanged('');
                    },
                  ),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide.none),
            filled: true,
            fillColor: Brand.wash,
            contentPadding: const EdgeInsets.symmetric(vertical: 0),
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final tags = store.allTags;
          final q = _ctrl.text.trim();
          // Events only match a typed query (they have no tags), and only for a
          // Pro install — catering is behind the gate.
          final events = (store.isPro && q.isNotEmpty && _tag == null)
              ? _matchEvents(q)
              : const <CateringEvent>[];
          final recipes = _recipes;
          final idle = q.isEmpty && _tag == null;
          return Column(children: [
            if (tags.isNotEmpty) _tagBar(tags),
            Expanded(
              child: idle
                  ? const _Hint()
                  : (events.isEmpty && recipes.isEmpty)
                      ? Center(
                          child: Text('No matches',
                              style: TextStyle(color: Brand.muted)))
                      : ListView(
                          children: [
                            if (events.isNotEmpty) ...[
                              _sectionLabel(
                                  'EVENTS · ${events.length}'),
                              for (final e in events) _eventTile(context, e),
                            ],
                            if (recipes.isNotEmpty) ...[
                              _sectionLabel('RECIPES · ${recipes.length}'),
                              for (var i = 0; i < recipes.length; i++)
                                RecipeTile(recipes, i),
                            ],
                            const SizedBox(height: 12),
                          ],
                        ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
        child: Text(text,
            style: TextStyle(
                fontSize: 11,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
                color: Brand.leaf)),
      );

  Widget _eventTile(BuildContext context, CateringEvent e) => ListTile(
        leading: CircleAvatar(
            backgroundColor: Brand.gold.withValues(alpha: 0.2),
            child: Icon(Icons.celebration_outlined, color: Brand.wordGold)),
        title: Text(e.name.isEmpty ? 'Untitled event' : e.name,
            style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 16)),
        subtitle: Text(
            [
              if (e.date.isNotEmpty) prettyDate(e.date),
              '${e.guests} guests',
              if (e.client.isNotEmpty) e.client,
            ].join(' · '),
            style: TextStyle(color: Brand.muted, fontSize: 12)),
        trailing: Icon(Icons.chevron_right, color: Brand.muted),
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => EventDetailScreen(e.id))),
      );

  Widget _tagBar(List<String> tags) => SizedBox(
        height: 46,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          children: [
            for (final t in tags)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(t),
                  selected: _tag == t,
                  showCheckmark: false,
                  backgroundColor: Brand.wash,
                  selectedColor: Brand.leaf,
                  side: BorderSide(color: Brand.rule),
                  labelStyle: TextStyle(
                      color: _tag == t ? Colors.white : Brand.ink, fontSize: 13),
                  onSelected: (_) => setState(() => _tag = _tag == t ? null : t),
                ),
              ),
          ],
        ),
      );
}

class _Hint extends StatelessWidget {
  const _Hint();
  @override
  Widget build(BuildContext context) {
    final n = Repo.I.recipes.length;
    final ev = store.events.length;
    final line = n == 0 && ev == 0
        ? 'Nothing to search yet — add a recipe or an event first.'
        : 'Start typing to search across your $n '
            '${n == 1 ? 'recipe' : 'recipes'}'
            '${ev > 0 ? ' and $ev ${ev == 1 ? 'event' : 'events'}' : ''}\n'
            'by name, ingredient, client, or venue.';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          line,
          textAlign: TextAlign.center,
          style: TextStyle(color: Brand.muted, height: 1.5),
        ),
      ),
    );
  }
}
