// What a scanned recipe card turns into.
//
// The model's job is to read the card; this is the contract for what we do
// with what it hands back. The promise the feature makes is that everything
// printed on the card ends up somewhere in the recipe, so the interesting
// cases are the awkward ones: a margin note that fits no field, and a model
// that ignores the schema.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tastebook/ai_service.dart';
import 'package:tastebook/store.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
  });

  test('a full card lands in every box', () {
    final r = recipeFromAiJson({
      'name': 'Coq au vin',
      'subtitle': 'Burgundy classic',
      'serves': 6,
      'prep': 30,
      'cook': 120,
      'heat': 0,
      'headnote': 'Sunday food.',
      'ingredients': ['1 whole chicken, jointed', '750 ml red burgundy'],
      'method': ['Brown the chicken.', 'Simmer two hours at 150°C.'],
      'tools': ['Heavy casserole'],
      'tags': ['French', 'Braise'],
      'notes': 'Better the next day.',
    }, 'scan');

    expect(r.name, 'Coq au vin');
    expect(r.subtitle, 'Burgundy classic');
    expect(r.serves, 6);
    expect(r.prep, 30);
    expect(r.cook, 120);
    expect(r.headnote, 'Sunday food.');
    expect(r.groups.first.items.length, 2);
    expect(r.method.length, 2);
    expect(r.tools, ['Heavy casserole']);
    expect(r.tags, ['French', 'Braise']);
    expect(r.notes, contains('Better the next day.'));
  });

  test('the oven temperature stays in the step it belongs to', () {
    final r = recipeFromAiJson({
      'name': 'X',
      'ingredients': [],
      'method': ['Simmer two hours at 150°C.'],
    }, 'scan');
    expect(r.method.single.text, contains('150°C'));
  });

  group('nothing on the card is thrown away', () {
    test('a margin note that fits no field is kept in the notes', () {
      final r = recipeFromAiJson({
        'name': 'Nan\'s trifle',
        'ingredients': ['1 packet sponge fingers'],
        'method': ['Layer and chill.'],
        'notes': 'Chill overnight.',
        'leftover': 'Clipped from the Radio Times, 1981. '
            'Nan wrote "double the sherry" underneath.',
      }, 'scan');
      expect(r.notes, contains('Chill overnight.'));
      expect(r.notes, contains('1981'));
      expect(r.notes, contains('double the sherry'));
      expect(r.notes, contains('From the card:'));
    });

    test('leftover alone still lands', () {
      final r = recipeFromAiJson({
        'name': 'X',
        'ingredients': [],
        'method': [],
        'leftover': 'Serves the whole street.',
      }, 'scan');
      expect(r.notes, contains('Serves the whole street.'));
    });

    test('a leftover identical to the notes is not repeated', () {
      final r = recipeFromAiJson({
        'name': 'X',
        'ingredients': [],
        'method': [],
        'notes': 'Same text.',
        'leftover': 'Same text.',
      }, 'scan');
      expect(r.notes, 'Same text.');
    });

    test('an empty leftover adds nothing', () {
      final r = recipeFromAiJson({
        'name': 'X',
        'ingredients': [],
        'method': [],
        'notes': 'Just this.',
        'leftover': '',
      }, 'scan');
      expect(r.notes, 'Just this.');
    });
  });

  test('blank lines are dropped, not kept as empties', () {
    final r = recipeFromAiJson({
      'name': 'X',
      'ingredients': ['  ', 'flour'],
      'method': ['', 'Bake.'],
    }, 'scan');
    expect(r.groups.first.items.length, 1);
    expect(r.method.length, 1);
  });

  test('an empty card produces an empty recipe rather than throwing', () {
    final r =
        recipeFromAiJson({'name': '', 'ingredients': [], 'method': []}, 'scan');
    expect(r.name, '');
    expect(r.groups, isEmpty);
  });

  test('every scanned recipe gets a fresh id', () {
    final a = recipeFromAiJson({'name': 'A', 'ingredients': [], 'method': []}, 'scan');
    final b = recipeFromAiJson({'name': 'B', 'ingredients': [], 'method': []}, 'scan');
    expect(a.id, isNot(b.id));
    expect(a.createdDate, isNotEmpty);
  });
}
