// User-created recipe model for Soufflé. Everything is editable and
// round-trips to JSON for local persistence.

class Ingredient {
  String text;
  List<String> allergens;
  Ingredient(this.text, [this.allergens = const []]);
  Map<String, dynamic> toJson() =>
      {'t': text, if (allergens.isNotEmpty) 'a': allergens};
  factory Ingredient.fromJson(Map j) => Ingredient(
      j['t'] as String? ?? '', (j['a'] as List?)?.cast<String>().toList() ?? const []);
}

class IngredientGroup {
  String? label; // optional sub-heading, e.g. "For the sauce"
  List<Ingredient> items;
  IngredientGroup({this.label, List<Ingredient>? items}) : items = items ?? [];
  Map<String, dynamic> toJson() => {
        if (label != null && label!.isNotEmpty) 'label': label,
        'items': items.map((e) => e.toJson()).toList(),
      };
  factory IngredientGroup.fromJson(Map j) => IngredientGroup(
        label: j['label'] as String?,
        items: ((j['items'] as List?) ?? const [])
            .map((e) => Ingredient.fromJson(e as Map))
            .toList(),
      );
}

class MethodStep {
  String text;
  String lead; // optional bold lead-in
  MethodStep(this.text, [this.lead = '']);
  Map<String, dynamic> toJson() =>
      {'t': text, if (lead.isNotEmpty) 'lead': lead};
  factory MethodStep.fromJson(Map j) =>
      MethodStep(j['t'] as String? ?? '', j['lead'] as String? ?? '');
}

class Recipe {
  String id;
  String name;
  String subtitle; // short descriptor / cuisine / the dish as named on a menu
  String restaurant; // where you had it (blank = made at home)
  String createdDate; // ISO yyyy-MM-dd
  int heat; // 0–5 chillies
  int? serves, prep, cook; // prep/cook in minutes
  String headnote; // description / the story
  List<IngredientGroup> groups;
  List<MethodStep> method;
  List<String> tools;
  String category; // dish type: Soup, Dessert, Beverage... ('' = uncategorised)
  String notes;
  List<String> photos; // dish photos (file paths); first = cover
  List<String> menuPhotos; // menu keepsakes
  List<String> tags;
  Map<String, num> nutrition; // per serving: calories/protein/carbs/fat (empty = not estimated)
  double costPerServing; // food cost to make one serving (0 = not set)

  Recipe({
    required this.id,
    this.name = '',
    this.subtitle = '',
    this.restaurant = '',
    this.createdDate = '',
    this.heat = 0,
    this.serves,
    this.prep,
    this.cook,
    this.headnote = '',
    List<IngredientGroup>? groups,
    List<MethodStep>? method,
    List<String>? tools,
    this.category = '',
    this.notes = '',
    List<String>? photos,
    List<String>? menuPhotos,
    List<String>? tags,
    Map<String, num>? nutrition,
    this.costPerServing = 0,
  })  : groups = groups ?? [],
        method = method ?? [],
        tools = tools ?? [],
        photos = photos ?? [],
        menuPhotos = menuPhotos ?? [],
        tags = tags ?? [],
        nutrition = nutrition ?? {};

  /// The dish types offered in the picker. A recipe may also carry any
  /// custom category the user typed — this list is the starting point, not a
  /// closed set.
  static const categories = [
    'Canape', 'Starter', 'Soup', 'Salad', 'Main', 'Side', 'Grill', 'Fried',
    'Pasta & rice', 'Bread', 'Sauce & condiment', 'Dessert', 'Beverage',
    'Breakfast', 'Preserve',
  ];

