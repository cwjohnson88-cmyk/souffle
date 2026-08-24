/// Outcome of a purchase attempt, so the paywall can respond precisely instead
/// of guessing.
enum PurchaseOutcome { success, cancelled, unavailable, error }

/// Result of a desktop licence activation, carrying a human reason on failure.
class LicenseResult {
  final bool ok;
  final String? reason;
  const LicenseResult(this.ok, [this.reason]);
}

/// Owns the two purchase channels.
///
/// Step 1 ships the surface only. Entitlement is already resolved from the dev
/// override and any persisted state inside [store] `load()`, so Pro works today
/// for development and screenshots via `--dart-define=PRO=true`. The methods
/// below are wired to the paywall now and filled in later; each, on success,
/// calls [store] `grantPro(...)` and the whole app re-evaluates:
///   • [buyPro] / [restore]  → Play Billing (in_app_purchase)  [Step 3]
///   • [activateLicense]     → Lemon Squeezy licence API        [Step 4]
class ProService {
  ProService._();
  static final ProService instance = ProService._();

  /// Called once at startup after [store] `load()`. A no-op until Play
  /// reconciliation lands (Step 3); listed here so the wiring exists.
  Future<void> init() async {}

  /// Android: launch the one-time purchase flow. Returns [PurchaseOutcome];
  /// on success this will have already granted the entitlement.
  Future<PurchaseOutcome> buyPro() async => PurchaseOutcome.unavailable;

  /// Android: re-derive ownership from the Play account. Required by policy and
  /// surfaced as a "Restore purchase" control.
  Future<PurchaseOutcome> restore() async => PurchaseOutcome.unavailable;

  /// Desktop: activate a Lemon Squeezy licence key, then cache it so Pro works
  /// offline thereafter.
  Future<LicenseResult> activateLicense(String key) async =>
      const LicenseResult(false, 'Desktop licensing is not switched on yet.');
}

final proService = ProService.instance;
