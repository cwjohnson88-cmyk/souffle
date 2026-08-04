import 'dart:convert';
import 'dart:math' as math;
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'format.dart';
import 'image_pick.dart';
import 'models.dart';
import 'store.dart';

// The Cellar palette, matching the app.
const PdfColor _leaf = PdfColor.fromInt(0xFF1B3021);
const PdfColor _gold = PdfColor.fromInt(0xFF8A6A2E); // word brass
const PdfColor _brass = PdfColor.fromInt(0xFFB08D3F); // rules
const PdfColor _ink = PdfColor.fromInt(0xFF1B211C);
const PdfColor _muted = PdfColor.fromInt(0xFF5C6157);

/// Reveal a saved file in the OS file manager (desktop only, best-effort).
Future<void> revealInFolder(String path) async {
  try {
    if (Platform.isWindows) {
      await Process.run('explorer.exe', ['/select,', path]);
    } else if (Platform.isMacOS) {
      await Process.run('open', ['-R', path]);
    } else if (Platform.isLinux) {
      await Process.run('xdg-open', [File(path).parent.path]);
    }
  } catch (_) {
    // best effort — the snackbar already told them the full path
  }
}

/// A filename-safe slug so two invoices never overwrite each other.
String _slug(String s) {
  final t = s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return t.isEmpty ? 'souffle' : (t.length > 40 ? t.substring(0, 40) : t);
}

/// Hand a finished file to the user.
///
/// Mobile opens the share sheet. Desktop opens a real Save dialog — the
/// Windows share flyout has no "save to disk", so without this every export
/// ended up stranded in %TEMP% with no way to reach it.
///
/// Returns the saved path on desktop, null on mobile (or if cancelled).
Future<String?> _deliver(File f, String subject, String fileName) async {
  if (isDesktop) {
    final dest = await FilePicker.platform.saveFile(
      dialogTitle: 'Save $subject',
      fileName: fileName,
    );
    if (dest == null) return null; // cancelled
    await f.copy(dest);
    return dest;
  }
  await Share.shareXFiles([XFile(f.path)], subject: subject);
  return null;
}

/// Export EVERYTHING the user has created as a JSON backup: recipes, kitchen
/// kit, recipe books, household, catering events, menus, price book, clients,
/// overhead & business settings, meal plan, shopping list, favourites, notes.
///
/// Returns the saved path on desktop, null on mobile.
Future<String?> exportJson() async {
  final data = const JsonEncoder.withIndent('  ').convert({
    'app': 'Soufflé',
    'version': 2,
    'exported': DateTime.now().toIso8601String(),
    ...store.exportAll(),
  });
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/souffle_backup.json');
  await f.writeAsString(data);
  return _deliver(f, 'Soufflé backup', 'souffle_backup.json');
}

/// Merge a previously-exported backup back in. Records with an id we already
/// have are replaced; new ones are added. Returns per-section counts.
/// Reads both v2 (everything) and v1 (recipes + products only) backups.
Map<String, int> importJson(String jsonStr) {
  final data = jsonDecode(jsonStr) as Map;
  if (data['recipes'] == null &&
      data['events'] == null &&
      data['clients'] == null &&
      data['products'] == null) {
    throw const FormatException('That file is not a Soufflé backup');
  }
  return store.importAll(data);
}

/// Let the user pick a previously-exported backup file and merge it in (move
/// everything to a new device). Returns per-section counts, or null if they
/// cancelled. Throws on an unreadable/invalid file.
Future<Map<String, int>?> restoreFromBackup() async {
  final res = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['json'],
    withData: true,
  );
  if (res == null || res.files.isEmpty) return null;
  final f = res.files.single;
  String content;
  if (f.bytes != null) {
    content = utf8.decode(f.bytes!);
  } else if (f.path != null) {
    content = await File(f.path!).readAsString();
  } else {
    throw const FormatException('Could not read the file');
  }
  return importJson(content);
}