  String? get coverPhoto => photos.isNotEmpty ? photos.first : null;
  int get ingredientCount => groups.fold(0, (n, g) => n + g.items.length);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'subtitle': subtitle,
        'restaurant': restaurant,
        'createdDate': createdDate,
        'heat': heat,
        if (serves != null) 'serves': serves,
        if (prep != null) 'prep': prep,
        if (cook != null) 'cook': cook,
        'headnote': headnote,
        'groups': groups.map((e) => e.toJson()).toList(),
        'method': method.map((e) => e.toJson()).toList(),
        if (tools.isNotEmpty) 'tools': tools,
        if (category.isNotEmpty) 'category': category,
        'notes': notes,
        if (photos.isNotEmpty) 'photos': photos,
        if (menuPhotos.isNotEmpty) 'menuPhotos': menuPhotos,
        if (tags.isNotEmpty) 'tags': tags,
        if (nutrition.isNotEmpty) 'nutrition': nutrition,
        if (costPerServing > 0) 'costPerServing': costPerServing,
      };

  factory Recipe.fromJson(Map j) => Recipe(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        subtitle: j['subtitle'] as String? ?? '',
        restaurant: j['restaurant'] as String? ?? '',
        createdDate: j['createdDate'] as String? ?? '',
        heat: (j['heat'] as num?)?.toInt() ?? 0,
        serves: (j['serves'] as num?)?.toInt(),
        prep: (j['prep'] as num?)?.toInt(),
        cook: (j['cook'] as num?)?.toInt(),
        headnote: j['headnote'] as String? ?? '',
        groups: ((j['groups'] as List?) ?? const [])
            .map((e) => IngredientGroup.fromJson(e as Map))
            .toList(),
        method: ((j['method'] as List?) ?? const [])
            .map((e) => MethodStep.fromJson(e as Map))
            .toList(),
        tools: (j['tools'] as List?)?.cast<String>().toList() ?? [],
        category: j['category'] as String? ?? '',
        notes: j['notes'] as String? ?? '',
        photos: (j['photos'] as List?)?.cast<String>().toList() ?? [],
        menuPhotos: (j['menuPhotos'] as List?)?.cast<String>().toList() ?? [],
        tags: (j['tags'] as List?)?.cast<String>().toList() ?? [],
        nutrition: (j['nutrition'] as Map?)
                ?.map((k, v) => MapEntry(k as String, v as num)) ??
            {},
        costPerServing: (j['costPerServing'] as num?)?.toDouble() ?? 0,
      );

  /// A deep copy — an edit screen mutates a draft without touching the saved
  /// recipe until the user saves.
  Recipe copy() => Recipe.fromJson(toJson());
}

/// One dish on a menu: a recipe plus its à-la-carte price (0 = unpriced, e.g.
/// a prix-fixe/tasting menu that prices per head instead).
class MenuItem {
  String recipeId;
  double price;
  MenuItem({required this.recipeId, this.price = 0});
  Map<String, dynamic> toJson() =>
      {'recipeId': recipeId, if (price > 0) 'price': price};
  factory MenuItem.fromJson(Map j) => MenuItem(
        recipeId: j['recipeId'] as String,
        price: (j['price'] as num?)?.toDouble() ?? 0,
      );
}

/// One section/course of a Menu (a named group of dishes) — supports both
/// restaurant sections (Appetizers, Entrées…) and tasting-menu courses.
class MenuCourse {
  String label;
  List<MenuItem> items;
  MenuCourse({this.label = '', List<MenuItem>? items}) : items = items ?? [];
  List<String> get recipeIds => items.map((e) => e.recipeId).toList();
  Map<String, dynamic> toJson() =>
      {'label': label, 'items': items.map((e) => e.toJson()).toList()};
  factory MenuCourse.fromJson(Map j) => MenuCourse(
        label: j['label'] as String? ?? '',
        // back-compat: old menus stored a plain recipeIds list.
        items: (j['items'] as List?) != null
            ? (j['items'] as List).map((e) => MenuItem.fromJson(e as Map)).toList()
            : ((j['recipeIds'] as List?) ?? const [])
                .map((id) => MenuItem(recipeId: id as String))
                .toList(),
      );
}

/// A named menu that flexes two ways: a **restaurant menu** (sections with
/// per-item à-la-carte prices, printable) or a **prix-fixe / tasting menu**
/// (one per-head price, applied to events). Optionally seasonal.
class Menu {
  String id;
  String name;
  String season; // '' = year-round, else one of Menu.seasons
  double pricePerHead; // prix-fixe price (0 = à-la-carte / restaurant menu)
  String notes;
  List<MenuCourse> courses;

  Menu({
    required this.id,
    this.name = '',
    this.season = '',
    this.pricePerHead = 0,
    this.notes = '',
    List<MenuCourse>? courses,
  }) : courses = courses ?? [];

