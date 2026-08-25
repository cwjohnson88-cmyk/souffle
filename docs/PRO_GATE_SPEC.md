# Pro Gate — technical spec

Shared design for **Cupcake** and **Soufflé**. They are one engine, so the gate
is built once and dropped into both; only the list of gated features differs.

Status: spec. Nothing here is built yet. This is the piece every paid tier
depends on, so it lands before any tiering ships.

---

## 0. Principles

- **One switch.** The whole app reads a single boolean, `store.isPro`. It mirrors
  the existing `aiAvailable` capability pattern exactly — one getter, read at
  every gated point, backed by `shared_preferences`.
- **Offline-first.** Entitlement is cached on the device. After the one online
  step that establishes it (a Play restore or a license activation), Pro works
  with no connection, forever.
- **No account.** There is no login, no server of ours, no user record. Play is
  the source of truth on Android; the license key is the source of truth on
  desktop. Nothing to run, nothing to breach.
- **Per-channel, not cross-device.** A Play purchase unlocks Pro on that Google
  account's phones and tablets. A desktop license unlocks that desktop. They are
  **separate products bought through separate channels** — by design, and it is
  also what keeps the desktop sale clear of Play's "same app resold" rule. The
  future companion app is the only bridge between the two.
- **Fail closed, quietly.** If entitlement cannot be resolved, the app is free —
  never a broken Pro. Free is a complete, good product, so failing to free is
  never a bad experience.
- **Honest-user-optimized.** A local flag is crackable and we will not pretend
  otherwise (§8). No server-side receipt validation in v1 — it is not worth the
  build for an app at this scale.
- **AI is not gated.** Scan / look-up / import / nutrition stay free on the
  user's own key, per the product map. The gate covers the business layer only.

---

## 1. Where Pro comes from

`isPro` is true if **any** source is satisfied, resolved in this order:

| # | Source | Platform | Mechanism |
|---|--------|----------|-----------|
| 1 | Dev override | any | `--dart-define=PRO=true` build flag (mirrors `GEMINI_KEY`) — for testing Pro without buying |
| 2 | Play entitlement | Android / tablet | owned non-consumable IAP, id `cupcake_pro` / `souffle_pro` |
| 3 | Desktop license | Windows | Lemon Squeezy license key, activated once, cached |

The companion app (later) reads a paired desktop's license over the local link;
out of scope for this spec.

---

## 2. Data model & persistence

New `lib/entitlement.dart`:

```dart
enum ProSource { none, devOverride, play, license }

class Entitlement {
  final bool isPro;
  final ProSource source;
  final String? licenseKey;      // desktop only
  final DateTime? since;
  const Entitlement.free()
      : isPro = false, source = ProSource.none, licenseKey = null, since = null;
  const Entitlement(this.source, {this.licenseKey, this.since}) : isPro = true;
}
```

`shared_preferences` keys (namespaced, joining the existing `ai_key` etc.):

| key | type | meaning |
|-----|------|---------|
| `pro_source` | string | `play` \| `license` \| empty |
| `pro_license_key` | string | the desktop key, if that is the source |
| `pro_since` | int (epoch ms) | when it was first granted (analytics / receipts) |

Nothing else is stored. On launch `init()` calls `restorePurchases()`, which can
only *add* a Play entitlement the account owns — it cannot report "no longer
owned", so a cached `pro_source=play` is **trusted and never revoked**. Same for
a desktop key: cached, works offline, not re-validated. This is a deliberate
consequence of the §8 honest-user stance and the offline-first rule, and it has a
cost worth stating plainly: a refunded or charged-back purchase keeps Pro, and a
user who edits their prefs to `pro_source=play` gets Pro. We accept that — the
alternative (revoking on a "restore returned nothing" signal) would cut off
paying users on any transient empty result, which is worse. If refund abuse ever
justifies it, the fix is server-side receipt validation, explicitly out of scope
for v1 (§8).

Store additions (`store.dart`, the existing `ChangeNotifier` singleton):

```dart
Entitlement _ent = const Entitlement.free();
bool get isPro => _ent.isPro || _kDevPro;      // _kDevPro from dart-define
ProSource get proSource => _ent.source;
void _setEntitlement(Entitlement e) { _ent = e; _persistPro(); notifyListeners(); }
```

Because `store` is already a `ChangeNotifier` the app listens to, every gated
widget re-evaluates the moment Pro flips — no restart, no plumbing.

---

## 3. `ProService` — lifecycle & API

New `lib/pro_service.dart`. Thin; delegates persistence to `store`.