/// Export the cookbook as a printable PDF and open the share sheet.
Future<String?> exportPdf() async {
  final doc = pw.Document(title: 'My Soufflé');
  final recipes = store.recipesByNewest;

  // Cover page.
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    build: (ctx) => pw.Center(
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text('My Cookbook',
              style: pw.TextStyle(
                  fontSize: 40,
                  color: _gold,
                  fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Text('compose to perfection',
              style: pw.TextStyle(
                  fontSize: 15, color: _leaf, fontStyle: pw.FontStyle.italic)),
          pw.SizedBox(height: 24),
          pw.Text('${recipes.length} recipes',
              style: const pw.TextStyle(fontSize: 13, color: _muted)),
          pw.SizedBox(height: 40),
          pw.Text('Made with Soufflé',
              style: const pw.TextStyle(fontSize: 10, color: _muted)),
        ],
      ),
    ),
  ));

  for (final r in recipes) {
    pw.MemoryImage? cover;
    final c = r.coverPhoto;
    if (c != null && File(c).existsSync()) {
      try {
        cover = pw.MemoryImage(File(c).readAsBytesSync());
      } catch (_) {}
    }

    final meta = <String>[];
    if (r.serves != null) meta.add('Serves ${r.serves}');
    if (r.prep != null) meta.add('Prep ${r.prep} min');
    if (r.cook != null) meta.add('Cook ${r.cook} min');
    if (r.heat > 0) meta.add('Heat ${'*' * r.heat}');

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      build: (ctx) => [
        if (r.restaurant.isNotEmpty || r.createdDate.isNotEmpty)
          pw.Text(
              [
                if (r.restaurant.isNotEmpty) r.restaurant,
                if (r.createdDate.isNotEmpty) r.createdDate
              ].join('  ·  '),
              style: const pw.TextStyle(fontSize: 9, color: _muted)),
        pw.SizedBox(height: 4),
        pw.Text(r.name.isEmpty ? 'Untitled' : r.name,
            style: pw.TextStyle(
                fontSize: 26, color: _ink, fontWeight: pw.FontWeight.bold)),
        if (r.subtitle.isNotEmpty) ...[
          pw.SizedBox(height: 2),
          pw.Text(_pdfSafe(r.subtitle),
              style: pw.TextStyle(
                  fontSize: 12,
                  color: _muted,
                  fontStyle: pw.FontStyle.italic)),
        ],
        pw.SizedBox(height: 10),
        if (cover != null) ...[
          pw.ClipRRect(
            horizontalRadius: 8,
            verticalRadius: 8,
            child: pw.Image(cover,
                height: 200,
                width: double.infinity,
                fit: pw.BoxFit.cover),
          ),
          pw.SizedBox(height: 10),
        ],
        if (meta.isNotEmpty)
          pw.Text(meta.join('     '),
              style: pw.TextStyle(fontSize: 10, color: _leaf)),
        if (r.headnote.isNotEmpty) ...[
          pw.SizedBox(height: 10),
          pw.Text(_pdfSafe(r.headnote),
              style: const pw.TextStyle(
                  fontSize: 11, color: _ink, lineSpacing: 3)),
        ],
        if (r.groups.any((g) => g.items.isNotEmpty)) ...[
          pw.SizedBox(height: 16),
          _pdfHeading('INGREDIENTS'),
          pw.SizedBox(height: 4),
          for (final g in r.groups) ...[
            if (g.label != null && g.label!.isNotEmpty)
              pw.Text(g.label!,
                  style: pw.TextStyle(
                      fontSize: 11,
                      color: _leaf,
                      fontWeight: pw.FontWeight.bold)),
            for (final it in g.items)
              pw.Bullet(
                  text: _pdfSafe(it.text),
                  style: const pw.TextStyle(fontSize: 11, color: _ink)),
          ],
        ],
        if (r.method.isNotEmpty) ...[
          pw.SizedBox(height: 14),
          _pdfHeading('METHOD'),
          pw.SizedBox(height: 4),
          for (var i = 0; i < r.method.length; i++)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 20,
                      child: pw.Text('${i + 1}.',
                          style: pw.TextStyle(
                              fontSize: 11,
                              color: _leaf,
                              fontWeight: pw.FontWeight.bold)),
                    ),
                    pw.Expanded(
                      child: pw.Text(_pdfSafe(r.method[i].text),
                          style: const pw.TextStyle(
                              fontSize: 11, color: _ink, lineSpacing: 3)),
                    ),
                  ]),
            ),
        ],
        if (r.notes.isNotEmpty) ...[
          pw.SizedBox(height: 12),
          _pdfHeading('NOTES'),
          pw.SizedBox(height: 4),
          pw.Text(_pdfSafe(r.notes),
              style: const pw.TextStyle(
                  fontSize: 11, color: _ink, lineSpacing: 3)),
        ],
      ],
    ));
  }

  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/souffle_cookbook.pdf');
  await f.writeAsBytes(await doc.save());
  return _deliver(f, 'My Soufflé cookbook', 'souffle_cookbook.pdf');
}