  static const seasons = ['Spring', 'Summer', 'Fall', 'Winter'];

  /// Ready-made course structures for tasting / prix-fixe menus.
  static const tastingPresets = <String, List<String>>{
    '3-course': ['Appetizer', 'Main', 'Dessert'],
    '5-course tasting': ['Amuse-bouche', 'First', 'Fish', 'Main', 'Dessert'],
    '7-course tasting': [
      'Amuse-bouche', 'Soup', 'Fish', 'Sorbet', 'Main', 'Cheese', 'Dessert'
    ],
  };

  int get dishCount => courses.fold(0, (n, c) => n + c.items.length);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (season.isNotEmpty) 'season': season,
        'pricePerHead': pricePerHead,
        if (notes.isNotEmpty) 'notes': notes,
        'courses': courses.map((e) => e.toJson()).toList(),
      };
  factory Menu.fromJson(Map j) => Menu(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        season: j['season'] as String? ?? '',
        pricePerHead: (j['pricePerHead'] as num?)?.toDouble() ?? 0,
        notes: j['notes'] as String? ?? '',
        courses: ((j['courses'] as List?) ?? const [])
            .map((e) => MenuCourse.fromJson(e as Map))
            .toList(),
      );
}

/// One dish on a catering event's menu: which recipe, which course, and how
/// many servings to make (usually the guest count, but overridable).
class EventDish {
  String recipeId;
  String course;
  int servings;
  double costPerServing; // estimated food cost per serving
  EventDish(
      {required this.recipeId,
      this.course = 'Main',
      this.servings = 0,
      this.costPerServing = 0});
  double get cost => servings * costPerServing;
  Map<String, dynamic> toJson() => {
        'recipeId': recipeId,
        'course': course,
        'servings': servings,
        if (costPerServing > 0) 'costPerServing': costPerServing,
      };
  factory EventDish.fromJson(Map j) => EventDish(
        recipeId: j['recipeId'] as String,
        course: j['course'] as String? ?? 'Main',
        servings: (j['servings'] as num?)?.toInt() ?? 0,
        costPerServing: (j['costPerServing'] as num?)?.toDouble() ?? 0,
      );
}

/// A rented/purchased item for an event (tables, chairs, chafing dishes…).
class EventRental {
  String name;
  int qty;
  double unitCost;
  EventRental({required this.name, this.qty = 1, this.unitCost = 0});
  double get cost => qty * unitCost;
  Map<String, dynamic> toJson() =>
      {'name': name, 'qty': qty, 'unitCost': unitCost};
  factory EventRental.fromJson(Map j) => EventRental(
        name: j['name'] as String? ?? '',
        qty: (j['qty'] as num?)?.toInt() ?? 1,
        unitCost: (j['unitCost'] as num?)?.toDouble() ?? 0,
      );
}

/// A staffing line for an event (role × count × hours × rate).
class EventStaff {
  String role;
  int count;
  double hours;
  double hourlyRate;
  EventStaff(
      {required this.role,
      this.count = 1,
      this.hours = 0,
      this.hourlyRate = 0});
  double get cost => count * hours * hourlyRate;
  Map<String, dynamic> toJson() => {
        'role': role,
        'count': count,
        'hours': hours,
        'hourlyRate': hourlyRate
      };
  factory EventStaff.fromJson(Map j) => EventStaff(
        role: j['role'] as String? ?? '',
        count: (j['count'] as num?)?.toInt() ?? 1,
        hours: (j['hours'] as num?)?.toDouble() ?? 0,
        hourlyRate: (j['hourlyRate'] as num?)?.toDouble() ?? 0,
      );
}

/// A prep/to-do item on a catering event's timeline, tagged with a phase.
class EventTask {
  String text;
  bool done;
  String when; // one of CateringEvent.taskPhases
  EventTask({required this.text, this.done = false, this.when = ''});
  Map<String, dynamic> toJson() =>
      {'text': text, 'done': done, if (when.isNotEmpty) 'when': when};
  factory EventTask.fromJson(Map j) => EventTask(
        text: j['text'] as String? ?? '',
        done: j['done'] as bool? ?? false,
        when: j['when'] as String? ?? '',
      );
}

