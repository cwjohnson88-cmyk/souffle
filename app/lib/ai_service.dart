import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'models.dart';
import 'store.dart';

/// AI recipe look-up. The user describes a dish ("filet mignon, well done,
/// with garlic butter") and Gemini returns a home recipe, parsed into the same
/// Recipe boxes a hand-written recipe uses — so AI-filled and hand-made recipes
/// look identical.
///
/// The AI key is NEVER hard-coded here. A key compiled into the app ships
/// inside the APK/exe and is trivially extractable, so anyone who installs a
/// copy can drain the owner's quota or run up their bill.
///
/// It resolves in this order:
///   1. whatever the user saved in Settings (each install uses its own key), or
///   2. a build-time value: `flutter build --dart-define=GEMINI_KEY=...`
/// If neither is present the AI features explain how to switch them on.
const String _kBuildKey = String.fromEnvironment('GEMINI_KEY');
String get _apiKey => store.aiKey.isNotEmpty ? store.aiKey : _kBuildKey;

/// Are the AI-powered features usable on this install?
bool get aiAvailable => _apiKey.isNotEmpty;
const String _kModel = 'gemini-2.5-flash';

/// Tried in order. The flagship model periodically answers 503 "this model is
/// currently experiencing high demand" — and takes the best part of a minute
/// to say it, so from inside the app an overloaded Google is indistinguishable
/// from a dead connection. The lighter model is rarely busy at the same
/// moment, and a slightly plainer reading of the card beats no reading at all.
const List<String> _kFallbackModels = ['gemini-2.5-flash-lite'];

/// POST a generateContent body, riding out a busy service.
///
/// Attempts stop at [_kDeadline] however many models are left: someone holding
/// a phone over a recipe card will not wait five minutes to find out it
/// failed. Returns the last response received; throws only if no attempt ever
/// came back.
const Duration _kAttemptTimeout = Duration(seconds: 45);
const Duration _kDeadline = Duration(seconds: 110);

/// Trace to `adb logcat -s flutter`. The user-facing messages are deliberately
/// gentle, which leaves no way to tell an overloaded Google from a dead
/// connection — these lines are that way.
// ignore: avoid_print
void _log(String m) => print('[ai] $m');

