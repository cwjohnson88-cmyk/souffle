import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../brand.dart';
import '../format.dart';
import '../models.dart';
import '../store.dart';
import 'events_screen.dart';
import 'people_screen.dart' show personColors, personColor;

/// A round avatar with a client's initial, in their colour.
class ClientAvatar extends StatelessWidget {
  final Client client;
  final double size;
  const ClientAvatar(this.client, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: size / 2,
        backgroundColor: personColor(client.color),
        child: Text(client.initial,
            style: TextStyle(
                color: Colors.white,
                fontFamily: Brand.displayFace,
                fontSize: size * 0.42,
                fontWeight: FontWeight.w600)),
      );
}

const _months = [
  '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

/// Format an ISO yyyy-MM-dd as "Mar 14, 2026". Returns '' for empty/bad input.
String prettyDate(String iso) {
  final p = iso.split('-');
  if (p.length != 3) return '';
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (y == null || m == null || d == null || m < 1 || m > 12) return iso;
  return '${_months[m]} $d, $y';
}

String _todayIso() => DateTime.now().toIso8601String().split('T').first;

/// "Clients" — a light CRM for catering & private-chef clients: contact
/// details, a saved dietary/preference profile, and their booking history.
class ClientsScreen extends StatelessWidget {
  const ClientsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clients',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 22)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.leafFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add client'),
        onPressed: () => editClientSheet(context, store.newClient(), isNew: true),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.clients.isEmpty) return _empty();
          return ListView(
            padding: const EdgeInsets.only(bottom: 96, top: 4),
            children: [
              for (final c in store.clientsSorted) _tile(context, c),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, Client c) {
    final events = store.eventsForClient(c.id);
    final next = events
        .where((e) => e.date.isEmpty || e.date.compareTo(_todayIso()) >= 0)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final bits = <String>[
      c.kind,
      if (c.allergies.isNotEmpty) '⚠ ${c.allergies.length} allerg${c.allergies.length == 1 ? "y" : "ies"}',
      if (events.isNotEmpty) '${events.length} booking${events.length == 1 ? "" : "s"}',
    ];
    return ListTile(
      leading: ClientAvatar(c, size: 46),
      title: Text(c.name.isEmpty ? 'Unnamed' : c.name,
          style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 17)),
      subtitle: Text(bits.join(' · '),
          style: TextStyle(color: Brand.muted, fontSize: 12.5)),
      trailing: next.isNotEmpty && next.first.date.isNotEmpty
          ? Text(prettyDate(next.first.date),
              style: TextStyle(color: Brand.leaf, fontSize: 12))
          : Icon(Icons.chevron_right, color: Brand.muted),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ClientDetailScreen(c.id))),
    );
  }

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.badge_outlined, size: 54, color: Brand.muted),
            const SizedBox(height: 14),
            Text('No clients yet',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
            const SizedBox(height: 8),
            Text(
              'Add the people and companies you cook for — their contact details, '
              'dietary needs and allergies, preferences, and every booking. '
              'Perfect for a private chef tracking one VIP client, or a caterer '
              'juggling many.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
          ]),
        ),
      );
}

/// A client's full profile: contact, dietary/safety, preferences, and their
/// booking + meal history (every linked event, newest first).
class ClientDetailScreen extends StatelessWidget {
  final String clientId;
  const ClientDetailScreen(this.clientId, {super.key});