/// A payment received against an event's invoice (deposit, balance, etc.).
class EventPayment {
  String label;
  double amount;
  String date; // ISO
  EventPayment({this.label = '', this.amount = 0, this.date = ''});
  Map<String, dynamic> toJson() =>
      {'label': label, 'amount': amount, if (date.isNotEmpty) 'date': date};
  factory EventPayment.fromJson(Map j) => EventPayment(
        label: j['label'] as String? ?? '',
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        date: j['date'] as String? ?? '',
      );
}

/// A catering job / banquet / big event — a wedding, party, or corporate gig.
/// Holds the client details, guest count, a multi-course menu, and pricing.
class CateringEvent {
  String id;
  String name;
  String date; // ISO yyyy-MM-dd
  String depositDue;
  String invoiceNo; // assigned on first invoice export, then fixed // ISO yyyy-MM-dd — when the deposit is due (booking calendar)
  String client;
  String clientId; // links to a Client profile ('' = ad-hoc name only)
  String venue;
  int guests;
  double pricePerHead;
  String notes;
  List<EventDish> dishes;
  Map<String, int> dietaryCounts; // diet -> number of guests
  List<EventTask> tasks;
  List<EventRental> rentals;
  List<EventStaff> staff;
  List<EventPayment> payments;

  CateringEvent({
    required this.id,
    this.name = '',
    this.date = '',
    this.depositDue = '',
    this.invoiceNo = '',
    this.client = '',
    this.clientId = '',
    this.venue = '',
    this.guests = 50,
    this.pricePerHead = 0,
    this.notes = '',
    List<EventDish>? dishes,
    Map<String, int>? dietaryCounts,
    List<EventTask>? tasks,
    List<EventRental>? rentals,
    List<EventStaff>? staff,
    List<EventPayment>? payments,
  })  : dishes = dishes ?? [],
        dietaryCounts = dietaryCounts ?? {},
        tasks = tasks ?? [],
        rentals = rentals ?? [],
        staff = staff ?? [],
        payments = payments ?? [];

  static const courses = [
    'Appetizer', 'Main', 'Side', 'Dessert', 'Drink', 'Other'
  ];
  static const taskPhases = [
    'Weeks before', 'Week before', 'Day before', 'Morning of', 'During service'
  ];

  double get revenue => pricePerHead * guests;
  double get foodCost => dishes.fold(0.0, (s, d) => s + d.cost);
  double get rentalsCost => rentals.fold(0.0, (s, r) => s + r.cost);
  double get laborCost => staff.fold(0.0, (s, x) => s + x.cost);
  double get totalCost => foodCost + rentalsCost + laborCost;
  double get profit => revenue - totalCost;
  bool get hasCosts => totalCost > 0;
  double get paidTotal => payments.fold(0.0, (s, p) => s + p.amount);
  double get balanceDue => revenue - paidTotal;
  List<EventDish> dishesInCourse(String c) =>
      dishes.where((d) => d.course == c).toList();