pw.Widget _pdfHeading(String text) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(text,
          style: pw.TextStyle(
              fontSize: _ptLabel,
              letterSpacing: 1.8,
              color: _leaf,
              fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 3),
      pw.Container(height: 0.6, color: _brass),
    ]);

/// Money for the PDFs. Negatives read "-$350" — a client-facing invoice
/// showing "$-2250" for their deposit looks like a typo.
String _money(double v) {
  final neg = v < 0;
  final a = neg ? -v : v;
  final s = a.toStringAsFixed(a == a.roundToDouble() ? 0 : 2);
  final dot = s.indexOf('.');
  final whole = dot < 0 ? s : s.substring(0, dot);
  final rest = dot < 0 ? '' : s.substring(dot);
  final b = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) b.write(',');
    b.write(whole[i]);
  }
  return '${neg ? '-' : ''}\$$b$rest';
}

/// The PDF base font (Helvetica) only covers Latin-1, so unicode fraction and
/// dash glyphs render as tofu. Convert them to ASCII for any recipe text that
/// goes into a PDF ("1⅛" -> "1 1/8", "—" -> "-").
const Map<String, String> _fractionMap = {
  '½': '1/2', '⅓': '1/3', '⅔': '2/3', '¼': '1/4', '¾': '3/4',
  '⅕': '1/5', '⅖': '2/5', '⅗': '3/5', '⅘': '4/5',
  '⅙': '1/6', '⅚': '5/6',
  '⅛': '1/8', '⅜': '3/8', '⅝': '5/8', '⅞': '7/8',
};
String _pdfSafe(String s) {
  var out = s;
  _fractionMap.forEach((uni, ascii) {
    out = out.replaceAllMapped(RegExp('(\\d?)$uni'), (m) {
      final pre = m.group(1) ?? '';
      return pre.isEmpty ? ascii : '$pre $ascii';
    });
  });
  return out.replaceAll('—', '-').replaceAll('–', '-');
}


// ---------------------------------------------------------------- documents
//
// The document system, per the design package: US Letter, Marcellus for
// display and Spectral for text (both embedded so the PDFs read the same
// anywhere), and margins that differ by document on purpose.
//
// Point sizes sit below the 12pt print convention deliberately - these are
// working documents with a lot on a page, and the leading is opened to
// compensate.
const double _inch = 72;
const double _ptBody = 11.25;   // body and table content
const double _ptDetail = 10.5;  // course descriptions, the allergy line
const double _ptFine = 9.75;    // terms, payment details, page footers
const double _ptLabel = 12;     // section labels
const double _ptColHead = 11;   // run-sheet column headers

/// Which lockup a document leads with. Each document uses a different one.
enum _Lockup { stacked, horizontal, mark, wordmark }

class _Brand {
  final pw.Font display, text, italic, bold;
  final pw.MemoryImage mark;
  _Brand(this.display, this.text, this.italic, this.bold, this.mark);
}

_Brand? _brandCache;

Future<_Brand> _brand() async {
  if (_brandCache != null) return _brandCache!;
  Future<pw.Font> f(String p) async => pw.Font.ttf(await rootBundle.load(p));
  final mark = pw.MemoryImage(
      (await rootBundle.load('assets/icon/ic_full.png')).buffer.asUint8List());
  return _brandCache = _Brand(
    await f('fonts/Marcellus-Regular.ttf'),
    await f('fonts/Spectral-Regular.ttf'),
    await f('fonts/Spectral-Italic.ttf'),
    await f('fonts/Spectral-SemiBold.ttf'),
    mark,
  );
}