  Future<void> _launch(BuildContext context, String uri) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await launchUrl(Uri.parse(uri),
        mode: LaunchMode.externalApplication);
    if (!ok) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't open that")));
    }
  }

  void _newBooking(BuildContext context, Client c) {
    final e = store.newEvent()
      ..client = c.name
      ..clientId = c.id
      ..name = '${c.name} — booking';
    // seed the guest dietary tally so the kitchen sees the client's needs
    for (final d in c.diets) {
      e.dietaryCounts[d] = e.guests;
    }
    store.saveEvent(e);
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => EventDetailScreen(e.id)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final c = store.clientById(clientId);
          if (c == null) {
            return const Scaffold(body: Center(child: Text('Client removed')));
          }
          final events = store.eventsForClient(c.id);
          final today = _todayIso();
          final upcoming = events
              .where((e) => e.date.isEmpty || e.date.compareTo(today) >= 0)
              .toList()
            ..sort((a, b) => a.date.compareTo(b.date));
          final past = events
              .where((e) => e.date.isNotEmpty && e.date.compareTo(today) < 0)
              .toList();
          return CustomScrollView(slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: Brand.paper,
              foregroundColor: Brand.ink,
              actions: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => editClientSheet(context, c),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      ClientAvatar(c, size: 58),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.name.isEmpty ? 'Unnamed' : c.name,
                                style: const TextStyle(
                                    fontFamily: Brand.displayFace, fontSize: 24)),
                            const SizedBox(height: 2),
                            Text(c.kind,
                                style: TextStyle(
                                    color: Brand.leaf,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ]),
                    const SizedBox(height: 16),

                    // Contact actions
                    if (c.phone.isNotEmpty || c.email.isNotEmpty)
                      Wrap(spacing: 10, runSpacing: 8, children: [
                        if (c.phone.isNotEmpty)
                          _contactBtn(context, Icons.call, 'Call',
                              'tel:${c.phone}'),
                        if (c.phone.isNotEmpty)
                          _contactBtn(context, Icons.sms_outlined, 'Text',
                              'sms:${c.phone}'),
                        if (c.email.isNotEmpty)
                          _contactBtn(context, Icons.mail_outline, 'Email',
                              'mailto:${c.email}'),
                      ]),
                    if (c.address.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(Icons.place_outlined, size: 18, color: Brand.muted),
                        const SizedBox(width: 6),
                        Expanded(
                            child: Text(c.address,
                                style: TextStyle(
                                    color: Brand.inkSoft, height: 1.4))),
                      ]),
                    ],

                    const SizedBox(height: 22),
                    _DietCard(c),

                    if (c.preferences.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      _label('Preferences & notes'),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                            color: Brand.wash,
                            borderRadius: BorderRadius.circular(12)),
                        child: Text(c.preferences,
                            style:
                                TextStyle(color: Brand.inkSoft, height: 1.5)),
                      ),
                    ],
                    if (c.notes.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(c.notes,
                          style: TextStyle(
                              color: Brand.muted,
                              fontSize: 13,
                              height: 1.5,
                              fontStyle: FontStyle.italic)),
                    ],

                    const SizedBox(height: 26),
                    Row(children: [
                      Expanded(child: _label('Bookings & meal history')),
                      TextButton.icon(
                        onPressed: () => _newBooking(context, c),
                        icon: Icon(Icons.add, size: 18, color: Brand.gold),
                        label: Text('New booking',
                            style: TextStyle(color: Brand.gold)),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    if (events.isEmpty)
                      Text('No bookings yet. Tap "New booking" to plan one.',
                          style: TextStyle(color: Brand.muted, fontSize: 13)),
                    if (upcoming.isNotEmpty) ...[
                      _subhead('Upcoming'),
                      for (final e in upcoming) _bookingTile(context, e),
                    ],
                    if (past.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _subhead('Past meals'),
                      for (final e in past) _bookingTile(context, e),
                    ],

                    const SizedBox(height: 26),
                    Center(
                      child: TextButton.icon(
                        onPressed: () => _confirmDelete(context, c),
                        icon: Icon(Icons.delete_outline, color: Brand.chili),
                        label: Text('Delete client',
                            style: TextStyle(color: Brand.chili)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _contactBtn(
          BuildContext context, IconData icon, String label, String uri) =>
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
            foregroundColor: Brand.leaf,
            side: BorderSide(color: Brand.rule),
            visualDensity: VisualDensity.compact),
        onPressed: () => _launch(context, uri),
        icon: Icon(icon, size: 18),
        label: Text(label),
      );

  Widget _bookingTile(BuildContext context, CateringEvent e) {
    final due = e.balanceDue;
    final meta = <String>[
      if (e.date.isNotEmpty) prettyDate(e.date),
      '${e.guests} guests',
      if (e.dishes.isNotEmpty) '${e.dishes.length} dishes',
    ];
    return Card(
      elevation: 0,
      color: Brand.wash,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(e.name.isEmpty ? 'Untitled booking' : e.name,
            style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 16)),
        subtitle: Text(meta.join(' · '),
            style: TextStyle(color: Brand.muted, fontSize: 12.5)),
        trailing: e.revenue > 0
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (due > 0.005)
                    Text('\$${due.toStringAsFixed(0)} due',
                        style: TextStyle(
                            color: Brand.chili,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600))
                  else
                    Text('Paid',
                        style: TextStyle(color: Brand.leaf, fontSize: 12.5)),
                  if (e.depositDue.isNotEmpty && due > 0.005)
                    Text('deposit ${prettyDate(e.depositDue)}',
                        style: TextStyle(color: Brand.muted, fontSize: 10.5)),
                ],
              )
            : Icon(Icons.chevron_right, color: Brand.muted),
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => EventDetailScreen(e.id))),
      ),
    );
  }

  void _confirmDelete(BuildContext context, Client c) {
    showDialog<void>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Delete client?'),
        content: Text(
            '${c.name.isEmpty ? "This client" : c.name} will be removed. Their '
            'bookings stay, but lose the profile link.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              store.deleteClient(c.id);
              Navigator.pop(dctx); // dialog
              Navigator.pop(context); // detail screen
            },
            child: Text('Delete', style: TextStyle(color: Brand.chili)),
          ),
        ],
      ),
    );
  }

  Widget _label(String t) => Text(t.toUpperCase(),
      style: TextStyle(
          fontSize: 11,
          letterSpacing: 1,
          fontWeight: FontWeight.w700,
          color: Brand.leaf));

  Widget _subhead(String t) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 6),
        child: Text(t,
            style: TextStyle(
                color: Brand.muted,
                fontSize: 12,
                fontWeight: FontWeight.w600)),
      );
}

