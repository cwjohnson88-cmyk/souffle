import 'dart:io';
import 'package:share_plus/share_plus.dart';
import 'models.dart';
import 'repo.dart';

/// The full recipe as shareable plain text.
String buildShareText(Recipe r) {
  final b = StringBuffer();
  b.writeln(r.name.isEmpty ? 'Recipe' : r.name);
  if (r.subtitle.isNotEmpty) b.writeln(r.subtitle);
  if (r.restaurant.isNotEmpty) b.writeln('from ${r.restaurant}');
  b.writeln();

  final meta = <String>[];
  if (r.serves != null) meta.add('Serves ${r.serves}');
  if (r.prep != null) meta.add('Prep ${r.prep} min');
  if (r.cook != null) meta.add('Cook ${r.cook} min');
  if (r.heat > 0) meta.add('Heat: ${Repo.I.heatWord(r.heat)}');
  if (meta.isNotEmpty) {
    b.writeln(meta.join('  ·  '));
    b.writeln();
  }

  if (r.headnote.isNotEmpty) {
    b.writeln(r.headnote);
    b.writeln();
  }

  if (r.groups.any((g) => g.items.isNotEmpty)) {
    b.writeln('INGREDIENTS');
    for (final g in r.groups) {
      if (g.label != null && g.label!.isNotEmpty) b.writeln('\n${g.label}');
      for (final it in g.items) {
        b.writeln('• ${it.text}');
      }
    }
    b.writeln();
  }

  if (r.method.isNotEmpty) {
    b.writeln('METHOD');
    for (var i = 0; i < r.method.length; i++) {
      final s = r.method[i];
      final lead = s.lead.isNotEmpty ? '${s.lead} ' : '';
      b.writeln('${i + 1}. $lead${s.text}');
    }
  }

  if (r.notes.isNotEmpty) {
    b.writeln();
    b.writeln('NOTES');
    b.writeln(r.notes);
  }

  b.writeln();
  b.writeln('— made with Tastebook');
  return b.toString();
}

/// The recipe's cover photo as an attachable file, if one exists.
XFile? _recipePhotoFile(Recipe r) {
  final cover = r.coverPhoto;
  if (cover != null && File(cover).existsSync()) {
    return XFile(cover, mimeType: 'image/jpeg');
  }
  return null;
}

/// Opens the OS share sheet with the recipe text and its photo.
Future<void> shareRecipe(Recipe r) async {
  final text = buildShareText(r);
  final photo = _recipePhotoFile(r);
  final subject = r.name.isEmpty ? 'A recipe' : r.name;
  if (photo != null) {
    await Share.shareXFiles([photo], text: text, subject: subject);
  } else {
    await Share.share(text, subject: subject);
  }
}