pw.ThemeData _docTheme(_Brand b) => pw.ThemeData.withFont(
      base: b.text,
      bold: b.bold,
      italic: b.italic,
    ).copyWith(
      defaultTextStyle: pw.TextStyle(
          font: b.text, fontSize: _ptBody, color: _ink, lineSpacing: 2.6),
    );

/// The wordmark, drawn rather than placed: tracked capitals between two
/// hairline rules, exactly as on screen.
pw.Widget _wordmarkPdf(_Brand b,
    {double size = 20, bool tagline = false, PdfColor color = _gold}) {
  final track = size * (size >= 24 ? 0.26 : 0.20);
  // The rule spans the tracked word; the trailing track is trimmed so the
  // word sits optically centred.
  final width = size * 0.78 * 7 + track * 6;
  return pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [
    pw.Container(width: width, height: math.max(size * 0.70 * 0.016, 0.5),
        color: color),
    pw.SizedBox(height: size * 0.30),
    pw.Text('SOUFFLÉ',
        style: pw.TextStyle(
            font: b.display, fontSize: size, letterSpacing: track, color: color)),
    pw.SizedBox(height: size * 0.30),
    pw.Container(width: width, height: math.max(size * 0.70 * 0.016, 0.5),
        color: color),
    if (tagline) ...[
      pw.SizedBox(height: size * 0.125),
      pw.Text('compose to perfection',
          style: pw.TextStyle(
              font: b.italic,
              fontSize: size * 0.40,
              letterSpacing: size * 0.40 * 0.20,
              color: _muted)),
    ],
  ]);
}

/// The masthead for a document. Clear space is one cap height all round.
pw.Widget _lockup(_Brand b, _Lockup kind) {
  switch (kind) {
    case _Lockup.stacked:
      return pw.Center(child: _wordmarkPdf(b, size: 22, tagline: true));
    case _Lockup.horizontal:
      return pw.Row(children: [
        pw.SizedBox(width: 34, height: 34, child: pw.Image(b.mark)),
        pw.SizedBox(width: 12),
        pw.Container(width: 0.6, height: 30, color: _brass),
        pw.SizedBox(width: 12),
        _wordmarkPdf(b, size: 17),
      ]);
    case _Lockup.mark:
      return pw.Center(
          child: pw.SizedBox(width: 46, height: 46, child: pw.Image(b.mark)));
    case _Lockup.wordmark:
      return _wordmarkPdf(b, size: 15);
  }
}

/// US Letter with the margin this document type calls for.
pw.EdgeInsets _margin(_Lockup kind) {
  switch (kind) {
    case _Lockup.stacked:      // proposal
    case _Lockup.horizontal:   // invoice
      return const pw.EdgeInsets.all(0.75 * _inch);
    case _Lockup.mark:         // tasting menu - room for the courses
      return const pw.EdgeInsets.all(1.0 * _inch);
    case _Lockup.wordmark:     // run sheet - buy a line of density
      return const pw.EdgeInsets.all(0.65 * _inch);
  }
}

/// A page footer carrying the fine print size.
pw.Widget _docFooter(pw.Context ctx, String left) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 10),
      child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(left,
                style: const pw.TextStyle(fontSize: _ptFine, color: _muted)),
            pw.Text('${ctx.pageNumber} / ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: _ptFine, color: _muted)),
          ]),
    );


/// Every course actually present on the event, canonical ones in their proper
/// order first, then anything custom in the order it appears.
///
/// The documents used to iterate the canonical list alone, so a dish on a
/// course outside it — a tasting-menu preset, or any course the user named
/// themselves — was silently dropped from the client's proposal and from the
/// kitchen's run sheet.
List<String> _coursesOf(CateringEvent e) {
  final present = <String>[];
  for (final d in e.dishes) {
    if (d.course.isNotEmpty && !present.contains(d.course)) present.add(d.course);
  }
  return [
    ...CateringEvent.courses.where(present.contains),
    ...present.where((c) => !CateringEvent.courses.contains(c)),
  ];
}