/// The dietary & safety card — allergies get top billing (red), then diets,
/// dislikes, and spice preference.
class _DietCard extends StatelessWidget {
  final Client c;
  const _DietCard(this.c);
  @override
  Widget build(BuildContext context) {
    final empty = c.allergies.isEmpty &&
        c.diets.isEmpty &&
        c.dislikes.isEmpty &&
        c.spice == 5;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Brand.wash, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('DIETARY & SAFETY',
            style: TextStyle(
                fontSize: 11,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
                color: Brand.leaf)),
        const SizedBox(height: 10),
        if (empty)
          Text('No restrictions recorded.',
              style: TextStyle(color: Brand.muted, fontSize: 13)),
        if (c.allergies.isNotEmpty) ...[
          Row(children: [
            Icon(Icons.warning_amber_rounded, size: 18, color: Brand.chili),
            const SizedBox(width: 6),
            Text('Allergies',
                style: TextStyle(
                    color: Brand.chili,
                    fontWeight: FontWeight.w700,
                    fontSize: 13)),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final a in c.allergies)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: Brand.chili.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8)),
                child: Text(a,
                    style: TextStyle(
                        color: Brand.chili,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ),
          ]),
          const SizedBox(height: 12),
        ],
        if (c.diets.isNotEmpty) ...[
          Text('Diet', style: TextStyle(color: Brand.muted, fontSize: 12)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final d in c.diets) _pill(d, Brand.leaf),
          ]),
          const SizedBox(height: 10),
        ],
        if (c.dislikes.isNotEmpty) ...[
          Text('Avoids', style: TextStyle(color: Brand.muted, fontSize: 12)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final d in c.dislikes) _pill(d, Brand.inkSoft),
          ]),
          const SizedBox(height: 10),
        ],
        if (c.spice < 5)
          Text('Spice: ${c.spice == 0 ? "none" : "up to ${c.spice}🌶"}',
              style: TextStyle(color: Brand.inkSoft, fontSize: 13)),
      ]),
    );
  }

  Widget _pill(String t, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(8)),
        child: Text(t, style: TextStyle(color: color, fontSize: 13)),
      );
}

