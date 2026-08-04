import 'package:flutter/material.dart';
import '../brand.dart';
import '../format.dart';
import '../models.dart';
import '../store.dart';

/// Avatar palette for household members.
const personColors = <Color>[
  Color(0xFF1B3021), // leaf
  Color(0xFFA83A2B), // chili
  Color(0xFFB08D3F), // brass
  Color(0xFF3F6DA5), // blue
  Color(0xFF7A5299), // purple
  Color(0xFF3F8F8B), // teal
];

Color personColor(int i) => personColors[i % personColors.length];

/// A round avatar with a member's initial, in their colour.
class PersonAvatar extends StatelessWidget {
  final Person person;
  final double size;
  const PersonAvatar(this.person, {super.key, this.size = 40});
  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: size / 2,
        backgroundColor: personColor(person.color),
        child: Text(person.initial,
            style: TextStyle(
                color: Colors.white,
                fontFamily: Brand.displayFace,
                fontSize: size * 0.42,
                fontWeight: FontWeight.w600)),
      );
}

/// "Household" — the people you cook for. Drives meal headcount, serving
/// scale, and dietary conflict warnings in the planner.
class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Household',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 22)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.leafFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add person'),
        onPressed: () => editPersonSheet(context, store.newPerson(), isNew: true),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.people.isEmpty) return _empty();
          return ListView(
            padding: const EdgeInsets.only(bottom: 96, top: 4),
            children: [
              for (final p in store.people) _tile(context, p),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, Person p) {
    final upcoming = store.upcomingMealCountFor(p.id);
    final bits = <String>[
      ...p.diets,
      if (p.spice < 5) 'mild (≤${p.spice}🌶)',
      ...p.dislikes.map((d) => 'no $d'),
      if (upcoming > 0) 'in $upcoming upcoming ${upcoming == 1 ? "meal" : "meals"}',
    ];
    return ListTile(
      leading: PersonAvatar(p, size: 46),
      title: Text(p.name.isEmpty ? 'Unnamed' : p.name,
          style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 17)),
      subtitle: bits.isEmpty
          ? Text('no restrictions',
              style: TextStyle(color: Brand.muted, fontSize: 12.5))
          : Text(bits.join(' · '),
              style: TextStyle(color: Brand.muted, fontSize: 12.5)),
      trailing: Icon(Icons.chevron_right, color: Brand.muted),
      onTap: () => editPersonSheet(context, p),
    );
  }

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.groups_outlined, size: 54, color: Brand.muted),
            const SizedBox(height: 14),
            Text('No one added yet',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
            const SizedBox(height: 8),
            Text(
              'Add the people you cook for — their diets, spice tolerance, and '
              'dislikes. The planner uses this to size meals and warn about '
              'clashes.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
          ]),
        ),
      );
}

/// Add/edit a household member.
void editPersonSheet(BuildContext context, Person person, {bool isNew = false}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Brand.paper,
    isScrollControlled: true,
    builder: (_) => _PersonEditor(person: person, isNew: isNew),
  );
}

class _PersonEditor extends StatefulWidget {
  final Person person;
  final bool isNew;
  const _PersonEditor({required this.person, required this.isNew});
  @override
  State<_PersonEditor> createState() => _PersonEditorState();
}

class _PersonEditorState extends State<_PersonEditor> {
  late final TextEditingController _name =
      TextEditingController(text: widget.person.name);
  final _dislike = TextEditingController();
  late final List<String> _diets = [...widget.person.diets];
  late final List<String> _dislikes = [...widget.person.dislikes];
  late int _spice = widget.person.spice;
  late int _color = widget.person.color;

  static const _dietOptions = [
    'Vegetarian', 'Vegan', 'Gluten-free', 'Dairy-free', 'Nut-free'
  ];

  @override
  void dispose() {
    _name.dispose();
    _dislike.dispose();
    super.dispose();
  }

  void _save() {
    final n = _name.text.trim();
    if (n.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Give them a name')));
      return;
    }
    widget.person
      ..name = n
      ..diets = _diets
      ..spice = _spice
      ..dislikes = _dislikes
      ..color = _color;
    store.savePerson(widget.person);
    Navigator.pop(context);
  }