/// A client-facing proposal PDF for a catering event: the menu by course and
/// the pricing.
Future<String?> exportEventProposal(CateringEvent e) async {
  final b = await _brand();
  final doc = pw.Document(theme: _docTheme(b), title: e.name);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.letter,
    margin: _margin(_Lockup.stacked),
    footer: (ctx) => _docFooter(ctx, 'Proposal'),
build: (ctx) => [
      _lockup(b, _Lockup.stacked),
      pw.SizedBox(height: 18),
      pw.Text(e.name.isEmpty ? 'Catering Proposal' : e.name,
          style: pw.TextStyle(
              fontSize: 30, color: _gold, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 6),
      pw.Text(
          [
            if (e.date.isNotEmpty) prettyDate(e.date),
            if (e.client.isNotEmpty) e.client,
            if (e.venue.isNotEmpty) e.venue,
            '${e.guests} guests',
          ].join('   ·   '),
          style: const pw.TextStyle(fontSize: 12, color: _muted)),
      pw.Divider(color: _gold, thickness: 1.5),
      pw.SizedBox(height: 12),
      _pdfHeading('MENU'),
      pw.SizedBox(height: 6),
      for (final course in _coursesOf(e))
        if (e.dishesInCourse(course).isNotEmpty) ...[
          pw.SizedBox(height: 8),
          pw.Text(course,
              style: pw.TextStyle(
                  fontSize: 13,
                  color: _leaf,
                  fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 2),
          for (final d in e.dishesInCourse(course))
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 2, left: 8),
              child: pw.Text(store.byId(d.recipeId)?.name ?? 'Dish',
                  style: const pw.TextStyle(fontSize: 12, color: _ink)),
            ),
        ],
      if (e.dietaryCounts.isNotEmpty) ...[
        pw.SizedBox(height: 16),
        _pdfHeading('DIETARY ACCOMMODATIONS'),
        pw.SizedBox(height: 4),
        pw.Text(
            e.dietaryCounts.entries
                .map((x) => '${x.value} ${x.key}')
                .join('   ·   '),
            style: const pw.TextStyle(fontSize: 11, color: _ink)),
      ],
      if (e.pricePerHead > 0) ...[
        pw.SizedBox(height: 20),
        pw.Divider(color: _muted),
        pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('${_money(e.pricePerHead)} per guest × ${e.guests}',
                  style: const pw.TextStyle(fontSize: 12, color: _muted)),
              pw.Text(_money(e.revenue),
                  style: pw.TextStyle(
                      fontSize: 18,
                      color: _leaf,
                      fontWeight: pw.FontWeight.bold)),
            ]),
      ],
      if (e.notes.isNotEmpty) ...[
        pw.SizedBox(height: 20),
        _pdfHeading('NOTES'),
        pw.SizedBox(height: 4),
        pw.Text(e.notes,
            style: const pw.TextStyle(fontSize: 11, color: _ink, lineSpacing: 3)),
      ],
      pw.SizedBox(height: 30),
      pw.Text('Prepared with Soufflé',
          style: const pw.TextStyle(fontSize: 9, color: _muted)),
    ],
  ));
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/${_slug(e.name)}_proposal.pdf');
  await f.writeAsBytes(await doc.save());
  return _deliver(f, '${e.name} — proposal', '${_slug(e.name)}_proposal.pdf');
}