Future<http.Response> _postToGemini(String body, {bool image = false}) async {
  final start = DateTime.now();
  http.Response? last;
  Object? lastThrow;
  for (final model in [_kModel, ..._kFallbackModels]) {
    for (var attempt = 0; attempt < 2; attempt++) {
      if (DateTime.now().difference(start) > _kDeadline) break;
      final uri = Uri.parse('https://generativelanguage.googleapis.com/'
          'v1beta/models/$model:generateContent');
      final t0 = DateTime.now();
      try {
        final res = await http
            .post(uri,
                headers: {
                  'Content-Type': 'application/json',
                  'x-goog-api-key': _apiKey
                },
                body: body)
            .timeout(_kAttemptTimeout);
        final ms = DateTime.now().difference(t0).inMilliseconds;
        // Noisy on purpose: `adb logcat -s flutter` is the only window into
        // why a scan failed, and the user-facing message is deliberately vague.
        _log('$model#$attempt img=$image body=${body.length}B '
            '-> ${res.statusCode} in ${ms}ms');
        if (res.statusCode < 500) return res;
        _log(res.body.substring(0, res.body.length.clamp(0, 300)));
        last = res;
      } catch (e) {
        _log('$model#$attempt threw after '
            '${DateTime.now().difference(t0).inMilliseconds}ms: $e');
        lastThrow = e;
      }
      // A busy model stays busy for a moment; a beat before retrying is worth
      // more than hammering it.
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }
  if (last != null) return last;
  throw lastThrow ?? Exception('no response');
}


/// Turn an HTTP failure into something the user can act on. Every non-200 used
/// to read "busy, try again" — so an exhausted daily quota looked identical to
/// a transient blip and the user retried forever.
AiException _httpError(int code) {
  if (code == 429) {
    return AiException(
        "You've hit today's AI limit. It resets tomorrow — you can still add "
        'recipes by hand or import from a link.');
  }
  if (code == 401 || code == 403) {
    return AiException('AI features are unavailable on this build.');
  }
  if (code >= 500) {
    // 503 is by far the common one: Google's model is busy, not the user's
    // phone. Saying so stops them checking a connection that is fine.
    return AiException("Google's AI is busy right now — we tried a few times. "
        'Give it a minute and scan again.');
  }
  return AiException('The AI service refused that request ($code).');
}

class AiException implements Exception {
  final String message;
  AiException(this.message);
  @override
  String toString() => message;
}

/// The JSON shape we force Gemini to return, so parsing never guesses.
const Map<String, dynamic> _recipeSchema = {
  'type': 'object',
  'properties': {
    'name': {'type': 'string'},
    'subtitle': {'type': 'string'},
    'serves': {'type': 'integer'},
    'prep': {'type': 'integer'},
    'cook': {'type': 'integer'},
    'heat': {'type': 'integer'}, // 0-5 chillies
    'headnote': {'type': 'string'},
    'ingredients': {
      'type': 'array',
      'items': {'type': 'string'}
    },
    'method': {
      'type': 'array',
      'items': {'type': 'string'}
    },
    'tools': {
      'type': 'array',
      'items': {'type': 'string'}
    },
    'tags': {
      'type': 'array',
      'items': {'type': 'string'}
    },
    'notes': {'type': 'string'},
    // The promise that nothing on the card is thrown away: anything the model
    // could not place in a field above comes back here and is appended to the
    // notes, where a person will see it.
    'leftover': {'type': 'string'},
  },
  'required': ['name', 'ingredients', 'method'],
};

/// Told to every extraction path — scan, look-up and link import — so all
/// three fill the same boxes to the same standard.
const String _extractionRules =
    'Keep each ingredient line exactly as written, including its amount '
    '("225 g butter, softened"). Keep oven temperatures, tin sizes and pan '
    'notes in the method step they belong to. Anything printed on the source '
    'that does not fit a field — a byline, a story, a wine pairing, a '
    'scribbled correction, a serving suggestion — goes in "leftover" '
    'verbatim. Never discard text you cannot place, and never invent text '
    'that is not there.';

const String _systemPrompt =
    'You are a professional chef helping someone recreate a dish they ate. '
    'Given a short dish description (and optionally the restaurant), produce a '
    'clear, accurate home recipe. Use common measurements. Keep steps concise '
    'but complete. Set "heat" to how spicy the dish is on a 0-5 chilli scale '
    '(0 = not spicy). "subtitle" is a one-line descriptor. "headnote" is a '
    'warm 1-2 sentence intro. '
    '$_extractionRules '
    'Respond with a single JSON object only.';

/// Ask the AI to build a recipe from a free-text description. Returns an
/// unsaved [Recipe] (fresh id + today's date) ready to open in the editor.
Future<Recipe> lookUpRecipe(String dish, {String restaurant = ''}) async {
  final query = restaurant.trim().isEmpty
      ? dish.trim()
      : '${dish.trim()} (as served at ${restaurant.trim()})';
  return _requestRecipe(
    system: _systemPrompt,
    user: 'Dish to recreate: $query',
    onError: 'The AI returned something we couldn\'t read. '
        'Try rephrasing the dish.',
    temperature: 0.5,
  );
}

const String _importPrompt =
    'You are a recipe parser. You are given the text of a web page that '
    'contains a recipe. Extract the single main recipe into JSON. Keep the '
    'original ingredient amounts and steps faithfully — do not invent or omit. '
    'Set "heat" to how spicy it is on a 0-5 chilli scale (0 if not spicy). '
    '"subtitle" is a one-line descriptor, "headnote" a short 1-2 sentence '
    'intro (use the page\'s own intro if there is one). If the page has no '
    'recipe, return a JSON object with an empty "name" and empty arrays. '
    '$_extractionRules '
    'Respond with a single JSON object only.';

/// Fetch a web page and let the AI extract its recipe into the HfT boxes.
Future<Recipe> importRecipeFromUrl(String url) async {
  var u = url.trim();
  if (!u.startsWith('http://') && !u.startsWith('https://')) u = 'https://$u';
  final uri = Uri.tryParse(u);
  if (uri == null || uri.host.isEmpty) {
    throw AiException('That doesn\'t look like a valid link.');
  }

  http.Response page;
  try {
    page = await http.get(uri, headers: {
      'User-Agent':
          'Mozilla/5.0 (Linux; Android) AppleWebKit/537.36 Souffle/1.0',
      'Accept': 'text/html',
    }).timeout(const Duration(seconds: 30));
  } catch (e) {
    throw AiException('Couldn\'t open that page. Check the link and your '
        'connection.');
  }
  if (page.statusCode != 200) {
    throw AiException('That page wouldn\'t load (${page.statusCode}).');
  }

  final content = _extractReadable(page.body);
  if (content.trim().length < 40) {
    throw AiException('Couldn\'t find a recipe on that page.');
  }

  final recipe = await _requestRecipe(
    system: _importPrompt,
    user: 'Source URL: $u\n\nPage content:\n$content',
    onError: 'Couldn\'t read a recipe from that page.',
    temperature: 0.2,
  );
  if (recipe.name.isEmpty && recipe.groups.isEmpty && recipe.method.isEmpty) {
    throw AiException('That page didn\'t seem to have a recipe on it.');
  }
  return recipe;
}

const String _scanPrompt =
    'You are reading a photograph of a recipe. It may be a cookbook page, a '
    'printed or handwritten recipe card, a magazine clipping or a note. '
    'Transcribe it into JSON. Read every word on the card, including '
    'handwriting, anything in the margins and any second column. Keep the '
    'original amounts and steps; do not invent, do not tidy, do not omit. '
    'Set "heat" 0-5 (0 if not spicy). '
    'TRANSCRIBE EVERY NUMBER EXACTLY AS PRINTED. Read each digit off the '
    'image; do not round it, do not convert it to a more usual amount, and do '
    'not fall back on what this kind of recipe normally calls for. If a '
    'quantity is genuinely illegible, write what you can see and say so in '
    '"leftover" — a wrong number is worse than an admitted gap. '
    '$_extractionRules '
    'If the image contains no recipe at all, return a JSON object with an '
    'empty "name" and empty arrays. Respond with a single JSON object only.';

/// Read a photo of a recipe (cookbook page, card, handwriting) with Gemini
/// vision and extract it into the HfT boxes.
Future<Recipe> scanRecipeFromImage(String path) async {
  List<int> bytes;
  try {
    bytes = await File(path).readAsBytes();
  } catch (e) {
    throw AiException('Couldn\'t open that photo.');
  }
  final mime = path.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
  final recipe = await _requestRecipe(
    system: _scanPrompt,
    user: 'Extract the recipe shown in this image.',
    onError: 'Couldn\'t read a recipe from that photo. Try a clearer, '
        'straight-on shot.',
    temperature: 0.2,
    imageB64: base64Encode(bytes),
    imageMime: mime,
  );
  if (recipe.name.isEmpty && recipe.groups.isEmpty && recipe.method.isEmpty) {
    throw AiException('No recipe found in that photo. Try a clearer shot.');
  }
  return recipe;
}

/// Estimate per-serving nutrition for a recipe. Returns a map with keys
/// calories/protein/carbs/fat (grams). Throws [AiException] on failure.
Future<Map<String, num>> estimateNutrition(Recipe r) async {
  final ingredients =
      r.groups.expand((g) => g.items).map((i) => i.text).join('\n');
  if (ingredients.trim().isEmpty) {
    throw AiException('Add some ingredients first.');
  }
  final serves = (r.serves ?? 1) < 1 ? 1 : (r.serves ?? 1);

  if (!aiAvailable) {
    throw AiException(
        "AI features need a key. Add one in More > AI features — it takes a "
        "minute and Google's free tier is enough for normal use.");
  }
  final body = jsonEncode({
    'contents': [
      {
        'parts': [
          {
            'text': 'Recipe: ${r.name}\nServes: $serves\n\nIngredients:\n'
                '$ingredients\n\nEstimate the nutrition PER SERVING.'
          }
        ]
      }
    ],
    'systemInstruction': {
      'parts': [
        {
          'text':
              'You are a nutritionist. Estimate reasonable per-serving nutrition '
                  'for the recipe from its ingredients and serving count. Return '
                  'whole numbers: calories (kcal), protein/carbs/fat in grams. '
                  'This is an estimate. Respond with a single JSON object only.'
        }
      ]
    },
    'generationConfig': {
      'responseMimeType': 'application/json',
      'responseSchema': {
        'type': 'object',
        'properties': {
          'calories': {'type': 'integer'},
          'protein': {'type': 'integer'},
          'carbs': {'type': 'integer'},
          'fat': {'type': 'integer'},
        },
        'required': ['calories', 'protein', 'carbs', 'fat'],
      },
      'temperature': 0.2,
      // thinking is charged against maxOutputTokens on 2.5-flash;
      // leave it off so the whole budget goes to the answer.
      'thinkingConfig': {'thinkingBudget': 0},
      'maxOutputTokens': 2000,
    },
  });

  http.Response res;
  try {
    res = await _postToGemini(body);
  } catch (e) {
    throw AiException('Couldn\'t reach the service. Check your connection.');
  }
  if (res.statusCode != 200) {
    throw _httpError(res.statusCode);
  }
  try {
    final data = jsonDecode(res.body) as Map;
    final text = (((data['candidates'] as List).first as Map)['content']
        as Map)['parts'][0]['text'] as String;
    final j = jsonDecode(text) as Map;
    return {
      'calories': (j['calories'] as num?) ?? 0,
      'protein': (j['protein'] as num?) ?? 0,
      'carbs': (j['carbs'] as num?) ?? 0,
      'fat': (j['fat'] as num?) ?? 0,
    };
  } catch (e) {
    throw AiException('Couldn\'t estimate nutrition. Try again.');
  }
}

/// Shared Gemini call: force the recipe JSON schema, parse into a [Recipe].
/// Optionally attaches an inline image (for vision/scan).
Future<Recipe> _requestRecipe({
  required String system,
  required String user,
  required String onError,
  double temperature = 0.4,
  String? imageB64,
  String? imageMime,
}) async {
  if (!aiAvailable) {
    throw AiException(
        "AI features need a key. Add one in More > AI features — it takes a "
        "minute and Google's free tier is enough for normal use.");
  }
  final body = jsonEncode({
    'contents': [
      {
        'parts': [
          if (imageB64 != null)
            {
              'inline_data': {'mime_type': imageMime ?? 'image/jpeg', 'data': imageB64}
            },
          {'text': user}
        ]
      }
    ],
    'systemInstruction': {
      'parts': [
        {'text': system}
      ]
    },
    'generationConfig': {
      'responseMimeType': 'application/json',
      'responseSchema': _recipeSchema,
      // Thinking stays OFF. It was tried at 3000 to improve transcription —
      // the model had misread 280 g of flour as 200 — and every scan then
      // failed with a 5xx from the service, twice out of two. A feature that
      // works and occasionally misreads a digit beats one that reliably does
      // not run. The prompt carries the accuracy instruction instead; do not
      // re-add a budget without testing a real scan end to end.
      'thinkingConfig': {'thinkingBudget': 0},
      'maxOutputTokens': 8000,
      'temperature': temperature,
    },
  });

  http.Response res;
  try {
    res = await _postToGemini(body, image: imageB64 != null);
  } catch (e) {
    throw AiException('Couldn\'t reach the recipe service. Check your '
        'connection and try again.');
  }
  if (res.statusCode != 200) {
    throw _httpError(res.statusCode);
  }
  try {
    final data = jsonDecode(res.body) as Map;
    final text = (((data['candidates'] as List).first as Map)['content']
        as Map)['parts'][0]['text'] as String;
    return _recipeFromAi(jsonDecode(text) as Map, user);
  } catch (e) {
    throw AiException(onError);
  }
}

/// Reduce a raw HTML page to readable recipe text: prefer any schema.org
/// JSON-LD recipe blocks (most recipe sites embed them), then fall back to the
/// visible text with scripts/styles/tags stripped. Capped so the request
/// stays small.
String _extractReadable(String html) {
  final buf = StringBuffer();

  // Social/blog captions live in meta tags — on TikTok / Instagram / YouTube
  // the whole recipe is usually in og:description. Pull these first.
  for (final key in const [
    'og:title', 'og:description', 'twitter:title', 'twitter:description',
    'description'
  ]) {
    for (final re in [
      RegExp('<meta[^>]*(?:property|name)=["\']$key["\'][^>]*content=["\']([^"\']*)["\']',
          caseSensitive: false),
      RegExp('<meta[^>]*content=["\']([^"\']*)["\'][^>]*(?:property|name)=["\']$key["\']',
          caseSensitive: false),
    ]) {
      final m = re.firstMatch(html);
      final c = m == null ? '' : _decodeEntities(m.group(1) ?? '').trim();
      if (c.isNotEmpty) {
        buf.writeln(c);
        break;
      }
    }
  }

  // JSON-LD blocks — they usually hold the clean recipe data.
  final ld = RegExp(
      r'<script[^>]*type=["' r"'" r']application/ld\+json["' r"'" r'][^>]*>(.*?)</script>',
      caseSensitive: false,
      dotAll: true);
  for (final m in ld.allMatches(html)) {
    final block = m.group(1) ?? '';
    if (block.toLowerCase().contains('recipe')) buf.writeln(block);
  }

  // Visible text fallback.
  var text = html
      .replaceAll(
          RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'<[^>]+>'), ' ');
  text = _decodeEntities(text).replaceAll(RegExp(r'[ \t]+'), ' ');
  text = text.replaceAll(RegExp(r'(\s*\n\s*){2,}'), '\n');
  buf.writeln(text);

  var out = buf.toString().trim();
  if (out.length > 18000) out = out.substring(0, 18000);
  return out;
}

