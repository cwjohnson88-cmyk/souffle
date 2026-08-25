# Go-live checklist — Cupcake & Soufflé Pro

Everything in the apps is built, reviewed, and committed. This is the remaining
work to actually sell — none of it is code. Work top to bottom; the one true
blocker is signing (Phase 0), because in-app purchases do not work on a
sideloaded APK.

Reference values are in the [Appendix](#appendix--exact-values). The design and
gate details live in [PRO_GATE_SPEC.md](PRO_GATE_SPEC.md).

Scope: **Android (Google Play)** and **Windows desktop (your own store)**. iOS and
macOS are out of scope for this launch.

---

## Phase 0 — prerequisites (the blocker)

- [ ] **Google Play Developer account** ($25 one-time), if not already held.
- [ ] **Lemon Squeezy account** with a store set up (you already sell through it).
- [ ] **A privacy policy URL** that is publicly reachable (Play requires it; see
      Phase 3). Host it on the practicalpath site.
- [ ] **Create an upload keystore** and wire release signing — the apps are still
      **debug-signed**, which cannot go to Play. Do this once per app:
  ```bash
  keytool -genkey -v -keystore upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
  ```
  Put it outside the repo, then add `android/key.properties` (git-ignored):
  ```
  storeFile=/absolute/path/upload.jks
  storePassword=…
  keyPassword=…
  keyAlias=upload
  ```
  and a `signingConfigs { release { … } }` block wired into `buildTypes.release`
  in `android/app/build.gradle.kts`. Keep the keystore backed up — losing it means
  never updating the app again.
- [ ] Build a **signed App Bundle** for each app and confirm it is release-signed:
  ```bash
  flutter build appbundle --release
  ```

---

## Phase 1 — Google Play (do for each app)

Product IDs and prices are per app — see the Appendix.

- [ ] Create the app in Play Console (name, default language, category = Food & Drink).
- [ ] Upload the signed `.aab` to an **Internal testing** track first.
- [ ] Create a **one-time (non-consumable) in-app product**:
  - Cupcake → product ID **`cupcake_pro`**, price **$14.99**
  - Soufflé → product ID **`souffle_pro`**, price **$24.99**
  - Set the price in every market you sell in (Play localizes; keep parity with
    the USD anchor). **Activate** the product.
- [ ] Add **license testers** (Setup → License testing) so your test accounts buy
      without being charged.
- [ ] Enroll in Play's **reduced service fee** (15% under $1M/yr) if eligible.
- [ ] Complete the required forms (Phase 3) — Play will not let you publish without them.
- [ ] Promote Internal → Closed/Open testing → **Production** once the smoke test
      (Phase 4) passes.

> Until the product is active in the console, the in-app paywall shows
> "purchases are not switched on in this build yet" — by design, no crash.

---

## Phase 2 — Desktop, via Lemon Squeezy (do for each app)

- [ ] Create/confirm a **product** for each desktop app.
- [ ] Turn on **License keys** for the product.
- [ ] Set the **activation limit** (recommend **2** machines) and no expiry.
- [ ] Set the price:
  - Cupcake desktop → **$39**
  - Soufflé desktop → **$59**
- [ ] Build the desktop release and package it for download:
  ```bash
  flutter build windows --release
  ```
  (Zip `build/windows/x64/runner/Release/`, or wrap it in an installer later.)
- [ ] Put the download + buy link on the practicalpath site. Delivery is the
      license key on the Lemon Squeezy receipt; the buyer pastes it into the app.

> The desktop app is **bring-your-own AI key** (as is mobile) — no key ships in
> the binary.

---

## Phase 3 — store listing & compliance (Play)

- [ ] **Listing copy** — short + full description. Lead with the free cookbook;
      name Pro as a one-time unlock, no subscription.
- [ ] **Graphics** — app icon (done), feature graphic, and **screenshots** for
      phone and 7"/10" tablet. Capture the real app (free home, a recipe, Cook
      Mode, and the Pro upsell).
- [ ] **Privacy policy URL** (Phase 0).
- [ ] **Data safety form** — disclose accurately:
  - No account, no analytics, no ads; recipes and settings are stored **on the
    device**.
  - When the user uses an **AI feature** (scan / look-up / import / nutrition),
    the recipe text or photo is sent to **Google's Gemini API using the user's
    own key**; "Import from a link" also fetches the page they paste.
  - Nothing else leaves the device.
- [ ] **Content rating** questionnaire (this is a utility app — straightforward).
- [ ] **Target audience** = adults / general; not directed at children.

---

## Phase 4 — smoke test before you submit (per app)

On a device signed into a **license-tester** account, from the Internal track:

- [ ] Fresh install → app is **free**; the Pro tab shows the upsell, Pro More
      tiles show the **PRO** badge.
- [ ] Open the paywall → the **price shows** ($14.99 / $24.99).
- [ ] **Buy** Pro → the gated area unlocks with no restart.
- [ ] Force-stop and reopen → still Pro (persisted).
- [ ] **Uninstall and reinstall** → tap **Restore purchase** → Pro returns.
- [ ] Verify a genuinely free feature is still free (per-recipe cost, meal
      planner, shopping list, converter, cookbook PDF).

Desktop (with a real test license):

- [ ] Paste the key → **Activate** → Pro unlocks.
- [ ] Go offline, reopen → still Pro.
- [ ] Hit the **activation limit** on a third machine → the LS error shows.
- [ ] **Deactivate** from More → the seat frees.

---

## Phase 5 — launch & after

- [ ] (Optional) **Launch pricing** to seed reviews, then raise: Cupcake $29/$44,
      Soufflé $44/desktop, rising to the anchors after the first weeks.
- [ ] Publish to Production on Play; publish the desktop buy links.
- [ ] Watch the first days of reviews and refunds.
- [ ] **Later, not now:** the free **desktop companion** phone app (a remote for a
      desktop license — a separate Play listing), and — only if there is real
      demand — a hosted-AI add-on (the one piece with a per-use cost).

---

## Accepted caveats (already decided — not blockers)

From the 2026-08-24 cold review, consciously accepted for v1 (see PRO_GATE_SPEC §8):

- **A refund/chargeback keeps Pro.** Entitlement is cached and never revoked,
  because auto-revoking would risk cutting off paying users on a transient signal.
  The fix, if ever needed, is server-side receipt validation — out of scope.
- **Offline license deactivation can hold a server seat.** Rare; re-activating
  anywhere recovers it.
- **Purchase/license network paths are covered by manual testing** (Phase 4), not
  unit tests — hence this smoke test matters.

---

## Appendix — exact values

| | Android app ID | Play product ID | Play price | Desktop price |
|---|---|---|---|---|
| **Cupcake** | `com.practicalpath.cupcake` | `cupcake_pro` | $14.99 | $39 |
| **Soufflé** | `com.practicalpath.souffle` | `souffle_pro` | $24.99 | $59 |

- Play product type: **non-consumable** (one-time).
- Both apps require a **Restore purchase** control — present in the paywall.
- AI is **bring-your-own Gemini key**, free, and never gated.