```dart
Future<void> init();                 // called at startup, after store.load()
Future<bool> buyPro();               // Android: launch Play purchase flow
Future<bool> restore();              // Android: restorePurchases() (Play REQUIRES this)
Future<LicenseResult> activateLicense(String key);  // desktop
Future<void> clearPro();             // sign-out / testing
```

**Android (`in_app_purchase` plugin):**
- `init()`: `isAvailable()`, then `restorePurchases()` and subscribe to
  `purchaseStream`. Any `purchased`/`restored` for the pro product →
  `store._setEntitlement(Entitlement(ProSource.play, since: now))`, then
  `completePurchase(p)` (mandatory).
- `buyPro()`: `queryProductDetails({proId})` → `buyNonConsumable(...)`. Result
  arrives on the stream, handled as above.
- `restore()`: `restorePurchases()`; same stream path. Surfaced as a "Restore
  purchase" button (Play policy requires one).

**Desktop (Lemon Squeezy License API, plain HTTPS — fits existing `http` use):**
- `activateLicense(key)`: `POST https://api.lemonsqueezy.com/v1/licenses/activate`
  with `license_key` + `instance_name` (e.g. the machine name). On
  `{ "activated": true }`, store key + `ProSource.license`. On failure, return a
  typed reason (invalid / activation-limit-reached / network) for the UI.
- Cached thereafter; works offline. Optional silent re-validation
  (`/v1/licenses/validate`) on launch when online, but **never** revoke Pro on a
  network failure — only on an explicit `valid: false`.
- `clearPro()` on desktop calls `/v1/licenses/deactivate` to free the seat.

No auth header is needed on the license endpoints — they are keyed by the license
itself. Activation limit (how many machines) is set per-product in the Lemon
Squeezy dashboard.

Startup order in `main()`: `await store.load(); await proService.init();` then
`runApp`. `init()` is allowed to be slow / offline — the UI shows free until it
resolves, which is correct (fail-closed).

---

## 4. Feature manifest & gating API

Gating is binary, but the free/Pro line is centralised in **one list** so it is
auditable and trivial to tune — not scattered `if (!isPro)` across 30 files.

```dart
enum Feature {
  // shared business layer
  priceBook, inventory, costingEngine,
  // Soufflé
  catering, clients, bookings, business, menus,
  // Cupcake
  orders, production, wholesaleMenus,
}

const Set<Feature> _proFeatures = { /* the ones behind the gate — see §5 */ };

bool locked(Feature f) => _proFeatures.contains(f) && !store.isPro;
```

Two call patterns:

```dart
// 1. Guard an action. Returns true if allowed; otherwise shows the paywall.
Future<bool> ensurePro(BuildContext c, Feature f) async {
  if (!locked(f)) return true;
  await showProSheet(c, feature: f);
  return store.isPro;               // true if they bought inside the sheet
}

// 2. Mark a visible-but-locked entry point.
Widget ProBadge();                  // small "PRO" pill in the app's accent
```

Rule of thumb: **navigation into a Pro area** uses `ProBadge` + `ensurePro`
(the tile stays visible, tapping opens the paywall); **an action button** inside
a mixed screen calls `ensurePro` and proceeds only on true.

---

## 5. Gated entry points (concrete)

### Soufflé (catering is its Pro core — visible but locked for free users)
- `Catering` tab → whole `EventsScreen` (and its event PDFs: proposal, invoice,
  run sheet, event shopping — all reached from inside a gated event)
- More → Clients, Booking calendar, Business & Overhead, Menus, Price Book, Inventory
- Recipe screen → "Add to catering event"
- Recipe book → "Add all to a catering event"

### Cupcake (Orders does not exist yet; other tools are currently free)
- **Orders** tab → the new bakery-order feature (built from the retained catering
  code), gated from day one
- **Confirm the line for tools that are free today:** `production` (bake-day
  planner), `priceBook`, `inventory`. The map places them in Pro. This spec makes
  moving them a **one-line change** to `_proFeatures` — but it is a product call
  because a free user loses bake-day planning. **Recommendation:** Pro =
  production + price book + inventory + auto-costing; keep the lightweight
  per-recipe "cost & suggested price" (already in the recipe detail) **free**, so
  a hobby baker can still price one cake without paying.

The catering *code* Cupcake still carries (unreachable since Path A) is the raw
material for `orders`; it is not re-listed here because it is not a user-facing
entry point until Orders is built.

---

## 6. Paywall (`showProSheet`)

One sheet, both apps, themed by brand accent. Contents:
- **What Pro is** — a short, app-specific line ("Run your catering business" /
  "Run your bakery"), then the included list (pulled from §5).
- **Price** — the one-time figure (still TBD in the map; the sheet needs it).
- **Primary action:**
  - Android: **Unlock Pro** → `buyPro()`.
  - Desktop: **Enter license key** field → `activateLicense()`, with a link to
    where to buy.