/// A client invoice PDF: the catering charge, payments received, balance due.
Future<String?> exportEventInvoice(CateringEvent e) async {
  final b = await _brand();
  final doc = pw.Document(theme: _docTheme(b), title: '${e.name} invoice');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.letter,
    margin: _margin(_Lockup.horizontal),
    footer: (ctx) => _docFooter(ctx, 'Invoice'),
build: (ctx) => [
      _lockup(b, _Lockup.horizontal),
      pw.SizedBox(height: 18),
      pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('INVOICE',
                style: pw.TextStyle(
                    fontSize: 26, color: _ink, fontWeight: pw.FontWeight.bold)),
            // Billed BY the caterer, not by the software.
            pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
              pw.Text(
                  store.bizName.isEmpty ? 'Your business name' : store.bizName,
                  style: pw.TextStyle(
                      fontSize: 13,
                      color: store.bizName.isEmpty ? _muted : _ink,
                      fontWeight: pw.FontWeight.bold)),
              if (store.bizAddress.isNotEmpty)
                pw.Text(_pdfSafe(store.bizAddress),
                    textAlign: pw.TextAlign.right,
                    style: const pw.TextStyle(
                        fontSize: _ptFine, color: _muted)),
              pw.SizedBox(height: 4),
              pw.Text('Invoice ${store.issueInvoiceNo(e)}',
                  style: const pw.TextStyle(fontSize: _ptFine, color: _muted)),
              pw.Text('Issued ${prettyDate(store.todayIsoLocal())}',
                  style: const pw.TextStyle(fontSize: _ptFine, color: _muted)),
            ]),
          ]),
      pw.SizedBox(height: 4),
      pw.Text(e.name, style: const pw.TextStyle(fontSize: 14, color: _leaf)),
      if (e.client.isNotEmpty)
        pw.Text('Bill to: ${e.client}',
            style: const pw.TextStyle(fontSize: 11, color: _ink)),
      if (e.date.isNotEmpty)
        pw.Text('Event date: ${prettyDate(e.date)}',
            style: const pw.TextStyle(fontSize: 11, color: _muted)),
      pw.Divider(color: _muted),
      pw.SizedBox(height: 6),
      pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Text(
                  'Catering - ${e.guests} guests @ ${_money(e.pricePerHead)}/head',
                  style: const pw.TextStyle(fontSize: 12, color: _ink)),
            ),
            pw.Text(_money(e.revenue),
                style: const pw.TextStyle(fontSize: 12, color: _ink)),
          ]),
      pw.SizedBox(height: 6),
      pw.Divider(color: _muted),
      _invLine('Total', e.revenue, bold: true),
      for (final p in e.payments)
        _invLine(p.label.isEmpty ? 'Payment' : p.label, -p.amount, color: _leaf),
      pw.Divider(color: _muted),
      _invLine('Balance due', e.balanceDue, bold: true),
      pw.SizedBox(height: 20),
      if (store.bizTerms.isNotEmpty) ...[
        _pdfHeading('TERMS'),
        pw.SizedBox(height: 4),
        pw.Text(_pdfSafe(store.bizTerms),
            style: const pw.TextStyle(fontSize: _ptFine, color: _ink)),
      ],
      pw.SizedBox(height: 24),
      pw.Text('Thank you!', style: const pw.TextStyle(fontSize: 11, color: _muted)),
    ],
  ));
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/${_slug(e.name)}_invoice.pdf');
  await f.writeAsBytes(await doc.save());
  return _deliver(f, '${e.name} — invoice', '${_slug(e.name)}_invoice.pdf');
}

pw.Widget _invLine(String label, double value, {bool bold = false, PdfColor? color}) =>
    pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label,
                style: pw.TextStyle(
                    fontSize: bold ? 14 : 12,
                    color: color ?? _ink,
                    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
            pw.Text(_money(value),
                style: pw.TextStyle(
                    fontSize: bold ? 14 : 12,
                    color: color ?? _ink,
                    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          ]),
    );

