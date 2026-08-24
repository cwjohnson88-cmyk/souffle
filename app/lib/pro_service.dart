import 'dart:async';
import 'dart:io' show Platform;

import 'package:in_app_purchase/in_app_purchase.dart';

import 'entitlement.dart';
import 'store.dart';

/// Outcome of a purchase attempt, so the paywall can respond precisely instead
/// of guessing.
enum PurchaseOutcome { success, cancelled, unavailable, error }

/// Result of a desktop licence activation, carrying a human reason on failure.
class LicenseResult {
  final bool ok;
  final String? reason;
  const LicenseResult(this.ok, [this.reason]);
}

/// The one-time Pro product, as listed in the Play Console. Per app.
const String _kProProductId = 'souffle_pro';

/// Owns the two purchase channels.
///
///   • Android  — Play Billing via `in_app_purchase` (implemented here).
///   • Desktop  — a Lemon Squeezy licence key (Step 4; still a stub below).
///
/// The Play flow is asynchronous: [buyPro] launches the store dialog and the
/// result arrives later on [InAppPurchase.purchaseStream]. That single stream
/// handles launch-time restores AND the outcome of an in-progress buy/restore,
/// so a purchase made on another device — or reinstalled — is honoured too. On
/// any grant it calls [Store.grantPro], and the whole app re-evaluates.
class ProService {
  ProService._();
  static final ProService instance = ProService._();

  // Lazy so merely constructing the singleton never touches a plugin that has
  // no implementation on the host (e.g. the Windows test runner).
  InAppPurchase get _iap => InAppPurchase.instance;

  StreamSubscription<List<PurchaseDetails>>? _sub;
  Completer<PurchaseOutcome>? _pending;
  bool _available = false;

  /// Startup: subscribe to the purchase stream and silently re-derive ownership
  /// from Play. Cached entitlement (from [Store.load]) already showed the right
  /// state, so this only ever upgrades a stale free to Pro, never the reverse
  /// on a transient error. Android only; a no-op elsewhere.
  Future<void> init() async {
    if (!Platform.isAndroid) return;
    _available = await _iap.isAvailable();
    if (!_available) return;
    _sub ??= _iap.purchaseStream.listen(_onPurchases, onError: (_) {});
    await _iap.restorePurchases(); // launch-time, no pending completer
  }

  void dispose() => _sub?.cancel();

  void _onPurchases(List<PurchaseDetails> purchases) {
    for (final p in purchases) {
      if (p.productID != _kProProductId) {
        if (p.pendingCompletePurchase) _iap.completePurchase(p);
        continue;
      }
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          store.grantPro(const Entitlement.play());
          if (p.pendingCompletePurchase) _iap.completePurchase(p);
          _finish(PurchaseOutcome.success);
        case PurchaseStatus.error:
          _finish(PurchaseOutcome.error);
        case PurchaseStatus.canceled:
          _finish(PurchaseOutcome.cancelled);
        case PurchaseStatus.pending:
          break; // user is still in the dialog
      }
    }
  }

  void _finish(PurchaseOutcome o) {
    final c = _pending;
    _pending = null;
    if (c != null && !c.isCompleted) c.complete(o);
  }

  /// Launch the one-time purchase. Resolves when the stream reports the outcome,
  /// so the paywall can act on the real result.
  Future<PurchaseOutcome> buyPro() async {
    if (!Platform.isAndroid || !_available) return PurchaseOutcome.unavailable;
    final resp = await _iap.queryProductDetails({_kProProductId});
    if (resp.error != null || resp.productDetails.isEmpty) {
      // The product is not configured in the Play Console (yet), or Play is
      // unreachable — either way, nothing to buy right now.
      return PurchaseOutcome.unavailable;
    }
    _pending = Completer<PurchaseOutcome>();
    final ok = await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: resp.productDetails.first));
    if (!ok) {
      _finish(PurchaseOutcome.error);
    }
    return _pending?.future
            .timeout(const Duration(minutes: 5),
                onTimeout: () => PurchaseOutcome.error) ??
        Future.value(PurchaseOutcome.error);
  }

  /// Re-derive ownership from the Play account. Required by policy; surfaced as
  /// a "Restore purchase" control. Times out to [unavailable] when nothing is
  /// owned, since the store then delivers no event.
  Future<PurchaseOutcome> restore() async {
    if (!Platform.isAndroid || !_available) return PurchaseOutcome.unavailable;
    _pending = Completer<PurchaseOutcome>();
    await _iap.restorePurchases();
    return _pending?.future
            .timeout(const Duration(seconds: 8),
                onTimeout: () => PurchaseOutcome.unavailable) ??
        Future.value(PurchaseOutcome.unavailable);
  }

  /// Desktop: activate a Lemon Squeezy licence key. Filled in at Step 4.
  Future<LicenseResult> activateLicense(String key) async =>
      const LicenseResult(false, 'Desktop licensing is not switched on yet.');
}

final proService = ProService.instance;