  /// A deep copy with a new id (used to duplicate an event as a template).
  CateringEvent copy(String newId) {
    final j = toJson();
    j['id'] = newId;
    return CateringEvent.fromJson(j);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'date': date,
        if (depositDue.isNotEmpty) 'depositDue': depositDue,
        if (invoiceNo.isNotEmpty) 'invoiceNo': invoiceNo,
        if (client.isNotEmpty) 'client': client,
        if (clientId.isNotEmpty) 'clientId': clientId,
        if (venue.isNotEmpty) 'venue': venue,
        'guests': guests,
        'pricePerHead': pricePerHead,
        if (notes.isNotEmpty) 'notes': notes,
        'dishes': dishes.map((e) => e.toJson()).toList(),
        if (dietaryCounts.isNotEmpty) 'dietaryCounts': dietaryCounts,
        if (tasks.isNotEmpty) 'tasks': tasks.map((e) => e.toJson()).toList(),
        if (rentals.isNotEmpty)
          'rentals': rentals.map((e) => e.toJson()).toList(),
        if (staff.isNotEmpty) 'staff': staff.map((e) => e.toJson()).toList(),
        if (payments.isNotEmpty)
          'payments': payments.map((e) => e.toJson()).toList(),
      };
  factory CateringEvent.fromJson(Map j) => CateringEvent(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        date: j['date'] as String? ?? '',
        depositDue: j['depositDue'] as String? ?? '',
        invoiceNo: j['invoiceNo'] as String? ?? '',
        client: j['client'] as String? ?? '',
        clientId: j['clientId'] as String? ?? '',
        venue: j['venue'] as String? ?? '',
        guests: (j['guests'] as num?)?.toInt() ?? 50,
        pricePerHead: (j['pricePerHead'] as num?)?.toDouble() ?? 0,
        notes: j['notes'] as String? ?? '',
        dishes: ((j['dishes'] as List?) ?? const [])
            .map((e) => EventDish.fromJson(e as Map))
            .toList(),
        dietaryCounts: (j['dietaryCounts'] as Map?)
                ?.map((k, v) => MapEntry(k as String, (v as num).toInt())) ??
            {},
        tasks: ((j['tasks'] as List?) ?? const [])
            .map((e) => EventTask.fromJson(e as Map))
            .toList(),
        rentals: ((j['rentals'] as List?) ?? const [])
            .map((e) => EventRental.fromJson(e as Map))
            .toList(),
        staff: ((j['staff'] as List?) ?? const [])
            .map((e) => EventStaff.fromJson(e as Map))
            .toList(),
        payments: ((j['payments'] as List?) ?? const [])
            .map((e) => EventPayment.fromJson(e as Map))
            .toList(),
      );
}

/// A household member you cook for — drives meal headcount (serving scale),
/// dietary conflict warnings, and spice tolerance in the planner.
class Person {
  String id;
  String name;
  List<String> diets; // Vegetarian, Vegan, Gluten-free, Dairy-free, Nut-free…
  int spice; // max chillies tolerated, 0–5
  List<String> dislikes; // ingredients to avoid (free text)
  int color; // avatar palette index
  Person({
    required this.id,
    this.name = '',
    List<String>? diets,
    this.spice = 5,
    List<String>? dislikes,
    this.color = 0,
  })  : diets = diets ?? [],
        dislikes = dislikes ?? [];
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (diets.isNotEmpty) 'diets': diets,
        'spice': spice,
        if (dislikes.isNotEmpty) 'dislikes': dislikes,
        'color': color,
      };
  factory Person.fromJson(Map j) => Person(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        diets: (j['diets'] as List?)?.cast<String>().toList() ?? [],
        spice: (j['spice'] as num?)?.toInt() ?? 5,
        dislikes: (j['dislikes'] as List?)?.cast<String>().toList() ?? [],
        color: (j['color'] as num?)?.toInt() ?? 0,
      );
  String get initial => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
}

/// A catering / private-chef client — contact details, a saved dietary &
/// preference profile, and (via linked events) a booking + meal history.
class Client {
  String id;
  String name;
  String phone;
  String email;
  String kind; // Private chef, Catering, Individual
  List<String> diets; // Vegetarian, Vegan, Gluten-free, Dairy-free, Nut-free…
  List<String> allergies; // free text — safety critical
  List<String> dislikes; // ingredients / dishes to avoid
  int spice; // preferred max heat, 0–5
  String preferences; // likes, favourite dishes, service notes
  String address;
  String notes;
  int color; // avatar palette index
  String createdDate; // ISO yyyy-MM-dd

  Client({
    required this.id,
    this.name = '',
    this.phone = '',
    this.email = '',
    this.kind = 'Private chef',
    List<String>? diets,
    List<String>? allergies,
    List<String>? dislikes,
    this.spice = 5,
    this.preferences = '',
    this.address = '',
    this.notes = '',
    this.color = 0,
    this.createdDate = '',
  })  : diets = diets ?? [],
        allergies = allergies ?? [],
        dislikes = dislikes ?? [];

  static const kinds = ['Private chef', 'Catering', 'Individual'];

