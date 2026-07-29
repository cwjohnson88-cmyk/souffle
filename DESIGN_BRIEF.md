# Recipe Builder — Design Brief

A blank, build-your-own recipe app. Same structure / design / layout / feel as
**Hungry for Thailand**, but with **no pre-loaded recipes or photos** — every
recipe is created by the user. Forked from the hungry-app shell.

## The core idea
People love photographing their food when they eat out. This app turns that into
a living, personal cookbook: snap the dish, build a recipe profile around it,
keep the restaurant menu as a souvenir, and either look up how to recreate it or
write your own from scratch.

## Features

### 1. Capture a dish (from a restaurant or your own kitchen)
- Take a photo of a dish → **auto-saves the date** → a box pops open to label the
  **dish name** and the **restaurant** (or "home").
- Take photos of the **menu** — saved as a keepsake/souvenir to remember the place.
- Notes: what else came with the dish, how it was prepared (from the menu name
  or your memory).
- **Heat indicator:** add however many 🌶️ chilies you want to mark spiciness
  (works both when building a recipe and when noting a restaurant dish).

### 2. Look it up online (recreate the dish)
- Search online by the meal name + sides + how it was cooked
  (e.g. "filet mignon, well done") → the app finds/produces the recipe needed to
  recreate the dish as closely as possible, and fills it into the recipe profile.

### 3. Create a recipe from scratch
- A blank recipe with the **same box structure as Hungry for Thailand** — tap a
  box to fill it in: **Ingredients**, **Method (steps)**, and a **Notes** box
  below, plus name / Thai-or-subtitle line / serves / time / **heat (chilies)** /
  photo.

### 4. Your recipe books
- Organize saved recipes into your own book(s)/collections.
- Favorites, make-next, shopping list — reuse the existing shell.

### 4b. Meal planner (ROBUST — much more than Hungry for Thailand's)
Researched top apps (Paprika, Plan to Eat, Mealime, Samsung Food, Eat This Much,
AnyList, PlateJoy). **Table-stakes to nail** (users churn without these):
- Calendar views: **day / week / month**, **drag-and-drop** recipes onto days,
  assign to **breakfast/lunch/dinner/snack** slots, multiple meals per slot,
  custom meal types, notes per day.
- **Recurring/repeat meals, copy a day/week, reusable multi-day menu templates**
  (a weak spot in most apps → we do it well).
- **Auto shopping list** from the plan: **grouped by grocery aisle**, **quantity
  merge/consolidate** across recipes ("2 cloves + 1 clove = 3 cloves"), check-off,
  manual items, multiple lists, a "staples" recurring list.
- **Recipe scaling to servings**; unit display (1 cup / 200 g).
- **Household sharing / real-time sync** of plan + lists.
- **Dietary filters**: diet types, allergy exclusions, disliked-ingredient
  exclusions.
- **Nutrition/macros** per serving (cals + protein/carb/fat) with optional
  daily/weekly targets & goal presets.
- **Reminders/notifications**; **iCal/Google Calendar sync**; print/export.
- **Data export/backup** (Yummly shut down with no export and users lost
  everything — trust wedge).

**Differentiators — make ours BETTER than the incumbents:**
1. **Smart leftover routing ("cook once, eat twice")** — extra servings auto-
   placed into a later slot; don't re-buy. (No one does this well.)
2. **Adaptive re-planning** — mark a meal "skipped/didn't cook," and it rolls the
   already-bought ingredients forward + re-suggests instead of leaving a dead
   slot + wasted groceries.
3. **Waste-reduction / "use it before it expires"** — pantry expiry drives nudges
   ("spinach expires in 2 days → 3 recipes") + a weekly waste score.
4. **Photo-based pantry** — snap fridge/receipt to populate pantry; recipes
   suggested from what you have; pantry auto-decrements after cooking.
5. **Budget mode** — set a weekly grocery budget, live running cost tally, swap to
   cheaper equivalents to stay under.
6. **Ingredient-overlap optimizer** — auto-plan a week that reuses the same
   perishables across meals to cut cost + waste.
7. **"Plan around what I have"** — pantry-first week generation from existing stock.
8. **Batch-cook / meal-prep scheduler** — Sunday-prep view grouping shared prep
   steps + total active prep time.
