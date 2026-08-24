import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'entitlement.dart';
import 'models.dart';
import 'quantity.dart';

/// User state persisted with shared_preferences. A single global [store]
/// notifies listeners so screens rebuild when the user creates/edits a recipe,
/// favorites, plans, etc.
class Store extends ChangeNotifier {
  static const _kRecipes = 'recipes';
  static const _kFav = 'favorites';
  static const _kNext = 'make_next';
  static const _kNotes = 'notes';
  static const _kBookmark = 'bookmark';
  static const _kPlan = 'meal_plan';
  static const _kShop = 'shopping';
  static const _kPhotos = 'user_photos';
  static const _kProducts = 'products';
  static const _kCollections = 'collections';
  static const _kPeople = 'people';
  static const _kAttendees = 'meal_attendees';
  static const _kEvents = 'events';
  static const _kMenus = 'menus';
  static const _kPrices = 'price_book';
  static const _kBusiness = 'business';
  static const _kClients = 'clients';
  static const _kTextScale = 'text_scale';
  static const _kThemeMode = 'theme_mode';
  static const _kAiKey = 'ai_key';
  static const _kProSource = 'pro_source';
  static const _kProLicense = 'pro_license_key';
  static const _kProInstance = 'pro_instance';
  static const _kProSince = 'pro_since';

  /// Build-time Pro, for development and screenshots: `--dart-define=PRO=true`.
  /// Mirrors the [GEMINI_KEY] define — never set in a shipping build.
  static const bool _kDevPro = bool.fromEnvironment('PRO');

  late SharedPreferences _p;
  double textScale = 1.0; // app-wide font scaling (1.0 = default)
  int themeMode = 1; // 1 = light (default), 2 = dark

  final List<Recipe> recipes = []; // the user's cookbook
  final Set<String> favorites = {};
  final Set<String> makeNext = {};
  final Map<String, String> notes = {};
  String? bookmark; // last recipe id opened
  // dateKey -> mealSlot -> [recipeId]
  final Map<String, Map<String, List<String>>> mealPlan = {};
  final List<ShoppingItem> shopping = [];
  final Map<String, List<String>> userPhotos = {}; // recipeId -> [filePath]
  final List<Product> products = []; // curated kitchen-kit / product links
  final List<Collection> collections = []; // recipe books
  final List<Person> people = []; // household members you cook for
  // dateKey -> slot -> [personId] : who's eating each planned meal
  final Map<String, Map<String, List<String>>> mealAttendees = {};
  final List<CateringEvent> events = []; // catering jobs / banquets
  final List<Menu> menus = []; // reusable tasting/seasonal menus
  final List<PriceItem> priceBook = []; // ingredient prices
  final List<OverheadItem> overhead = []; // recurring monthly business costs
  final List<Client> clients = []; // catering / private-chef clients (CRM)
  double bizMonthlyRevenue = 0; // expected monthly sales
  int bizCoversPerMonth = 0; // guests/covers served per month
  double bizTargetProfitPct = 15; // desired net profit %
  // Who the invoice is FROM. Without these a client receives a document
  // billed by the software rather than by the caterer.
  String bizName = '';
  String bizAddress = '';
  String bizTerms = 'Payment due within 14 days of the event.';
  int bizInvoiceSeq = 0; // last invoice number issued
  /// This install's own AI key. Kept out of the binary so a copy of the
  /// app never carries someone else's credentials.
  String aiKey = '';

  /// This install's Pro entitlement, resolved in [load]. The whole app reads
  /// [isPro]; nothing reads this directly except the paywall.
  Entitlement _ent = const Entitlement.free();

  /// The one switch the app gates on. True with a build-time override, a Play
  /// purchase, or a validated desktop licence.
  bool get isPro => _kDevPro || _ent.isPro;
  ProSource get proSource => _kDevPro ? ProSource.devOverride : _ent.source;
  Entitlement get entitlement => _ent;

  /// Sections that failed to load (corrupt data). Surfaced in Settings so the
  /// user knows something was skipped instead of silently losing it.
  final List<String> loadErrors = [];

  /// Run one load section in isolation: a corrupt blob can never take down the
  /// app or stop later sections from loading. Without this a single bad record
  /// meant `runApp` was never reached — a blank window with no way back.
  void _section(String label, void Function() body) {
    try {
      body();
    } catch (e) {
      loadErrors.add(label);
      debugPrint('Souffle: could not load $label — $e');
    }
  }

  /// The last id this run handed out, and how many times that same microsecond
  /// has been asked for one.
  int _lastIdStamp = 0;
  int _idDedupe = 0;

  /// A unique id.
  ///
  /// A bare `microsecondsSinceEpoch` is not unique: two calls inside the same
  /// microsecond return the same number, and since every save replaces by id,
  /// the second record would silently overwrite the first. Scanning two cards
  /// quickly is exactly the case that hits it.
  String newId(String prefix) {
    final now = DateTime.now().microsecondsSinceEpoch;
    if (now == _lastIdStamp) {
      _idDedupe++;
    } else {
      _lastIdStamp = now;
      _idDedupe = 0;
    }
    return _idDedupe == 0 ? '$prefix$now' : '$prefix$now-$_idDedupe';
  }