  String get initial =>
      name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (phone.isNotEmpty) 'phone': phone,
        if (email.isNotEmpty) 'email': email,
        'kind': kind,
        if (diets.isNotEmpty) 'diets': diets,
        if (allergies.isNotEmpty) 'allergies': allergies,
        if (dislikes.isNotEmpty) 'dislikes': dislikes,
        'spice': spice,
        if (preferences.isNotEmpty) 'preferences': preferences,
        if (address.isNotEmpty) 'address': address,
        if (notes.isNotEmpty) 'notes': notes,
        'color': color,
        if (createdDate.isNotEmpty) 'createdDate': createdDate,
      };
  factory Client.fromJson(Map j) => Client(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
        email: j['email'] as String? ?? '',
        kind: j['kind'] as String? ?? 'Private chef',
        diets: (j['diets'] as List?)?.cast<String>().toList() ?? [],
        allergies: (j['allergies'] as List?)?.cast<String>().toList() ?? [],
        dislikes: (j['dislikes'] as List?)?.cast<String>().toList() ?? [],
        spice: (j['spice'] as num?)?.toInt() ?? 5,
        preferences: j['preferences'] as String? ?? '',
        address: j['address'] as String? ?? '',
        notes: j['notes'] as String? ?? '',
        color: (j['color'] as num?)?.toInt() ?? 0,
        createdDate: j['createdDate'] as String? ?? '',
      );
}

/// A recurring monthly business cost (rent, utilities, salaried staff, etc.) —
/// the fixed overhead that pricing must cover on top of food & event labor.
class OverheadItem {
  String id;
  String name;
  double monthly;
  String category;
  OverheadItem(
      {required this.id, this.name = '', this.monthly = 0, this.category = 'Other'});
  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'monthly': monthly, 'category': category};
  factory OverheadItem.fromJson(Map j) => OverheadItem(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        monthly: (j['monthly'] as num?)?.toDouble() ?? 0,
        category: j['category'] as String? ?? 'Other',
      );
  static const categories = [
    'Rent / lease', 'Utilities', 'Salaried staff', 'Insurance', 'Marketing',
    'Equipment', 'Software / POS', 'Supplies', 'Licenses / fees',
    'Vehicle / fuel', 'Loan / debt', 'Other'
  ];
}

/// A priced ingredient in the price book — what you pay per unit, so recipe &
/// event costs can be looked up and kept current.
class PriceItem {
  String id;
  String name;
  double price;
  String unit; // e.g. lb, kg, each, dozen, L
  double onHand; // current stock (inventory)
  double par; // reorder level — restock when onHand drops below this (0 = untracked)
  PriceItem(
      {required this.id,
      this.name = '',
      this.price = 0,
      this.unit = '',
      this.onHand = 0,
      this.par = 0});

  bool get tracksStock => par > 0;
  bool get belowPar => par > 0 && onHand < par;
  double get shortfall => belowPar ? par - onHand : 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'price': price,
        if (unit.isNotEmpty) 'unit': unit,
        if (onHand != 0) 'onHand': onHand,
        if (par != 0) 'par': par,
      };
  factory PriceItem.fromJson(Map j) => PriceItem(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        price: (j['price'] as num?)?.toDouble() ?? 0,
        unit: j['unit'] as String? ?? '',
        onHand: (j['onHand'] as num?)?.toDouble() ?? 0,
        par: (j['par'] as num?)?.toDouble() ?? 0,
      );
}

/// A recipe book / collection — a named group of recipes the user curates
/// ("Weeknight dinners", "Bangkok trip 2026", "To try").
class Collection {
  String id;
  String name;
  List<String> recipeIds;
  Collection({required this.id, this.name = '', List<String>? recipeIds})
      : recipeIds = recipeIds ?? [];
  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'recipeIds': recipeIds};
  factory Collection.fromJson(Map j) => Collection(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        recipeIds: (j['recipeIds'] as List?)?.cast<String>().toList() ?? [],
      );
}

/// A kitchen-kit / product link the user curates (a pan they love, a knife, a
/// spice they buy) — shown on the Kit page, tapping opens the link.
class Product {
  String id;
  String title;
  String note;
  String url;
  String category;
  Product({
    required this.id,
    this.title = '',
    this.note = '',
    this.url = '',
    this.category = '',
  });
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        if (note.isNotEmpty) 'note': note,
        if (url.isNotEmpty) 'url': url,
        if (category.isNotEmpty) 'category': category,
      };
  factory Product.fromJson(Map j) => Product(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        note: j['note'] as String? ?? '',
        url: j['url'] as String? ?? '',
        category: j['category'] as String? ?? '',
      );
}