9. **Conversational plan editing** — "make Thursday vegetarian and cheaper" →
   re-solves the plan + diffs the shopping list (uses the AI we're already adding).
10. **Per-person household profiles** — satisfy a keto adult + allergy kid at once,
    portioned per member.

### 5. Photos & sharing
- Take pictures of what you made; attach multiple photos per recipe.
- Share a recipe (photo + full recipe) with friends via text/email/social —
  reuse the existing share flow.

### 6. Products / links page
- A page to add **Amazon / mail-order links** for products the user likes or
  wants handy (their own editable version of the "About Thai Cooking → Brands"
  Amazon links).

### 7. Export
- Export recipe files off the app so users can compile them elsewhere or do
  something else with them. (Format TBD — see decisions.)

## Competitor feature checklist (RecipEase + ReciMe, Crouton, Paprika, Mela)
Researched the AI recipe-capture / organizer category. **RecipEase** (recipease.
kitchen; iOS "RecipEase: AI Recipe Scanner"; also Google Play; freemium) does:
AI Pantry Chef (snap fridge → recipe), generate by diet/cuisine/random, AI photo
+ **cookbook/handwritten OCR scan**, **social import** (TikTok/Instagram/web),
custom collections, powerful search, full editing, offline access, a **Discover
feed + reviews**. RecipEase LACKS: real grocery list, nutrition, export,
products/affiliate links → our openings.

**Master checklist — build these ([TS]=table-stakes to match, [NH]=nice/differentiator):**
- Capture/Import: [TS] OCR scan of physical/handwritten recipes; [TS] web-URL
  import; [TS] social import (TikTok/IG/YouTube/Pinterest/FB via share-sheet);
  [TS] screenshot/gallery import; [TS] share-extension entry; [NH] browser
  extension; [TS] multi-photo per recipe; [TS] manual create.
- AI: [TS] "cook from what you have" (photo/typed pantry → recipe); [TS] generate
  by diet/cuisine/random; [NH] AI recreate-a-restaurant-dish (our hook); [NH] AI
  cleanup/structuring of OCR & social captions; [NH] AI-suggested title/tags/time.
- Organization: [TS] recipe box; [TS] collections/cookbooks/categories + tags;
  [TS] search & filter; [TS] full edit; [TS] offline.
- Cooking: [TS] cook mode (full-screen, keep-awake, ingredient check-off,
  step-highlight); [TS] in-step timers (multiple); [TS] scale by servings; [TS]
  unit conversion; [NH] pin/switch multiple active recipes.
- Shopping/Pantry: [TS] auto grocery list, aisle-sorted + consolidated (RecipEase
  gap); [NH] pantry tracking. (See the robust meal planner above.)
- Sharing/Export: [TS] cross-device cloud sync; [TS] share a recipe; [NH]
  household sharing; [NH] community feed+reviews; [NH] EXPORT (our hook).
- Nutrition: [NH] per-serving cals/macros.
- Monetization: [TS] freemium w/ import/AI cap + monthly/annual subs; [NH]
  products/Amazon affiliate page (our hook).

**Our combination NONE of them have:** restaurant-dish capture (auto-date +
restaurant metadata), menu-photo keepsakes, AI recreate-this-dish, **heat/chili
ratings**, export, and the **products/Amazon links** page.

## Reused from Hungry for Thailand (the shell)
Theme + light/dark + font-size settings; nav shell; recipe-detail layout
(photo-on-top, stacked ingredients/method/notes); search; favorites; make-next;
meal planner; shopping list; per-recipe notes; user photos (camera/gallery);
share flow; heat 🌶️ marks; branded wordmark + opening cover-splash pattern
(rebranded); the icon/frame design language.

## What's genuinely new (the build)
- **User-owned recipe data** (create/edit/delete), stored in app storage instead
  of bundled read-only JSON.
- Photo capture with metadata (date auto, name + restaurant prompt).
- Menu-photo keepsakes tied to a place.
- Online look-up → recipe fill.
- Products/links page (user-managed).
- Export.

## Decisions
1. **Online look-up = AI fills the recipe.** User enters the dish (name + sides +
   how it was cooked); a free AI (Gemini keys already on hand) generates the
   best-guess recipe and **auto-populates the boxes**. Needs internet.
2. **⭐ HARD REQUIREMENT: every recipe — AI-filled OR hand-made — must build and
   look EXACTLY like the Hungry for Thailand recipe format** (same box structure,
   fonts, layout, styling). The AI output must be parsed into the same
   Ingredients / Method / Notes structure and render identically. This is why we
   fork the HfT recipe-detail layout verbatim.
3. **Storage:** local (JSON files / small DB) in the app documents dir —
   offline-first, matches the stack. (Chosen by us.)

## Still open (revisit later, not blocking)
- **App name + branding** (wordmark, icon, cover, package id) — TBD.
- **Export format** — user's answer focused on auto-populate/format instead;
  default plan = JSON (backup/re-import) + PDF cookbook, confirm at build phase 5.