/// A printable, customer-facing MENU PDF — sections with dish names,
/// descriptions, and prices (or a prix-fixe per-head price). Works as a
/// restaurant menu or a tasting-menu card.
Future<String?> exportMenu(Menu m) async {
  final b = await _brand();
  final doc = pw.Document(theme: _docTheme(b), title: m.name);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.letter,
    margin: _margin(_Lockup.mark),
    footer: (ctx) => _docFooter(ctx, m.name.isEmpty ? 'Menu' : m.name),
build: (ctx) => [
      _lockup(b, _Lockup.mark),
      pw.SizedBox(height: 22),
      pw.Center(
        child: pw.Column(children: [
          pw.Text(m.name.isEmpty ? 'Menu' : m.name,
              style: pw.TextStyle(
                  fontSize: 24, color: _gold, fontWeight: pw.FontWeight.bold)),
          if (m.season.isNotEmpty)
            pw.Text(m.season.toUpperCase(),
                style: const pw.TextStyle(
                    fontSize: 9, color: _muted, letterSpacing: 2)),
        ]),
      ),
      pw.SizedBox(height: 10),
      pw.Divider(color: _gold, thickness: 1),
      for (final c in m.courses) ...[
        pw.SizedBox(height: 12),
        if (c.label.isNotEmpty)
          pw.Center(
            child: pw.Text(c.label.toUpperCase(),
                style: pw.TextStyle(
                    fontSize: 11,
                    letterSpacing: 2,
                    color: _leaf,
                    fontWeight: pw.FontWeight.bold)),
          ),
        pw.SizedBox(height: 4),
        for (final it in c.items)
          _menuLine(store.byId(it.recipeId), it.price),
      ],
      if (m.pricePerHead > 0) ...[
        pw.SizedBox(height: 16),
        pw.Divider(color: _muted),
        pw.Center(
          child: pw.Text('${_money(m.pricePerHead)} per person',
              style: pw.TextStyle(
                  fontSize: 13,
                  color: _leaf,
                  fontWeight: pw.FontWeight.bold)),
        ),
      ],
      if (m.notes.isNotEmpty) ...[
        pw.SizedBox(height: 14),
        pw.Text(_pdfSafe(m.notes),
            style: const pw.TextStyle(
                fontSize: 9, color: _muted, fontStyle: pw.FontStyle.italic)),
      ],
    ],
  ));
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/menu.pdf');
  await f.writeAsBytes(await doc.save());
  return _deliver(f, m.name.isEmpty ? 'Menu' : m.name, '${_slug(m.name.isEmpty ? "menu" : m.name)}.pdf');
}

pw.Widget _menuLine(Recipe? r, double price) {
  final name = r?.name.isEmpty ?? true ? 'Dish' : r!.name;
  final desc = r?.subtitle ?? '';
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 6),
    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Text(_pdfSafe(name),
                  style: pw.TextStyle(
                      fontSize: 12,
                      color: _ink,
                      fontWeight: pw.FontWeight.bold)),
            ),
            if (price > 0)
              pw.Text(_money(price),
                  style: const pw.TextStyle(fontSize: 12, color: _ink)),
          ]),
      if (desc.isNotEmpty)
        pw.Text(_pdfSafe(desc),
            style: const pw.TextStyle(
                fontSize: 9.5, color: _muted, fontStyle: pw.FontStyle.italic)),
    ]),
  );
}