- **Restore purchase** (Android, always shown — Play requires it).
- Entry context: when opened from a specific locked feature, the sheet leads with
  that feature ("Invoices are part of Pro") for relevance.

Post-purchase: sheet closes, `store` notifies, the locked tile the user tapped is
now live — no restart.

Optional (**decide**, §11): a time-limited free trial. Adds a `trial_started`
timestamp and an expiry check folded into `isPro`. Recommend **skipping for v1**
— it complicates a clean one-time model; add later if conversion needs it.

---

## 7. Platform setup notes

**Google Play** — code is done; this is the console/config checklist to make
purchases live:
1. In each app's Play Console entry, create a **non-consumable in-app product**
   with id exactly `cupcake_pro` / `souffle_pro`, set its price (decision #3),
   and **activate** it.
2. Set an **upload key** and build a signed release (`flutter build appbundle`);
   the app must be uploaded to Play at least on an **internal-testing** track —
   IAP does not work for a sideloaded APK.
3. Add **licence testers** (Play Console → Setup → License testing) so test
   accounts can buy without being charged.
4. Verify on a device signed into a tester account: buy, then a fresh reinstall
   restores ownership, and Restore works.
Already in code: `in_app_purchase ^3.3.0`, the non-consumable flow, the required
Restore control, and graceful "not switched on" copy until step 1 is done.

**Lemon Squeezy (desktop)** — code is done; this is the dashboard checklist:
1. On each app's product, turn on **License keys** and set the **activation
   limit** (e.g. 2 machines) and, if wanted, a length/expiry.
2. Price it (decision #3). Delivery is the licence key on the receipt.
3. Test with a real test licence: activate on one machine (Pro unlocks, works
   after going offline), hit the activation limit on a third, then Deactivate
   from More and confirm the seat frees.
Already in code: `activate` / `deactivate` against the public
`/v1/licenses/*` endpoints over the existing `http` client (no new dependency,
no shipped secret), `instanceId` persisted, and the desktop Deactivate control.
Launch re-validation is intentionally omitted (§8).

---

## 8. Security & honesty

Local entitlement flags can be edited by a determined user, and we accept that.
For a niche, one-time-purchase kitchen app the correct investment is low:
- Play's `restorePurchases` is trustworthy enough on its own for Android.
- A Lemon Squeezy activation with a machine limit is enough for desktop.
- **No** server-side receipt validation in v1 (a real backend for an
  offline-first, no-account app is the wrong trade).
The honest majority pays; the gate exists to make buying the easy path, not to be
uncrackable.

**Known, accepted rough edges** (from the 2026-08-24 cold review; not worth code
for v1):
- `deactivateLicense` clears Pro locally even if the LS `/deactivate` call fails
  offline, so the server seat can stay held. Rare, and re-activating anywhere is
  the recovery. Revisit only if support tickets appear.
- `restore()` times out to "nothing to restore" after 8s, so a real owner on a
  very slow connection may need to tap Restore again.
- The purchase/licence network methods (`buyPro`/`restore`/`activateLicense`/
  `deactivateLicense`) are covered by manual testing only — they depend on
  `Platform` + the `InAppPurchase` singleton + a non-injected `http` client. If
  this grows, inject those to make the outcome-mapping and JSON parsing unit-
  testable.

---

## 9. Testing

- `--dart-define=PRO=true` flips the whole app to Pro with no purchase — the
  primary way to develop and screenshot gated screens.
- Android: Play licence-tester accounts against the internal track; verify buy,
  restore, and a fresh install re-deriving ownership.
- Desktop: a real Lemon Squeezy test license; verify activate, offline-after,
  activation-limit-reached, invalid-key, and deactivate.
- A widget test asserting every `_proFeatures` entry point routes to the paywall
  when `isPro` is false and through when true.

---

## 10. Build order

1. **Gate mechanism** — DONE (2026-08-24), both apps. `entitlement.dart`,
   `pro_service.dart` (stubs), `ui/pro_sheet.dart` (`ProBadge` / `ensurePro` /
   `showProSheet`), store `isPro` / `grantPro` / `clearPro` + persistence, and
   `test/pro_gate_test.dart`. Dev override is the only live source
   (`--dart-define=PRO=true`). Ships nothing user-visible yet — no entry point
   is gated. Cupcake 150 tests, Soufflé 15 tests, analyze clean.
2. **Soufflé gating** — DONE (2026-08-24). Every §5 entry point is gated, so
   the gate is not leaky: the Catering tab shows a `ProLockScreen` upsell for
   free (real `EventsScreen` for Pro), the six "Catering & business" More tiles
   carry a `PRO` badge and route to the paywall, the recipe and recipe-book
   "add to event" actions call `ensurePro`, Home's "New event" is gated and its
   upcoming-events glance is hidden for free, and Search omits events for free.
   Testable end-to-end with `--dart-define=PRO=true`; a widget test asserts the
   Catering tab flips locked→live on grant. 16 tests, analyze clean.
3. **Play IAP** — CODE DONE (2026-08-24), both apps. `in_app_purchase ^3.3.0`
   added; `ProService` implements the Android path — `init()` subscribes to the
   purchase stream and silently restores on launch, `buyPro()` launches the
   one-time flow and resolves on the stream, `restore()` re-derives ownership,
   and any grant calls `store.grantPro(Entitlement.play())` + `completePurchase`.
   Wired into `main()` as a non-blocking `unawaited(proService.init())`. Product
   ids: **`souffle_pro`**, **`cupcake_pro`** (non-consumable). Both APKs build;
   tests + analyze clean. Until the product exists in the Play Console the
   paywall degrades gracefully to "purchases not switched on yet".
   **Remaining (your action — see §7):** create the products in the Play
   Console, upload a signed build to an internal-testing track, add licence
   testers. No more code needed to sell.
4. **Desktop license** — CODE DONE (2026-08-24), both apps. `activateLicense`
   POSTs to the Lemon Squeezy `/licenses/activate` endpoint (keyed by the licence
   itself — no secret shipped), grants `Entitlement.license(key, instanceId)` on
   success, and caches it so Pro then works offline; LS's own error text is
   shown on failure. `deactivateLicense` frees the seat via `/licenses/deactivate`
   and is offered as a "Pro licence — active → Deactivate" row in desktop More.
   `Entitlement` now carries `instanceId`, persisted. Launch re-validation is
   deliberately omitted (see §8) so a paying user never loses access to a blip.
   The licence field is the paywall's existing desktop variant. Soufflé's Windows
   release builds; 17 Soufflé / 151 Cupcake tests, analyze clean.
   **Remaining (your action — see §7):** in the LS dashboard, enable licence keys
   on the product and set the activation limit.
5. **Cupcake Orders** — DONE (2026-08-24). A purpose-built bakery **Order**
   (customer, due date/time, pickup-or-delivery, line items with qty/price/notes,
   deposit, status ordered→baking→ready→completed, notes) with store CRUD and
   persistence — cleaner than bending the catering event, which stays dormant.
   New `Orders` tab (`OrdersTab`, gated via `Feature.orders`) with a list and a
   full editor; the paywall/`ProLock` copy is bakery-specific. Price book and
   inventory in More are now `_proTile` (PRO badge → paywall), and the Planner's
   "Bake days" (production) sub-tab shows a `ProLock` for free — the meal planner
   and shopping list stay free. `ProLockScreen` was split into a reusable
   `ProLock` body for embedding in a tab. Verified running on Windows (Orders
   live in the sidebar with Pro on); Android + Windows build; 158 tests
   (7 new for Orders), analyze clean.
6. **Companion app** — separate track, later.

Steps 1–2 are the foundation and unblock everything; 3 and 4 are independent of
each other and can go in either order.

---

## 11. Decisions — locked 2026-08-24

1. **Cupcake's free/Pro line** — LOCKED: Pro = bake-day planner + price book +
   inventory + auto-costing. Free keeps the per-recipe "cost & suggested price".
   Encoded in `proFeatures` (`lib/entitlement.dart`).
2. **Trial** — LOCKED: no trial in v1.
3. **Price points** — LOCKED 2026-08-24, one-time (no subscription):
   - **Cupcake Pro** — $14.99 phone/tablet (Play), $39 desktop (own store)
   - **Soufflé Pro** — $24.99 phone/tablet (Play), $59 desktop (own store)
   Wired into each paywall (`_kPriceMobile` / `_kPriceDesktop` in `pro_sheet.dart`).
   These are the USD anchors; the Play price shown to a buyer is whatever the
   Play Console lists in their local currency, so set the console prices to match.
   Optional launch pricing (seed reviews, then raise): Cupcake $29/$44 → $39/desktop
   and Soufflé $44/desktop → $59; companion app free (a desktop-licence perk).
4. **Soufflé's Pro tabs** — LOCKED: visible + `PRO` badge.

---

## 12. Rough effort

- Steps 1–2 (mechanism + Soufflé gating): ~1 focused build session.
- Step 3 (Play IAP): ~half a session plus Play Console setup and a test cycle.
- Step 4 (desktop license): ~half a session plus Lemon Squeezy setup.
- Step 5 (Cupcake Orders) is its own project, sized separately.
