import 'store.dart';

/// How this install came to have Pro. Persisted, so a returning customer is
/// never asked to buy again.
enum ProSource { none, devOverride, play, license }

/// The single fact the whole app reads through [store]'s `isPro`. Free is a
/// complete product, so the absence of an entitlement is a normal state, never
/// an error.
class Entitlement {
  final ProSource source;
  final String? licenseKey; // desktop licence key, when that is the source
  final String? instanceId; // this machine's activation id, for deactivation
  final DateTime? since;

  bool get isPro => source != ProSource.none;

  const Entitlement._(this.source, this.licenseKey, this.instanceId, this.since);
  const Entitlement.free() : this._(ProSource.none, null, null, null);
  const Entitlement.play({DateTime? since})
      : this._(ProSource.play, null, null, since);
  const Entitlement.license(String key, {String? instanceId, DateTime? since})
      : this._(ProSource.license, key, instanceId, since);
}

/// Every capability that can sit behind the Pro gate — a shared vocabulary for
/// both apps. Naming a feature here does NOT gate it; an entry point has to ask,
/// via [locked] or `ensurePro`. Keeping the whole free/Pro line in [proFeatures]
/// below means moving a feature across it is a one-line change, not a hunt
/// through the UI.
enum Feature {
  // shared operational tools
  priceBook,
  inventory,
  costingEngine,
  // Soufflé — catering & private-chef business
  catering,
  clients,
  bookings,
  business,
  menus,
  // Cupcake — bakery business
  orders,
  production,
  wholesaleMenus,
}

/// The business layer — the part a person earns with. The lightweight
/// per-recipe "cost & suggested price" in the recipe detail is deliberately NOT
/// here: a hobby baker can still price a single cake without paying. Everything
/// that exists to RUN a business is.
const Set<Feature> proFeatures = {
  Feature.priceBook,
  Feature.inventory,
  Feature.costingEngine,
  Feature.catering,
  Feature.clients,
  Feature.bookings,
  Feature.business,
  Feature.menus,
  Feature.orders,
  Feature.production,
  Feature.wholesaleMenus,
};

/// True when [f] needs Pro and this install does not have it. Read this at every
/// gated entry point; pair it with a `ProBadge` on visible-but-locked tiles.
bool locked(Feature f) => proFeatures.contains(f) && !store.isPro;