  void _addDislike(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return;
    if (!_dislikes.any((e) => e.toLowerCase() == t.toLowerCase())) {
      setState(() => _dislikes.add(t));
    }
    _dislike.clear();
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
                Text(widget.isNew ? 'Add a person' : 'Edit person',
                    style: TextStyle(
                        fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
                const SizedBox(height: 14),
                Row(children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: personColor(_color),
                    child: Text(
                        _name.text.trim().isEmpty
                            ? '?'
                            : _name.text.trim()[0].toUpperCase(),
                        style: const TextStyle(
                            color: Colors.white,
                            fontFamily: Brand.displayFace,
                            fontSize: 20)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _name,
                      autofocus: widget.isNew,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 18),
                      decoration: InputDecoration(
                        hintText: 'Name',
                        filled: true,
                        fillColor: Brand.wash,
                        isDense: true,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                _label('Colour'),
                Wrap(spacing: 10, children: [
                  for (var i = 0; i < personColors.length; i++)
                    GestureDetector(
                      onTap: () => setState(() => _color = i),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: personColor(i),
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: _color == i ? Brand.ink : Colors.transparent,
                              width: 2.5),
                        ),
                      ),
                    ),
                ]),
                const SizedBox(height: 16),
                _label('Diets & allergies'),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final d in _dietOptions)
                    FilterChip(
                      label: Text(d),
                      selected: _diets.contains(d),
                      showCheckmark: false,
                      backgroundColor: Brand.wash,
                      selectedColor: Brand.leaf,
                      side: BorderSide(color: Brand.rule),
                      labelStyle: TextStyle(
                          color: _diets.contains(d) ? Colors.white : Brand.ink,
                          fontSize: 13),
                      onSelected: (on) => setState(
                          () => on ? _diets.add(d) : _diets.remove(d)),
                    ),
                ]),
                const SizedBox(height: 16),
                _label('Spice tolerance'),
                Row(children: [
                  for (var i = 0; i < 5; i++)
                    GestureDetector(
                      onTap: () =>
                          setState(() => _spice = (_spice == i + 1) ? i : i + 1),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Opacity(
                            opacity: i < _spice ? 1 : 0.25,
                            child: const Text('🌶️',
                                style: TextStyle(fontSize: 26))),
                      ),
                    ),
                  const SizedBox(width: 8),
                  Text(_spice == 0 ? 'no spice' : (_spice == 5 ? 'anything' : '$_spice'),
                      style: TextStyle(color: Brand.muted)),
                ]),
                const SizedBox(height: 16),
                _label('Dislikes'),
                if (_dislikes.isNotEmpty)
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final d in _dislikes)
                      Chip(
                        label: Text(d),
                        backgroundColor: Brand.chili.withValues(alpha: 0.1),
                        labelStyle: TextStyle(color: Brand.chili, fontSize: 13),
                        deleteIconColor: Brand.chili,
                        onDeleted: () => setState(() => _dislikes.remove(d)),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                  ]),
                TextField(
                  controller: _dislike,
                  textInputAction: TextInputAction.done,
                  onSubmitted: _addDislike,
                  decoration: InputDecoration(
                    hintText: 'e.g. cilantro, mushrooms',
                    isDense: true,
                    filled: true,
                    fillColor: Brand.wash,
                    suffixIcon: IconButton(
                        icon: Icon(Icons.add, color: Brand.leaf),
                        onPressed: () => _addDislike(_dislike.text)),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 18),
                Row(children: [
                  if (!widget.isNew)
                    TextButton.icon(
                      onPressed: () async {
                        final yes = await confirmDestructive(context,
                            title: 'Remove this person?',
                            message:
                                "They'll be taken off every planned meal they "
                                'were down to eat.',
                            confirmLabel: 'Remove');
                        if (!yes || !context.mounted) return;
                        store.deletePerson(widget.person.id);
                        Navigator.pop(context);
                      },
                      icon: Icon(Icons.delete_outline, color: Brand.chili),
                      label: Text('Remove', style: TextStyle(color: Brand.chili)),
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

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t.toUpperCase(),
            style: TextStyle(
                fontSize: 11,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
                color: Brand.leaf)),
      );
}