// ------------------------- editor -------------------------

void editClientSheet(BuildContext context, Client client, {bool isNew = false}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Brand.paper,
    isScrollControlled: true,
    builder: (_) => _ClientEditor(client: client, isNew: isNew),
  );
}

class _ClientEditor extends StatefulWidget {
  final Client client;
  final bool isNew;
  const _ClientEditor({required this.client, required this.isNew});
  @override
  State<_ClientEditor> createState() => _ClientEditorState();
}

class _ClientEditorState extends State<_ClientEditor> {
  late final _name = TextEditingController(text: widget.client.name);
  late final _phone = TextEditingController(text: widget.client.phone);
  late final _email = TextEditingController(text: widget.client.email);
  late final _address = TextEditingController(text: widget.client.address);
  late final _prefs = TextEditingController(text: widget.client.preferences);
  late final _notes = TextEditingController(text: widget.client.notes);
  final _allergy = TextEditingController();
  final _dislike = TextEditingController();
  late String _kind = widget.client.kind;
  late final List<String> _diets = [...widget.client.diets];
  late final List<String> _allergies = [...widget.client.allergies];
  late final List<String> _dislikes = [...widget.client.dislikes];
  late int _spice = widget.client.spice;
  late int _color = widget.client.color;

  static const _dietOptions = [
    'Vegetarian', 'Vegan', 'Gluten-free', 'Dairy-free', 'Nut-free', 'Pescatarian', 'Halal', 'Kosher'
  ];

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _address, _prefs, _notes, _allergy, _dislike]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final n = _name.text.trim();
    if (n.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Give the client a name')));
      return;
    }
    widget.client
      ..name = n
      ..phone = _phone.text.trim()
      ..email = _email.text.trim()
      ..address = _address.text.trim()
      ..kind = _kind
      ..diets = _diets
      ..allergies = _allergies
      ..dislikes = _dislikes
      ..spice = _spice
      ..preferences = _prefs.text.trim()
      ..notes = _notes.text.trim()
      ..color = _color;
    store.saveClient(widget.client);
    Navigator.pop(context);
  }

  void _addTo(List<String> list, TextEditingController ctrl, String raw) {
    final t = raw.trim();
    if (t.isEmpty) return;
    if (!list.any((e) => e.toLowerCase() == t.toLowerCase())) {
      setState(() => list.add(t));
    }
    ctrl.clear();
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
              Text(widget.isNew ? 'Add a client' : 'Edit client',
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
                Expanded(child: _field(_name, 'Name', autofocus: widget.isNew,
                    caps: TextCapitalization.words,
                    onChanged: (_) => setState(() {}))),
              ]),
              const SizedBox(height: 14),
              _label('Type'),
              Wrap(spacing: 8, children: [
                for (final k in Client.kinds)
                  ChoiceChip(
                    label: Text(k),
                    selected: _kind == k,
                    showCheckmark: false,
                    backgroundColor: Brand.wash,
                    selectedColor: Brand.leaf,
                    side: BorderSide(color: Brand.rule),
                    labelStyle: TextStyle(
                        color: _kind == k ? Colors.white : Brand.ink,
                        fontSize: 13),
                    onSelected: (_) => setState(() => _kind = k),
                  ),
              ]),
              const SizedBox(height: 14),
              _label('Colour'),
              Wrap(spacing: 10, children: [
                for (var i = 0; i < personColors.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => _color = i),
                    child: Container(
                      width: 32,
                      height: 32,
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
              _label('Contact'),
              _field(_phone, 'Phone', keyboard: TextInputType.phone),
              const SizedBox(height: 8),
              _field(_email, 'Email', keyboard: TextInputType.emailAddress),
              const SizedBox(height: 8),
              _field(_address, 'Address', caps: TextCapitalization.words),
              const SizedBox(height: 16),
              _label('Diet'),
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
                    onSelected: (on) =>
                        setState(() => on ? _diets.add(d) : _diets.remove(d)),
                  ),
              ]),
              const SizedBox(height: 16),
              _label('Allergies'),
              _chips(_allergies, Brand.chili),
              _addField(_allergy, 'e.g. shellfish, peanuts',
                  (v) => _addTo(_allergies, _allergy, v)),
              const SizedBox(height: 16),
              _label('Dislikes / avoids'),
              _chips(_dislikes, Brand.inkSoft),
              _addField(_dislike, 'e.g. cilantro, offal',
                  (v) => _addTo(_dislikes, _dislike, v)),
              const SizedBox(height: 16),
              _label('Spice preference'),
              Row(children: [
                for (var i = 0; i < 5; i++)
                  GestureDetector(
                    onTap: () =>
                        setState(() => _spice = (_spice == i + 1) ? i : i + 1),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Opacity(
                          opacity: i < _spice ? 1 : 0.25,
                          child: const Text('🌶️', style: TextStyle(fontSize: 24))),
                    ),
                  ),
                const SizedBox(width: 8),
                Text(
                    _spice == 0 ? 'no spice' : (_spice == 5 ? 'anything' : '$_spice'),
                    style: TextStyle(color: Brand.muted)),
              ]),
              const SizedBox(height: 16),
              _label('Preferences & notes'),
              _field(_prefs, 'Likes, favourite dishes, service notes…',
                  lines: 3, caps: TextCapitalization.sentences),
              const SizedBox(height: 8),
              _field(_notes, 'Private notes', lines: 2,
                  caps: TextCapitalization.sentences),
              const SizedBox(height: 18),
              Row(children: [
                if (!widget.isNew)
                  TextButton.icon(
                    onPressed: () async {
                      final yes = await confirmDestructive(context,
                          title: 'Delete this client?',
                          message:
                              'Their contact details, dietary profile and '
                              'preferences will be removed. Their bookings '
                              'stay, but lose the profile link.');
                      if (!yes || !context.mounted) return;
                      store.deleteClient(widget.client.id);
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _chips(List<String> list, Color color) => list.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Wrap(spacing: 8, runSpacing: 4, children: [
            for (final d in list)
              Chip(
                label: Text(d),
                backgroundColor: color.withValues(alpha: 0.1),
                labelStyle: TextStyle(color: color, fontSize: 13),
                deleteIconColor: color,
                onDeleted: () => setState(() => list.remove(d)),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
          ]),
        );

  Widget _addField(
          TextEditingController ctrl, String hint, void Function(String) add) =>
      TextField(
        controller: ctrl,
        textInputAction: TextInputAction.done,
        onSubmitted: add,
        decoration: InputDecoration(
          hintText: hint,
          isDense: true,
          filled: true,
          fillColor: Brand.wash,
          suffixIcon: IconButton(
              icon: Icon(Icons.add, color: Brand.leaf),
              onPressed: () => add(ctrl.text)),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none),
        ),
      );

  Widget _field(TextEditingController ctrl, String hint,
          {bool autofocus = false,
          int lines = 1,
          TextInputType? keyboard,
          TextCapitalization caps = TextCapitalization.none,
          void Function(String)? onChanged}) =>
      TextField(
        controller: ctrl,
        autofocus: autofocus,
        maxLines: lines,
        keyboardType: keyboard,
        textCapitalization: caps,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 15),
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