  /// Decode a list blob, skipping individual malformed records rather than
  /// throwing away the whole section.
  void _eachRecord(String? raw, void Function(Map) add) {
    if (raw == null) return;
    for (final e in jsonDecode(raw) as List) {
      try {
        add(e as Map);
      } catch (_) {
        // skip just this record
      }
    }
  }

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    _section('recipes',
        () => _eachRecord(_p.getString(_kRecipes), (m) => recipes.add(Recipe.fromJson(m))));
    favorites.addAll((_p.getStringList(_kFav) ?? const []));
    makeNext.addAll((_p.getStringList(_kNext) ?? const []));
    bookmark = _p.getString(_kBookmark);
    _section('notes', () {
      final n = _p.getString(_kNotes);
      if (n != null) {
        (jsonDecode(n) as Map)
            .forEach((k, v) => notes[k as String] = v as String);
      }
    });
    _section('meal plan', _loadPlan);
    _section('shopping list', _loadShopping);
    _section('kitchen kit',
        () => _eachRecord(_p.getString(_kProducts), (m) => products.add(Product.fromJson(m))));
    _section('recipe books',
        () => _eachRecord(_p.getString(_kCollections), (m) => collections.add(Collection.fromJson(m))));
    _section('household',
        () => _eachRecord(_p.getString(_kPeople), (m) => people.add(Person.fromJson(m))));
    _section('meal attendees', _loadAttendees);
    _section('events',
        () => _eachRecord(_p.getString(_kEvents), (m) => events.add(CateringEvent.fromJson(m))));
    _section('menus',
        () => _eachRecord(_p.getString(_kMenus), (m) => menus.add(Menu.fromJson(m))));
    _section('price book',
        () => _eachRecord(_p.getString(_kPrices), (m) => priceBook.add(PriceItem.fromJson(m))));
    _section('business settings', _loadBusiness);
    _section('clients',
        () => _eachRecord(_p.getString(_kClients), (m) => clients.add(Client.fromJson(m))));
    textScale = _p.getDouble(_kTextScale) ?? 1.0;
    themeMode = _p.getInt(_kThemeMode) ?? 1;
    aiKey = _p.getString(_kAiKey) ?? '';
    _section('pro', _loadPro);
    _section('photos', _loadPhotos);
  }

  /// Resolve the persisted entitlement. Play ownership is re-confirmed against
  /// the store on launch once billing is wired (Step 3); a desktop licence is
  /// trusted from cache so Pro survives offline.
  void _loadPro() {
    switch (_p.getString(_kProSource)) {
      case 'play':
        _ent = Entitlement.play(since: _proSince());
      case 'license':
        final k = _p.getString(_kProLicense);
        _ent = k == null
            ? const Entitlement.free()
            : Entitlement.license(k,
                instanceId: _p.getString(_kProInstance), since: _proSince());
      default:
        _ent = const Entitlement.free();
    }
  }

  DateTime? _proSince() {
    final ms = _p.getInt(_kProSince);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Record a Pro entitlement — from a Play purchase or restore, or a validated
  /// desktop licence — and persist it. Every gated widget re-evaluates on the
  /// notify, so a locked screen becomes live with no restart.
  void grantPro(Entitlement e) {
    _ent = e;
    _p.setString(
        _kProSource,
        switch (e.source) {
          ProSource.play => 'play',
          ProSource.license => 'license',
          _ => '',
        });
    if (e.licenseKey != null) {
      _p.setString(_kProLicense, e.licenseKey!);
    } else {
      _p.remove(_kProLicense);
    }
    if (e.instanceId != null) {
      _p.setString(_kProInstance, e.instanceId!);
    } else {
      _p.remove(_kProInstance);
    }
    _p.setInt(_kProSince, (e.since ?? DateTime.now()).millisecondsSinceEpoch);
    notifyListeners();
  }

  /// Drop the entitlement — a desktop deactivation, or testing.
  void clearPro() {
    _ent = const Entitlement.free();
    _p.remove(_kProSource);
    _p.remove(_kProLicense);
    _p.remove(_kProInstance);
    _p.remove(_kProSince);
    notifyListeners();
  }

  void _loadPlan() {
    final plan = _p.getString(_kPlan);
    if (plan != null) {
      (jsonDecode(plan) as Map).forEach((k, v) {
        final slots = <String, List<String>>{};
        if (v is List) {
          // legacy flat list -> put everything under Dinner
          slots['Dinner'] = v.cast<String>().toList();
        } else if (v is Map) {
          v.forEach((slot, ids) =>
              slots[slot as String] = (ids as List).cast<String>().toList());
        }
        mealPlan[k as String] = slots;
      });
    }
  }

  void _loadShopping() {
    final shop = _p.getString(_kShop);
    if (shop == null) return;
    for (final e in jsonDecode(shop) as List) {
      try {
        shopping.add(ShoppingItem(e['t'] as String, e['c'] as bool,
            from: e['from'] as String?));
      } catch (_) {
        // skip a malformed line
      }
    }
  }

  void _loadAttendees() {
    final att = _p.getString(_kAttendees);
    if (att == null) return;
    (jsonDecode(att) as Map).forEach((k, v) {
      final slots = <String, List<String>>{};
      (v as Map).forEach((slot, ids) =>
          slots[slot as String] = (ids as List).cast<String>().toList());
      mealAttendees[k as String] = slots;
    });
  }

  void _loadBusiness() {
    final biz = _p.getString(_kBusiness);
    if (biz == null) return;
    final b = jsonDecode(biz) as Map;
    bizMonthlyRevenue = (b['revenue'] as num?)?.toDouble() ?? 0;
    bizCoversPerMonth = (b['covers'] as num?)?.toInt() ?? 0;
    bizTargetProfitPct = (b['targetProfit'] as num?)?.toDouble() ?? 15;
    bizName = b['name'] as String? ?? '';
    bizAddress = b['address'] as String? ?? '';
    bizTerms = b['terms'] as String? ??
        'Payment due within 14 days of the event.';
    bizInvoiceSeq = (b['invoiceSeq'] as num?)?.toInt() ?? 0;
    for (final e in (b['overhead'] as List? ?? const [])) {
      try {
        overhead.add(OverheadItem.fromJson(e as Map));
      } catch (_) {
        // skip a malformed cost
      }
    }
  }

  void _loadPhotos() {
    final photos = _p.getString(_kPhotos);
    if (photos == null) return;
    (jsonDecode(photos) as Map).forEach((k, v) {
      // keep only paths that still exist on disk
      final live =
          (v as List).cast<String>().where((p) => File(p).existsSync()).toList();
      if (live.isNotEmpty) userPhotos[k as String] = live;
    });
  }

  // ---- recipes (the user's cookbook) ----
  /// Recipes newest first (by created date, then most-recently-added).
  List<Recipe> get recipesByNewest {
    final list = [...recipes];
    list.sort((a, b) => b.createdDate.compareTo(a.createdDate));
    return list;
  }

  Recipe? byId(String id) {
    for (final r in recipes) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// Every dish category in play: the standard list, plus any custom ones the
  /// user has typed, plus a bucket for uncategorised recipes.
  List<String> get categoriesInUse {
    final used = <String>{
      for (final r in recipes)
        if (r.category.isNotEmpty) r.category
    };
    final custom = used.where((c) => !Recipe.categories.contains(c)).toList()
      ..sort();
    return [
      ...Recipe.categories.where(used.contains),
      ...custom,
      if (recipes.any((r) => r.category.isEmpty)) 'Uncategorised',
    ];
  }

  List<Recipe> recipesInCategory(String c) => recipesByNewest
      .where((r) => c == 'Uncategorised' ? r.category.isEmpty : r.category == c)
      .toList();

  /// Distinct tags across all recipes, most-used first.
  List<String> get allTags {
    final counts = <String, int>{};
    for (final r in recipes) {
      for (final t in r.tags) {
        counts[t] = (counts[t] ?? 0) + 1;
      }
    }
    final tags = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return tags;
  }

  List<Recipe> recipesWithTag(String tag) => recipesByNewest
      .where((r) => r.tags.any((t) => t.toLowerCase() == tag.toLowerCase()))
      .toList();

  /// A fresh, unsaved recipe stamped with today's date. The create screen fills
  /// it in and calls [saveRecipe].
  Recipe newDraft() {
    final now = DateTime.now();
    final d =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    return Recipe(id: newId('r'), createdDate: d);
  }

  /// Insert or replace a recipe, then persist.
  void saveRecipe(Recipe r) {
    final i = recipes.indexWhere((e) => e.id == r.id);
    if (i >= 0) {
      recipes[i] = r;
    } else {
      recipes.add(r);
    }
    _saveRecipes();
    notifyListeners();
  }

  /// Where a recipe is currently used, so deleting it can say what it affects.
  ({int events, int menus, int planned}) recipeUsage(String id) {
    final ev = events.where((e) => e.dishes.any((d) => d.recipeId == id)).length;
    final mn = menus
        .where((m) => m.courses.any((c) => c.items.any((i) => i.recipeId == id)))
        .length;
    var pl = 0;
    for (final day in mealPlan.values) {
      for (final ids in day.values) {
        if (ids.contains(id)) pl++;
      }
    }
    return (events: ev, menus: mn, planned: pl);
  }

  void deleteRecipe(String id) {
    recipes.removeWhere((e) => e.id == id);
    favorites.remove(id);
    makeNext.remove(id);
    if (bookmark == id) bookmark = null;
    for (final k in mealPlan.keys.toList()) {
      final day = mealPlan[k]!;
      for (final slot in day.keys.toList()) {
        day[slot]!.remove(id);
        if (day[slot]!.isEmpty) day.remove(slot);
      }
      if (day.isEmpty) mealPlan.remove(k);
    }
    for (final c in collections) {
      c.recipeIds.remove(id);
    }
    _saveCollections();
    // Also strip it from booked events and menus. Left behind, the dish
    // rendered blank while its cost still counted toward the event's food
    // cost, and the event's shopping list silently dropped its ingredients —
    // a chef would have shopped from an incomplete list.
    var touchedEvents = false, touchedMenus = false;
    for (final e in events) {
      final before = e.dishes.length;
      e.dishes.removeWhere((d) => d.recipeId == id);
      if (e.dishes.length != before) touchedEvents = true;
    }
    for (final m in menus) {
      for (final c in m.courses) {
        final before = c.items.length;
        c.items.removeWhere((it) => it.recipeId == id);
        if (c.items.length != before) touchedMenus = true;
      }
    }
    if (touchedEvents) _saveEvents();
    if (touchedMenus) _saveMenus();
    // best-effort: delete the recipe's photo folder
    _photoDir(id).then((dir) {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    _saveRecipes();
    _savePlan();
    _p.setStringList(_kFav, favorites.toList());
    _p.setStringList(_kNext, makeNext.toList());
    notifyListeners();
  }

  void _saveRecipes() =>
      _p.setString(_kRecipes, jsonEncode(recipes.map((e) => e.toJson()).toList()));

  Future<Directory> _photoDir(String recipeId) async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}/recipe_photos/$recipeId');
  }

  /// Copy a picked image into permanent app storage and return its new path
  /// (the caller appends it to the recipe's photos/menuPhotos and saves).
  Future<String> storePhoto(String recipeId, String srcPath) async {
    final dir = await _photoDir(recipeId);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final ext = srcPath.contains('.') ? srcPath.split('.').last : 'jpg';
    final dst = '${dir.path}/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await File(srcPath).copy(dst);
    return dst;
  }

  void deletePhotoFile(String path) {
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  // ---- products / kitchen kit ----
  Product newProduct() =>
      Product(id: newId('p'));

  void saveProduct(Product p) {
    final i = products.indexWhere((e) => e.id == p.id);
    if (i >= 0) {
      products[i] = p;
    } else {
      products.add(p);
    }
    _saveProducts();
    notifyListeners();
  }

  void removeProduct(String id) {
    products.removeWhere((e) => e.id == id);
    _saveProducts();
    notifyListeners();
  }

  void _saveProducts() => _p.setString(
      _kProducts, jsonEncode(products.map((e) => e.toJson()).toList()));

  // ---- collections / recipe books ----
  Collection newCollection() =>
      Collection(id: newId('c'));

  void saveCollection(Collection c) {
    final i = collections.indexWhere((e) => e.id == c.id);
    if (i >= 0) {
      collections[i] = c;
    } else {
      collections.add(c);
    }
    _saveCollections();
    notifyListeners();
  }

  void deleteCollection(String id) {
    collections.removeWhere((e) => e.id == id);
    _saveCollections();
    notifyListeners();
  }

  /// Toggle a recipe's membership in a collection.
  void toggleInCollection(String collectionId, String recipeId) {
    final c = collections.firstWhere((e) => e.id == collectionId);
    if (c.recipeIds.contains(recipeId)) {
      c.recipeIds.remove(recipeId);
    } else {
      c.recipeIds.add(recipeId);
    }
    _saveCollections();
    notifyListeners();
  }

  bool inCollection(String collectionId, String recipeId) =>
      collections.any((c) => c.id == collectionId && c.recipeIds.contains(recipeId));

  List<Recipe> recipesInCollection(String collectionId) {
    for (final c in collections) {
      if (c.id == collectionId) {
        return c.recipeIds.map(byId).whereType<Recipe>().toList();
      }
    }
    return const [];
  }

  /// The recipe books that contain a given recipe.
  List<Collection> collectionsForRecipe(String recipeId) =>
      collections.where((c) => c.recipeIds.contains(recipeId)).toList();

  void _saveCollections() => _p.setString(
      _kCollections, jsonEncode(collections.map((e) => e.toJson()).toList()));

  // ---- people / household ----
  Person newPerson() => Person(
      id: newId('per'),
      color: people.length % 6);

  Person? personById(String id) {
    for (final p in people) {
      if (p.id == id) return p;
    }
    return null;
  }

  void savePerson(Person p) {
    final i = people.indexWhere((e) => e.id == p.id);
    if (i >= 0) {
      people[i] = p;
    } else {
      people.add(p);
    }
    _savePeople();
    notifyListeners();
  }

  void deletePerson(String id) {
    people.removeWhere((e) => e.id == id);
    // prune from every planned meal
    for (final day in mealAttendees.values) {
      for (final list in day.values) {
        list.remove(id);
      }
    }
    _savePeople();
    _saveAttendees();
    notifyListeners();
  }

  void _savePeople() =>
      _p.setString(_kPeople, jsonEncode(people.map((e) => e.toJson()).toList()));

  // ---- meal attendees (who's eating each planned meal) ----
  List<String> attendeesFor(String dateKey, String slot) =>
      mealAttendees[dateKey]?[slot] ?? const [];

  int headcountFor(String dateKey, String slot) =>
      attendeesFor(dateKey, slot).length;

  void toggleAttendee(String dateKey, String slot, String personId) {
    final day = mealAttendees.putIfAbsent(dateKey, () => {});
    final list = day.putIfAbsent(slot, () => []);
    if (list.contains(personId)) {
      list.remove(personId);
      if (list.isEmpty) day.remove(slot);
      if (day.isEmpty) mealAttendees.remove(dateKey);
    } else {
      list.add(personId);
    }
    _saveAttendees();
    notifyListeners();
  }

  void _saveAttendees() => _p.setString(_kAttendees, jsonEncode(mealAttendees));

  // ---- whole-app backup / restore ----

  /// Everything the user has created, as one JSON-able map. This is the
  /// contract for a real backup: a caterer moving to a new phone must not lose
  /// their clients, booked events, menus, prices or overhead.
  Map<String, dynamic> exportAll() => {
        'recipes': recipes.map((e) => e.toJson()).toList(),
        'products': products.map((e) => e.toJson()).toList(),
        'collections': collections.map((e) => e.toJson()).toList(),
        'people': people.map((e) => e.toJson()).toList(),
        'events': events.map((e) => e.toJson()).toList(),
        'menus': menus.map((e) => e.toJson()).toList(),
        'priceBook': priceBook.map((e) => e.toJson()).toList(),
        'clients': clients.map((e) => e.toJson()).toList(),
        'overhead': overhead.map((e) => e.toJson()).toList(),
        'business': {
          'revenue': bizMonthlyRevenue,
          'covers': bizCoversPerMonth,
          'targetProfit': bizTargetProfitPct,
        },
        'favorites': favorites.toList(),
        'makeNext': makeNext.toList(),
        'notes': notes,
        if (bookmark != null) 'bookmark': bookmark,
        'mealPlan': mealPlan,
        'mealAttendees': mealAttendees,
        'shopping': shopping
            .map((e) => {'t': e.text, 'c': e.checked, 'from': e.from})
            .toList(),
      };

  /// Merge a backup back in: same-id records are replaced, new ones added.
  /// Everything is applied in memory first, then persisted once — so a
  /// malformed record can't leave a half-written store, and importing 300
  /// recipes doesn't re-encode the list 300 times.
  Map<String, int> importAll(Map data) {
    final counts = <String, int>{};

    void mergeById<T>(String key, List<T> target, T Function(Map) parse,
        String Function(T) idOf, String label) {
      var n = 0;
      for (final e in (data[key] as List? ?? const [])) {
        try {
          final item = parse(e as Map);
          final i = target.indexWhere((x) => idOf(x) == idOf(item));
          if (i >= 0) {
            target[i] = item;
          } else {
            target.add(item);
          }
          n++;
        } catch (_) {
          // skip a malformed record rather than abandoning the import
        }
      }
      if (n > 0) counts[label] = n;
    }

    mergeById(
        'recipes', recipes, Recipe.fromJson, (r) => r.id, 'recipes');
    mergeById(
        'products', products, Product.fromJson, (p) => p.id, 'products');
    mergeById('collections', collections, Collection.fromJson, (c) => c.id,
        'recipe books');
    mergeById('people', people, Person.fromJson, (p) => p.id, 'household');
    mergeById(
        'events', events, CateringEvent.fromJson, (e) => e.id, 'events');
    mergeById('menus', menus, Menu.fromJson, (m) => m.id, 'menus');
    mergeById('priceBook', priceBook, PriceItem.fromJson, (p) => p.id,
        'price book');
    mergeById('clients', clients, Client.fromJson, (c) => c.id, 'clients');
    mergeById('overhead', overhead, OverheadItem.fromJson, (o) => o.id,
        'overhead costs');

    final biz = data['business'] as Map?;
    if (biz != null) {
      bizMonthlyRevenue =
          (biz['revenue'] as num?)?.toDouble() ?? bizMonthlyRevenue;
      bizCoversPerMonth =
          (biz['covers'] as num?)?.toInt() ?? bizCoversPerMonth;
      bizTargetProfitPct =
          (biz['targetProfit'] as num?)?.toDouble() ?? bizTargetProfitPct;
    }
    favorites.addAll((data['favorites'] as List? ?? const []).cast<String>());
    makeNext.addAll((data['makeNext'] as List? ?? const []).cast<String>());
    (data['notes'] as Map? ?? const {})
        .forEach((k, v) => notes[k as String] = v as String);
    if (data['bookmark'] is String) bookmark = data['bookmark'] as String;
    (data['mealPlan'] as Map? ?? const {}).forEach((k, v) {
      final slots = <String, List<String>>{};
      (v as Map).forEach((slot, ids) =>
          slots[slot as String] = (ids as List).cast<String>().toList());
      mealPlan[k as String] = slots;
    });
    (data['mealAttendees'] as Map? ?? const {}).forEach((k, v) {
      final slots = <String, List<String>>{};
      (v as Map).forEach((slot, ids) =>
          slots[slot as String] = (ids as List).cast<String>().toList());
      mealAttendees[k as String] = slots;
    });
    for (final e in (data['shopping'] as List? ?? const [])) {
      try {
        final item = ShoppingItem(e['t'] as String, e['c'] as bool,
            from: e['from'] as String?);
        if (!shopping.any((x) => x.text == item.text && x.from == item.from)) {
          shopping.add(item);
        }
      } catch (_) {
        // skip
      }
    }

    // Persist everything once.
    _saveRecipes();
    _saveProducts();
    _saveCollections();
    _savePeople();
    _saveEvents();
    _saveMenus();
    _savePrices();
    _saveClients();
    _saveBusiness();
    _savePlan();
    _saveAttendees();
    _saveShop();
    _p.setStringList(_kFav, favorites.toList());
    _p.setStringList(_kNext, makeNext.toList());
    _p.setString(_kNotes, jsonEncode(notes));
    if (bookmark != null) _p.setString(_kBookmark, bookmark!);
    notifyListeners();
    return counts;
  }

  /// How many meals in the next two weeks a person is down to eat.
  int upcomingMealCountFor(String personId) {
    final now = DateTime.now();
    var n = 0;
    for (var i = 0; i < 14; i++) {
      final d = DateTime(now.year, now.month, now.day).add(Duration(days: i));
      final day = mealAttendees['${d.year}-${d.month}-${d.day}'];
      if (day == null) continue;
      for (final ids in day.values) {
        if (ids.contains(personId)) n++;
      }
    }
    return n;
  }

  // ---- catering events / banquets ----
  List<CateringEvent> get eventsByDate {
    final list = [...events];
    list.sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  CateringEvent? eventById(String id) {
    for (final e in events) {
      if (e.id == id) return e;
    }
    return null;
  }

  CateringEvent newEvent() =>
      CateringEvent(id: newId('ev'));

  void saveEvent(CateringEvent e) {
    final i = events.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      events[i] = e;
    } else {
      events.add(e);
    }
    _saveEvents();
    notifyListeners();
  }

  void deleteEvent(String id) {
    events.removeWhere((e) => e.id == id);
    _saveEvents();
    notifyListeners();
  }

  /// Clone an event as a fresh template (new id, "(copy)" name, cleared date).
  /// Returns the new event's id, or null if not found.
  String? duplicateEvent(String id) {
    final src = eventById(id);
    if (src == null) return null;
    final copy = src.copy(newId('ev'));
    copy.name = '${src.name} (copy)';
    copy.date = '';
    for (final t in copy.tasks) {
      t.done = false;
    }
    events.add(copy);
    _saveEvents();
    notifyListeners();
    return copy.id;
  }

  void _saveEvents() =>
      _p.setString(_kEvents, jsonEncode(events.map((e) => e.toJson()).toList()));

  // ---- clients (catering / private-chef CRM) ----
  List<Client> get clientsSorted {
    final list = [...clients];
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  Client? clientById(String id) {
    for (final c in clients) {
      if (c.id == id) return c;
    }
    return null;
  }

  Client newClient() => Client(
      id: newId('cl'),
      createdDate: DateTime.now().toIso8601String().split('T').first);

  void saveClient(Client c) {
    final i = clients.indexWhere((x) => x.id == c.id);
    if (i >= 0) {
      clients[i] = c;
    } else {
      clients.add(c);
    }
    _saveClients();
    notifyListeners();
  }

  void deleteClient(String id) {
    clients.removeWhere((c) => c.id == id);
    // unlink any events that pointed at this client (keep the name text)
    for (final e in events) {
      if (e.clientId == id) e.clientId = '';
    }
    _saveClients();
    _saveEvents();
    notifyListeners();
  }

  void _saveClients() => _p.setString(
      _kClients, jsonEncode(clients.map((e) => e.toJson()).toList()));

  /// All events booked for a client, newest date first (booking + meal history).
  List<CateringEvent> eventsForClient(String clientId) {
    final list = events.where((e) => e.clientId == clientId).toList();
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  // ---- reusable menus (tasting / seasonal) ----
  Menu? menuById(String id) {
    for (final m in menus) {
      if (m.id == id) return m;
    }
    return null;
  }

  Menu newMenu() => Menu(id: newId('mn'));

  void saveMenu(Menu m) {
    final i = menus.indexWhere((x) => x.id == m.id);
    if (i >= 0) {
      menus[i] = m;
    } else {
      menus.add(m);
    }
    _saveMenus();
    notifyListeners();
  }

  void deleteMenu(String id) {
    menus.removeWhere((m) => m.id == id);
    _saveMenus();
    notifyListeners();
  }

  void _saveMenus() =>
      _p.setString(_kMenus, jsonEncode(menus.map((e) => e.toJson()).toList()));

  // ---- ingredient price book ----
  List<PriceItem> get priceBookSorted {
    final list = [...priceBook];
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  PriceItem newPriceItem() =>
      PriceItem(id: newId('pi'));

  void savePriceItem(PriceItem p) {
    final i = priceBook.indexWhere((x) => x.id == p.id);
    if (i >= 0) {
      priceBook[i] = p;
    } else {
      priceBook.add(p);
    }
    _savePrices();
    notifyListeners();
  }

  void deletePriceItem(String id) {
    priceBook.removeWhere((p) => p.id == id);
    _savePrices();
    notifyListeners();
  }

  void _savePrices() => _p.setString(
      _kPrices, jsonEncode(priceBook.map((e) => e.toJson()).toList()));

  /// Ingredients at or below their par level — the reorder list.
  List<PriceItem> get belowPar {
    final list = priceBook.where((p) => p.belowPar).toList();
    list.sort((a, b) => b.shortfall.compareTo(a.shortfall));
    return list;
  }

  /// Set an item's on-hand stock directly (inventory adjustment).
  void setOnHand(String id, double value) {
    final p = priceBook.firstWhere((x) => x.id == id, orElse: () => newPriceItem());
    p.onHand = value < 0 ? 0 : value;
    savePriceItem(p);
  }

  // ---- business overhead & the P&L math ----
  double get overheadMonthly => overhead.fold(0.0, (s, o) => s + o.monthly);
  double get overheadPerCover =>
      bizCoversPerMonth > 0 ? overheadMonthly / bizCoversPerMonth : 0;
  double get overheadPct =>
      bizMonthlyRevenue > 0 ? overheadMonthly / bizMonthlyRevenue : 0;

  /// Overhead grouped by category, largest first.
  Map<String, double> get overheadByCategory {
    final map = <String, double>{};
    for (final o in overhead) {
      map[o.category] = (map[o.category] ?? 0) + o.monthly;
    }
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {for (final e in entries) e.key: e.value};
  }

  OverheadItem newOverhead() =>
      OverheadItem(id: newId('oh'));

  void saveOverhead(OverheadItem o) {
    final i = overhead.indexWhere((x) => x.id == o.id);
    if (i >= 0) {
      overhead[i] = o;
    } else {
      overhead.add(o);
    }
    _saveBusiness();
    notifyListeners();
  }

  void deleteOverhead(String id) {
    overhead.removeWhere((o) => o.id == id);
    _saveBusiness();
    notifyListeners();
  }

  void setBusiness({double? revenue, int? covers, double? targetProfit}) {
    if (revenue != null) bizMonthlyRevenue = revenue;
    if (covers != null) bizCoversPerMonth = covers;
    if (targetProfit != null) bizTargetProfitPct = targetProfit;
    _saveBusiness();
    notifyListeners();
  }

  void setBizDetails({String? name, String? address, String? terms}) {
    if (name != null) bizName = name.trim();
    if (address != null) bizAddress = address.trim();
    if (terms != null) bizTerms = terms.trim();
    _saveBusiness();
    notifyListeners();
  }

  /// Assign this event an invoice number the first time one is exported, then
  /// keep it forever - a client must not receive two numbers for one job.
  String issueInvoiceNo(CateringEvent e) {
    if (e.invoiceNo.isNotEmpty) return e.invoiceNo;
    bizInvoiceSeq += 1;
    final yr = (e.date.isNotEmpty ? e.date : todayIsoLocal()).split('-').first;
    e.invoiceNo = '$yr-${bizInvoiceSeq.toString().padLeft(4, '0')}';
    _saveBusiness();
    saveEvent(e);
    return e.invoiceNo;
  }

  String todayIsoLocal() => DateTime.now().toIso8601String().split('T').first;

  void _saveBusiness() => _p.setString(
      _kBusiness,
      jsonEncode({
        'name': bizName,
        'address': bizAddress,
        'terms': bizTerms,
        'invoiceSeq': bizInvoiceSeq,
        'revenue': bizMonthlyRevenue,
        'covers': bizCoversPerMonth,
        'targetProfit': bizTargetProfitPct,
        'overhead': overhead.map((e) => e.toJson()).toList(),
      }));

  /// The whole event's ingredients, each dish scaled to its serving count,
  /// grouped by grocery aisle (walk-the-store order). Each line keeps its dish
  /// name as the source.
  Map<String, List<({String text, String from})>> eventShoppingByAisle(
      CateringEvent e) {
    final map = <String, List<({String text, String from})>>{};
    for (final d in e.dishes) {
      final r = byId(d.recipeId);
      if (r == null) continue;
      final base = r.serves ?? 0;
      final factor = base > 0 ? d.servings / base : 1.0;
      for (final it in r.groups.expand((g) => g.items)) {
        map.putIfAbsent(aisleFor(it.text), () => []).add((
          text: scaleIngredient(it.text, factor),
          from: r.name.isEmpty ? 'Dish' : r.name,
        ));
      }
    }
    return {
      for (final a in aisleOrder)
        if (map.containsKey(a)) a: map[a]!,
    };
  }

  /// Reasons a recipe conflicts with a person's needs (empty = fine).
  List<String> personConflicts(Recipe r, Person p) {
    final reasons = <String>[];
    if (r.heat > p.spice) reasons.add('too spicy');
    final ings = r.groups
        .expand((g) => g.items)
        .map((i) => i.text.toLowerCase())
        .toList();
    bool hasIng(String kw) => ings.any((i) => i.contains(kw));
    for (final diet in p.diets) {
      final avoid = _dietAvoid[diet];
      if (avoid == null) continue;
      if (r.tags.any((t) => t.toLowerCase() == diet.toLowerCase())) continue;
      for (final kw in avoid) {
        if (hasIng(kw)) {
          reasons.add('not $diet');
          break;
        }
      }
    }
    for (final d in p.dislikes) {
      final dl = d.toLowerCase().trim();
      if (dl.isNotEmpty && hasIng(dl)) reasons.add('has $d');
    }
    return reasons;
  }

  /// Whether a recipe is safe for a diet (no avoided ingredients, or tagged).
  bool recipeSuitsDiet(Recipe r, String diet) {
    final avoid = _dietAvoid[diet];
    if (avoid == null) return true;
    if (r.tags.any((t) => t.toLowerCase() == diet.toLowerCase())) return true;
    final ings = r.groups
        .expand((g) => g.items)
        .map((i) => i.text.toLowerCase())
        .toList();
    return !avoid.any((kw) => ings.any((i) => i.contains(kw)));
  }

  static const _dietAvoid = <String, List<String>>{
    'Vegetarian': [
      'chicken', 'beef', 'pork', 'steak', 'fish', 'salmon', 'shrimp', 'prawn',
      'bacon', 'sausage', 'turkey', 'lamb', 'meat', 'anchovy', 'ham'
    ],
    'Vegan': [
      'chicken', 'beef', 'pork', 'steak', 'fish', 'salmon', 'shrimp', 'prawn',
      'bacon', 'sausage', 'turkey', 'lamb', 'meat', 'anchovy', 'ham',
      'milk', 'cheese', 'butter', 'cream', 'yogurt', 'egg', 'honey', 'parmesan'
    ],
    'Gluten-free': [
      'wheat', 'flour', 'bread', 'pasta', 'noodle', 'breadcrumb', 'barley',
      'couscous', 'cracker', 'bun', 'soy sauce'
    ],
    'Dairy-free': [
      'milk', 'cheese', 'butter', 'cream', 'yogurt', 'parmesan', 'mozzarella'
    ],
    'Nut-free': [
      'peanut', 'almond', 'cashew', 'walnut', 'pecan', 'hazelnut', 'pistachio',
      'nut'
    ],
  };

  // ---- app-wide font scale ----
  void setTextScale(double v) {
    textScale = v.clamp(0.85, 1.8);
    _p.setDouble(_kTextScale, textScale);
    notifyListeners();
  }

  // ---- light / dark theme ----
  void setAiKey(String k) {
    aiKey = k.trim();
    _p.setString(_kAiKey, aiKey);
    notifyListeners();
  }

  void setThemeMode(int mode) {
    themeMode = mode;
    _p.setInt(_kThemeMode, mode);
    notifyListeners();
  }

  // ---- user photos (your own shots of a dish) ----
  List<String> photosFor(String id) => userPhotos[id] ?? const [];

  Future<void> addUserPhoto(String id, String srcPath) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/recipe_photos/$id');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final ext = srcPath.contains('.') ? srcPath.split('.').last : 'jpg';
    final dst = '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await File(srcPath).copy(dst);
    userPhotos.putIfAbsent(id, () => []).add(dst);
    _savePhotos();
    notifyListeners();
  }

  void removeUserPhoto(String id, String path) {
    userPhotos[id]?.remove(path);
    if (userPhotos[id]?.isEmpty ?? false) userPhotos.remove(id);
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
    _savePhotos();
    notifyListeners();
  }

  void _savePhotos() => _p.setString(_kPhotos, jsonEncode(userPhotos));

  // ---- favorites ----
  bool isFavorite(String id) => favorites.contains(id);
  void toggleFavorite(String id) {
    favorites.contains(id) ? favorites.remove(id) : favorites.add(id);
    _p.setStringList(_kFav, favorites.toList());
    notifyListeners();
  }

  // ---- make next ----
  bool inMakeNext(String id) => makeNext.contains(id);
  void toggleMakeNext(String id) {
    makeNext.contains(id) ? makeNext.remove(id) : makeNext.add(id);
    _p.setStringList(_kNext, makeNext.toList());
    notifyListeners();
  }

  // ---- notes ----
  String noteFor(String id) => notes[id] ?? '';
  void setNote(String id, String text) {
    if (text.trim().isEmpty) {
      notes.remove(id);
    } else {
      notes[id] = text;
    }
    _p.setString(_kNotes, jsonEncode(notes));
    notifyListeners();
  }

  // ---- resume bookmark ----
  void setBookmark(String id) {
    if (bookmark == id) return;
    bookmark = id;
    _p.setString(_kBookmark, id);
    notifyListeners(); // refresh the Menu's resume card live
  }

  // ---- meal plan (per-day, per meal-type slot) ----
  static const mealSlots = ['Breakfast', 'Lunch', 'Dinner', 'Snacks'];

  /// Recipe ids planned for a specific day + slot.
  List<String> planFor(String dateKey, String slot) =>
      mealPlan[dateKey]?[slot] ?? const [];

  /// All recipe ids planned for a day, across every slot.
  List<String> dayPlan(String dateKey) =>
      mealPlan[dateKey]?.values.expand((e) => e).toList() ?? const [];

  bool dayHasPlan(String dateKey) =>
      mealPlan[dateKey]?.values.any((l) => l.isNotEmpty) ?? false;

  void addToPlan(String dateKey, String slot, String recipeId) {
    final day = mealPlan.putIfAbsent(dateKey, () => {});
    final list = day.putIfAbsent(slot, () => []);
    if (!list.contains(recipeId)) list.add(recipeId);
    _savePlan();
    notifyListeners();
  }

  void removeFromPlan(String dateKey, String slot, String recipeId) {
    mealPlan[dateKey]?[slot]?.remove(recipeId);
    if (mealPlan[dateKey]?[slot]?.isEmpty ?? false) {
      mealPlan[dateKey]!.remove(slot);
    }
    if (mealPlan[dateKey]?.isEmpty ?? false) mealPlan.remove(dateKey);
    _savePlan();
    notifyListeners();
  }

  void _savePlan() => _p.setString(_kPlan, jsonEncode(mealPlan));

  // ---- shopping list ----
  /// Adds items, skipping exact (text + source) duplicates. Returns how many
  /// were actually added so the UI can report duplicates skipped.
  int addShopping(Iterable<String> texts, {String? from}) {
    var added = 0;
    for (final t in texts) {
      final exists = shopping.any((e) =>
          e.text.toLowerCase() == t.toLowerCase() && e.from == from);
      if (!exists) {
        shopping.add(ShoppingItem(t, false, from: from));
        added++;
      }
    }
    if (added > 0) {
      _saveShop();
      notifyListeners();
    }
    return added;
  }

  void toggleShopping(ShoppingItem item) {
    final i = shopping.indexOf(item);
    if (i < 0) return;
    shopping[i] = shopping[i].copyWith(checked: !shopping[i].checked);
    _saveShop();
    notifyListeners();
  }

  void removeShopping(ShoppingItem item) {
    shopping.remove(item);
    _saveShop();
    notifyListeners();
  }

  void clearCheckedShopping() {
    shopping.removeWhere((e) => e.checked);
    _saveShop();
    notifyListeners();
  }

  void clearAllShopping() {
    shopping.clear();
    _saveShop();
    notifyListeners();
  }

  /// Items grouped by their source recipe (null/manual last), for display.
  Map<String, List<ShoppingItem>> get shoppingByGroup {
    final map = <String, List<ShoppingItem>>{};
    for (final it in shopping) {
      map.putIfAbsent(it.from ?? 'Added by me', () => []).add(it);
    }
    return map;
  }

  // Aisles in the order you'd walk a store, so the list reads top-to-bottom.
  static const aisleOrder = [
    'Produce',
    'Meat & Seafood',
    'Dairy & Eggs',
    'Bakery',
    'Frozen',
    'Pantry',
    'Spices & Seasonings',
    'Other',
  ];

  /// Best-guess grocery aisle for a shopping line, by keyword.
  String aisleFor(String text) {
    final t = text.toLowerCase();
    bool has(List<String> kw) => kw.any(t.contains);
    // Strong signals first, so broad Produce words ("vegetable", "pepper")
    // don't misfile pantry/spice items like "vegetable oil" or "pepper flakes".
    if (has(['oil', 'vinegar', 'sauce', 'paste', 'stock', 'broth'])) {
      return 'Pantry';
    }
    if (has([
      'flake', 'black pepper', 'peppercorn', 'salt',
      'cumin', 'paprika', 'cinnamon', 'oregano', 'thyme', 'curry', 'spice',
      'turmeric', 'bay leaf', 'nutmeg', 'vanilla', 'seasoning',
    ])) {
      return 'Spices & Seasonings';
    }
    if (has([
      'lettuce', 'tomato', 'onion', 'garlic', 'carrot', 'celery', 'potato',
      'spinach', 'kale', 'cucumber', 'lemon', 'lime', 'apple', 'banana',
      'berry', 'basil', 'cilantro', 'coriander', 'parsley', 'mint', 'ginger',
      'mushroom', 'broccoli', 'cabbage', 'avocado', 'scallion', 'shallot',
      'chili', 'chilli', 'zucchini', 'cauliflower', 'corn', 'bean sprout',
      'herb', 'fruit', 'vegetable', 'greens', 'bell pepper', 'chives',
      'green onion',
    ])) {
      return 'Produce';
    }
    if (has([
      'chicken', 'beef', 'pork', 'steak', 'fish', 'salmon', 'shrimp', 'prawn',
      'bacon', 'sausage', 'turkey', 'lamb', 'meat', 'tofu', 'seafood',
      'fillet', 'filet', 'mince', 'ground ',
    ])) {
      return 'Meat & Seafood';
    }
    if (has([
      'milk', 'cheese', 'butter', 'cream', 'yogurt', 'yoghurt', 'egg',
      'parmesan', 'mozzarella', 'feta',
    ])) {
      return 'Dairy & Eggs';
    }
    if (has(['bread', 'bun', 'tortilla', 'baguette', 'roll', 'pita', 'naan', 'bagel'])) {
      return 'Bakery';
    }
    if (has(['frozen', 'ice cream', 'peas'])) {
      return 'Frozen';
    }
    if (has([
      'salt', 'cumin', 'paprika', 'cinnamon', 'oregano', 'thyme', 'curry',
      'spice', 'turmeric', 'bay leaf', 'nutmeg', 'vanilla', 'seasoning',
    ])) {
      return 'Spices & Seasonings';
    }
    if (has([
      'flour', 'sugar', 'rice', 'pasta', 'noodle', 'oil', 'vinegar', 'sauce',
      'soy', 'stock', 'broth', 'can ', 'canned', 'bean', 'lentil', 'chickpea',
      'tomato paste', 'coconut milk', 'honey', 'syrup', 'baking', 'yeast',
      'cornstarch', 'cornflour', 'oats', 'cereal', 'nut', 'peanut', 'sesame',
      'tahini', 'ketchup', 'mustard', 'mayo', 'wine', 'tamarind',
    ])) {
      return 'Pantry';
    }
    return 'Other';
  }

  /// Items grouped by grocery aisle, in walk-the-store order.
  Map<String, List<ShoppingItem>> get shoppingByAisle {
    final map = <String, List<ShoppingItem>>{};
    for (final it in shopping) {
      map.putIfAbsent(aisleFor(it.text), () => []).add(it);
    }
    return {
      for (final a in aisleOrder)
        if (map.containsKey(a)) a: map[a]!,
    };
  }

  void _saveShop() => _p.setString(
      _kShop,
      jsonEncode(shopping
          .map((e) => {'t': e.text, 'c': e.checked, 'from': e.from})
          .toList()));
}

class ShoppingItem {
  final String text;
  final bool checked;
  final String? from; // recipe name it came from
  ShoppingItem(this.text, this.checked, {this.from});
  ShoppingItem copyWith({bool? checked}) =>
      ShoppingItem(text, checked ?? this.checked, from: from);
}

final store = Store();