String _decodeEntities(String s) => s
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&#039;', "'")
    .replaceAll('&apos;', "'")
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&frac12;', '½')
    .replaceAll('&frac14;', '¼')
    .replaceAll('&frac34;', '¾')
    .replaceAll('&deg;', '°')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>');

/// Turn a model's JSON into a [Recipe].
///
/// Exposed so the contract — especially the promise that nothing on a card is
/// discarded — can be tested without a network call.
Recipe recipeFromAiJson(Map j, String source) => _recipeFromAi(j, source);

Recipe _recipeFromAi(Map j, String source) {
  final r = store.newDraft();
  r.name = (j['name'] as String? ?? '').trim();
  r.subtitle = (j['subtitle'] as String? ?? '').trim();
  r.heat = ((j['heat'] as num?)?.toInt() ?? 0).clamp(0, 5);
  r.serves = (j['serves'] as num?)?.toInt();
  r.prep = (j['prep'] as num?)?.toInt();
  r.cook = (j['cook'] as num?)?.toInt();
  r.headnote = (j['headnote'] as String? ?? '').trim();
  r.tags = ((j['tags'] as List?) ?? const [])
      .map((e) => e.toString().trim())
      .where((e) => e.isNotEmpty)
      .toList();

  // Nothing on the card is thrown away: whatever the model could not place
  // lands in the notes, where a person will actually read it.
  final notes = (j['notes'] as String? ?? '').trim();
  final leftover = (j['leftover'] as String? ?? '').trim();
  r.notes = [
    if (notes.isNotEmpty) notes,
    if (leftover.isNotEmpty && leftover != notes) 'From the card:\n$leftover',
  ].join('\n\n');
  final ing = ((j['ingredients'] as List?) ?? const [])
      .map((e) => Ingredient(e.toString().trim()))
      .where((e) => e.text.isNotEmpty)
      .toList();
  r.groups = ing.isEmpty ? [] : [IngredientGroup(items: ing)];
  r.method = ((j['method'] as List?) ?? const [])
      .map((e) => MethodStep(e.toString().trim()))
      .where((e) => e.text.isNotEmpty)
      .toList();
  r.tools = ((j['tools'] as List?) ?? const [])
      .map((e) => e.toString().trim())
      .where((e) => e.isNotEmpty)
      .toList();
  return r;
}
