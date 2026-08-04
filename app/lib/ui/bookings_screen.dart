import 'package:flutter/material.dart';
import '../brand.dart';
import '../models.dart';
import '../store.dart';
import 'clients_screen.dart' show prettyDate;
import 'events_screen.dart';

const _monthsFull = [
  '', 'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
const _monthsAbbr = [
  '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

String _todayIso() => DateTime.now().toIso8601String().split('T').first;

String _monthLabel(String iso) {
  final p = iso.split('-');
  if (p.length < 2) return 'Undated';
  final m = int.tryParse(p[1]);
  if (m == null || m < 1 || m > 12) return 'Undated';
  return '${_monthsFull[m]} ${p[0]}';
}

/// "Bookings" — an agenda calendar of every catering event across all clients,
/// grouped by month, with deposit-due reminders and balance flags.
class BookingsScreen extends StatelessWidget {
  const BookingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bookings',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 22)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.leafFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New event'),
        onPressed: () async {
          final e = store.newEvent();
          final ok = await showEventEdit(context, e, isNew: true);
          if (ok == true && context.mounted) {
            Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => EventDetailScreen(e.id)));
          }
        },
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.events.isEmpty) return _empty();
          final today = _todayIso();
          final all = store.eventsByDate; // ascending by date
          final upcoming = all
              .where((e) => e.date.isEmpty || e.date.compareTo(today) >= 0)
              .toList();
          final past = all
              .where((e) => e.date.isNotEmpty && e.date.compareTo(today) < 0)
              .toList()
              .reversed
              .toList();

          // deposits due within 30 days and still owing
          final dueSoon = <CateringEvent>[];
          for (final e in store.events) {
            if (e.depositDue.isEmpty || e.balanceDue <= 0.005) continue;
            final d = DateTime.tryParse(e.depositDue);
            if (d == null) continue;
            final days = d.difference(DateTime.parse(today)).inDays;
            if (days <= 30) dueSoon.add(e);
          }
          dueSoon.sort((a, b) => a.depositDue.compareTo(b.depositDue));

          return ListView(
            padding: const EdgeInsets.only(bottom: 96, top: 4),
            children: [
              if (dueSoon.isNotEmpty) _depositBanner(dueSoon),
              ..._section(context, 'Upcoming', upcoming),
              ..._section(context, 'Past', past),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _section(
      BuildContext context, String title, List<CateringEvent> events) {
    if (events.isEmpty) return [];
    final out = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 2),
        child: Text(title.toUpperCase(),
            style: TextStyle(
                fontSize: 11,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
                color: Brand.leaf)),
      ),
    ];
    String? curMonth;
    for (final e in events) {
      final m = e.date.isEmpty ? 'No date set' : _monthLabel(e.date);
      if (m != curMonth) {
        curMonth = m;
        out.add(Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Text(m,
              style: TextStyle(
                  color: Brand.muted, fontSize: 12, fontWeight: FontWeight.w600)),
        ));
      }
      out.add(_eventTile(context, e));
    }
    return out;
  }

  Widget _eventTile(BuildContext context, CateringEvent e) {
    final client = e.clientId.isNotEmpty ? store.clientById(e.clientId) : null;
    final due = e.balanceDue;
    final depoDue = e.depositDue.isNotEmpty && due > 0.005;
    final who = client?.name ?? (e.client.isNotEmpty ? e.client : null);
    final meta = <String>[
      ?who,
      '${e.guests} guests',
      if (e.dishes.isNotEmpty) '${e.dishes.length} dishes',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Material(
        color: Brand.wash,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => EventDetailScreen(e.id))),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              _dayBadge(e.date),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.name.isEmpty ? 'Untitled event' : e.name,
                        style:
                            const TextStyle(fontFamily: Brand.displayFace, fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(meta.join(' · '),
                        style: TextStyle(color: Brand.muted, fontSize: 12.5)),
                    if (depoDue)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(children: [
                          Icon(Icons.payments_outlined,
                              size: 13, color: Brand.gold),
                          const SizedBox(width: 4),
                          Text('Deposit due ${prettyDate(e.depositDue)}',
                              style: TextStyle(
                                  color: Brand.gold,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600)),
                        ]),
                      ),
                  ],
                ),
              ),
              if (e.revenue > 0)
                Text(due > 0.005 ? '\$${due.toStringAsFixed(0)} due' : 'Paid',
                    style: TextStyle(
                        color: due > 0.005 ? Brand.chili : Brand.leaf,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _dayBadge(String iso) {
    final p = iso.split('-');
    final ok = p.length == 3;
    final m = ok ? int.tryParse(p[1]) : null;
    final abbr = (m != null && m >= 1 && m <= 12) ? _monthsAbbr[m] : 'TBD';
    final day = ok ? (int.tryParse(p[2])?.toString() ?? '') : '';
    return Container(
      width: 50,
      height: 52,
      decoration: BoxDecoration(
          color: Brand.leaf.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10)),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(abbr.toUpperCase(),
            style: TextStyle(
                color: Brand.leaf, fontSize: 10, fontWeight: FontWeight.w700)),
        Text(day.isEmpty ? '·' : day,
            style: TextStyle(
                color: Brand.ink,
                fontFamily: Brand.displayFace,
                fontSize: 19,
                height: 1.0)),
      ]),
    );
  }

  Widget _depositBanner(List<CateringEvent> due) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Brand.gold.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Brand.gold.withValues(alpha: 0.4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.notifications_active_outlined, size: 18, color: Brand.gold),
          const SizedBox(width: 8),
          Text('Deposits due soon',
              style:
                  TextStyle(color: Brand.gold, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        for (final e in due)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
                '• ${e.name.isEmpty ? "Untitled" : e.name} — '
                '${prettyDate(e.depositDue)} (\$${e.balanceDue.toStringAsFixed(0)})',
                style: TextStyle(color: Brand.inkSoft, fontSize: 13)),
          ),
      ]),
    );
  }

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.event_note_outlined, size: 54, color: Brand.muted),
            const SizedBox(height: 14),
            Text('No bookings yet',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 20, color: Brand.ink)),
            const SizedBox(height: 8),
            Text(
              'Every catering event and private-chef booking shows up here on a '
              'calendar, grouped by month, with deposit-due reminders.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, height: 1.5),
            ),
          ]),
        ),
      );
}