/// A day-of RUN SHEET PDF: the timeline (tasks by phase), staff, and menu —
/// what the team works off on the day.
Future<String?> exportEventRunSheet(CateringEvent e) async {
  final b = await _brand();
  final doc = pw.Document(theme: _docTheme(b), title: '${e.name} run sheet');
  // group tasks by phase in order
  final byPhase = <String, List<EventTask>>{};
  for (final t in e.tasks) {
    final key =
        CateringEvent.taskPhases.contains(t.when) ? t.when : 'Other';
    byPhase.putIfAbsent(key, () => []).add(t);
  }
  final phaseOrder = [...CateringEvent.taskPhases, 'Other'];

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.letter,
    margin: _margin(_Lockup.wordmark),
    footer: (ctx) => _docFooter(ctx, 'Run sheet'),
build: (ctx) => [
      _lockup(b, _Lockup.wordmark),
      pw.SizedBox(height: 18),
      pw.Text('RUN SHEET',
          style: pw.TextStyle(
              fontSize: 24, color: _ink, fontWeight: pw.FontWeight.bold)),
      pw.Text(e.name.isEmpty ? 'Event' : e.name,
          style: const pw.TextStyle(fontSize: 14, color: _leaf)),
      pw.Text(
          [
            if (e.date.isNotEmpty) prettyDate(e.date),
            '${e.guests} guests',
            if (e.venue.isNotEmpty) e.venue,
            if (e.client.isNotEmpty) 'Client: ${e.client}',
          ].join('  ·  '),
          style: const pw.TextStyle(fontSize: 11, color: _muted)),
      pw.Divider(color: _muted),

      if (e.staff.isNotEmpty) ...[
        pw.SizedBox(height: 6),
        if (e.clientId.isNotEmpty &&
            (store.clientById(e.clientId)?.allergies.isNotEmpty ?? false)) ...[
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.red800, width: 1.5),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('ALLERGIES',
                    style: pw.TextStyle(
                        fontSize: 11,
                        letterSpacing: 1,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.red800)),
                pw.SizedBox(height: 4),
                pw.Text(
                    _pdfSafe(store.clientById(e.clientId)!.allergies.join('  -  ')),
                    style: pw.TextStyle(
                        fontSize: _ptDetail, fontWeight: pw.FontWeight.bold)),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
        ],
        _pdfHeading('STAFF'),
        pw.SizedBox(height: 2),
        for (final s in e.staff)
          pw.Bullet(
              text: '${s.count} x ${_pdfSafe(s.role)}'
                  '${s.hours > 0 ? ' (${s.hours == s.hours.roundToDouble() ? s.hours.toInt() : s.hours}h)' : ''}',
              style: const pw.TextStyle(fontSize: 11, color: _ink)),
      ],

      pw.SizedBox(height: 10),
      _pdfHeading('MENU'),
      pw.SizedBox(height: 2),
      for (final course in _coursesOf(e))
        if (e.dishesInCourse(course).isNotEmpty) ...[
          pw.SizedBox(height: 4),
          pw.Text(course,
              style: pw.TextStyle(
                  fontSize: 12,
                  color: _leaf,
                  fontWeight: pw.FontWeight.bold)),
          for (final d in e.dishesInCourse(course))
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 8, bottom: 1),
              child: pw.Text(
                  '${_pdfSafe(store.byId(d.recipeId)?.name ?? "Dish")}  -  ${d.servings} servings',
                  style: const pw.TextStyle(fontSize: 11, color: _ink)),
            ),
        ],

      pw.SizedBox(height: 12),
      _pdfHeading('TIMELINE'),
      if (e.tasks.isEmpty)
        pw.Text('  (no tasks added)',
            style: const pw.TextStyle(fontSize: 10, color: _muted))
      else
        for (final phase in phaseOrder)
          if (byPhase[phase] != null) ...[
            pw.SizedBox(height: 6),
            pw.Text(phase.toUpperCase(),
                style: pw.TextStyle(
                    fontSize: _ptColHead,
                    letterSpacing: 1.4,
                    color: _leaf,
                    fontWeight: pw.FontWeight.bold)),
            for (final t in byPhase[phase]!)
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 4, bottom: 1),
                child: pw.Text('[ ]  ${_pdfSafe(t.text)}',
                    style: const pw.TextStyle(fontSize: 11, color: _ink)),
              ),
          ],
    ],
  ));

  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/${_slug(e.name)}_runsheet.pdf');
  await f.writeAsBytes(await doc.save());
  return _deliver(f, '${e.name} — run sheet', '${_slug(e.name)}_run_sheet.pdf');
}

/// A kitchen shopping list PDF for a whole event, scaled to the guest count and
/// grouped by aisle.
Future<String?> exportEventShopping(CateringEvent e) async {
  final aisles = store.eventShoppingByAisle(e);
  final doc = pw.Document(title: '${e.name} shopping');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(40),
    build: (ctx) => [
      pw.Text('Shopping - ${e.name.isEmpty ? "Event" : e.name}',
          style: pw.TextStyle(
              fontSize: 22, color: _ink, fontWeight: pw.FontWeight.bold)),
      pw.Text('${e.guests} guests · ${e.dishes.length} dishes',
          style: const pw.TextStyle(fontSize: 11, color: _muted)),
      pw.SizedBox(height: 12),
      for (final entry in aisles.entries) ...[
        pw.SizedBox(height: 8),
        pw.Text(entry.key.toUpperCase(),
            style: pw.TextStyle(
                fontSize: 11,
                letterSpacing: 1,
                color: _leaf,
                fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        for (final it in entry.value)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2, left: 4),
            child: pw.Row(children: [
              pw.Text('[ ]  ', style: const pw.TextStyle(fontSize: 11)),
              pw.Expanded(
                child: pw.Text(_pdfSafe(it.text),
                    style: const pw.TextStyle(fontSize: 11, color: _ink)),
              ),
              pw.Text(it.from,
                  style: const pw.TextStyle(fontSize: 9, color: _muted)),
            ]),
          ),
      ],
    ],
  ));
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/${_slug(e.name)}_shopping.pdf');
  await f.writeAsBytes(await doc.save());
  return _deliver(f, '${e.name} — shopping list', '${_slug(e.name)}_shopping.pdf');
}
