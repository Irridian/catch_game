# Changelog

Technical changelog for GameCatch. Every change lands here as it settles, with
file names and the reasoning behind it. User-facing release notes are distilled
from this file later.

## [Unreleased]

### Added

- **Design token layer in `frontend/lib/core/theme.dart`.** The file previously
  held five colours and three widget themes while screens hardcoded everything
  else. It is now the single source of truth, structured after the Booklytics
  `tokens.css`: `AppColors` (surfaces, accent with 8/10/12/18/28/35 % steps,
  four text levels, three border strengths, status colours, rarity colours),
  `AppSpacing` (4/8/12/20/32/48), `AppRadius` (6/8/16/24/full), `AppShadows`
  (card, glass) and `AppText` (dialog title, section label, body).
- **Shared modal shell `frontend/lib/core/widgets/app_dialog.dart`.** Ported
  from the Booklytics `RateUsModal` anatomy so every window in the app is built
  from one place: a 168 px hero band (165° gradient, paw texture, pulsing
  radial glow, floating subject), full-width separator, centred body capped at
  320 px, and a centred action row. Includes `AppDialogHint` (inset callout
  card) and a step-progress strip.
- **Three hero treatments, switchable at runtime.** `HeroStyle.motif` draws a
  bespoke vector per screen via `_MotifPainter` (hex-sector honeycomb with a
  pin, viewfinder brackets with a scan line, fanned card stack, two merging
  orbits with a spark, a receding paw trail); `HeroStyle.medallion` seats the
  step icon on a gradient plate ringed by a dashed orbit rotating once per
  16 s; `HeroStyle.duotone` layers a 132 px ghost silhouette under the crisp
  icon. `HeroMotif` values are supplied per onboarding step.
- **Inter as the app font.** Booklytics ships Inter through `@fontsource`,
  which only carries `.woff` — a format Flutter cannot load — so the five
  static weights (400/500/600/700/800) from the official Inter 4.0 release are
  vendored in `frontend/assets/fonts/`, registered in `pubspec.yaml` and set as
  `ThemeData.fontFamily`, i.e. app-wide rather than per widget.
- **`backend/.env`.** `app/core/config.py` reads `env_file: ".env"` while the
  repository ships `backend/backend.env`; without the copy the server dies at
  import time on the required `SUPABASE_URL` field.

- **Home surfaces game state instead of repeating navigation.** Four new
  blocks, each rendered only when it has something to say: sector income
  (holdings count, 24 h countdown, `claim_sector_rewards()` button — a payout
  mechanic that existed in `sectors.sql` with no entry point in the UI);
  "needs attention" (pets recovering via `injured_until`, live walk buffs via
  `walk_buff_*`, and a countdown to the next meat lure derived from
  `last_lure_use_time` + 12 h); latest catch; and a horizontal squad strip.
  Pet cards open `PetDetailScreen` with a fully populated `Pet`, built from the
  same translation mapping Fusion and Album use. Pull-to-refresh plus a 30 s
  ticker keep the countdowns honest without refetching.

- **The lit stage, `frontend/lib/core/widgets/pet_stage.dart`.** A hoop drawn as
  a band with real thickness (two rims `ringDepth` apart with a shaded wall
  between them, visible only along the front arc because the top face hides it
  on the back), a lattice cage whose 24 spokes start on points of the rim
  ellipse and climb to the matching points of a top hoop that flattens as it
  rises, a floor glow clipped to the hoop, and the cutout haloed in the same
  colour. Public `PetStage(url:, tone:)`; Home lights it with the accent, a pet's
  own profile with its rarity colour, and every hard-coded accent inside the
  painters became `tone` (the rim highlight is that hue lifted 28 % toward
  white). Lives in `core/` because two features draw it — it started private
  inside `main_hub_screen.dart`, where the profile could not reach it.
- **Cutout-aware lattice masking.** `_resolveSubject` scans the decoded PNG for
  its opaque bounding box *and* a per-column profile of the topmost opaque
  pixel. That profile is closed off at the bottom of the stage into a footprint
  path and punched out of the cage with `BlendMode.dstOut`, so the mesh never
  shows through the daylight between a pug's legs — the gaps are transparent but
  are not "behind" the animal. Toggled by `maskCage`.
- **Two stage animations, on the profile only** (`animateCage`): a band of light
  climbing the cage on a 2.6 s loop, and the hoop's own glow breathing on a
  3.4 s reversing loop with `easeInOut`. The sweep is drawn at two phases an
  octave apart, each with a fade-in/fade-out envelope, so one band leaves through
  the top exactly as the next enters at the rim; its shader spans 35 % past the
  cage in both directions so a band can sit partly outside without its gradient
  stops leaving 0..1. Breathing moves opacity, stroke width and blur radius
  together — a glow that only changes opacity reads as a flicker. The two periods
  are deliberately not commensurate so the effects never land as one pulse.
- **TEMPORARY: the stage tuner** (`StageParams`, `stageTuning`, `_StageTuner`).
  Thirteen sliders and a toggle over a live stage, floating above the bottom of
  Home so the scene stays on screen while the numbers move; collapsed by default
  and remembers that, because open it covers Your Squad entirely. `Save as
  Defaults` writes the set to `SharedPreferences` and copies it to the clipboard.
  The chosen numbers are baked in as `StageParams` defaults; delete the class,
  the notifier and the panel when the stage is settled.
- **`PetBackdrop`, `frontend/lib/core/widgets/pet_backdrop.dart`** — six
  procedural card backdrops (aura, spotlight, rings, lattice, dust, horizon) over
  a shared tonal wash and vignette, bound to rarity: Foundling gets the quietest
  scene at 0.45 intensity, Phantom the spotlight at 1.25. Variant and glow both
  come from the tier, so the backdrop is a legible read of it. **Currently unused**
  — the Library-style squad rewrite dropped it; keep or delete with the next pass.
- **`AppColors.forRarity`** in `theme.dart`, so the five tier colours have one
  source. `rarityColor()` in Home now delegates to it; `pet_detail_screen`,
  `walk_screen` and `profile_screen` still carry their own copies.

### Changed

- **Pet Profile rebuilt.** The photo block is now the same `PetStage` Home uses
  for the latest catch, lit in the pet's rarity colour and with both animations
  running; `InteractivePetImage` was deleted along with it. The page-wide rarity
  gradient behind the content is gone. Rarity badge, walk readiness and the XP
  bar were folded into the KPI card as its header and footer instead of stacking
  as separate rows above it.
- **The KPI card, ported properly the second time.** `components.css` defines
  the cell twice: the base at line 862 (filled `bg-02` card) and a mobile
  override at 1285 (`background: transparent; border: none`). I copied the mobile
  one first, which turned each figure into its own bordered tile — the reference
  is *one* dark panel with bare cells inside it. Now: panel on `surface` with a
  glass hairline at radius 16, header row, a strip of transparent cells split by
  hairlines (figure 18/w700 above, 10px muted caption below), and a footer bar
  with a reading at each end — the same anatomy as stars + KPIs + progress on a
  book.
- **Battle Statistics reshaped into two columns** inside that card: Offense and
  Defense side by side across a vertical hairline, each with its heading, the
  won·lost pair in green and red, and a bar whose green share is that category's
  win rate. The overall rate stays as the card footer. Every figure the old
  bordered panel showed is still there; the radial dial became the footer bar.
- **Details as three tiles** — Charm, Speed, Might each as a card with icon,
  figure, name and a track to the 100 ceiling. The increment button moved onto
  the tile and only appears when there are unspent points; it used to sit in the
  row permanently.
- **The uppercase came out of the dictionary, not the screens.** Stripping
  `.toUpperCase()` changed nothing because `localization.dart` stores the values
  shouting: `'details': 'DETAILS'`, `'might': 'MIGHT'`, `'phantom': 'PHANTOM'`,
  `'tactical_air_support': 'TACTICAL AIR SUPPORT'` and so on. Rewrote them in en
  and ru — this also quiets Album filters, squad chips and Fusion, which read the
  same keys. `fontFamily: 'monospace'` is gone from Pet Profile too; it was on
  two dozen labels and was most of that screen's terminal look.
- **Catch button.** A pill at 58 px with the label optically centred (a `Stack`,
  so the trailing content cannot push it off centre) and the price stated on the
  control that charges it: `-1` and the lure icon. The lure icon is the project's
  own `Icons.cookie`, already used for meat in `camera_screen.dart:446` and in
  `map_screen.dart`; `Icons.grain` is the bird equivalent. The line under the
  button is gone, and the refill countdown went with it — `_untilNextLure`,
  `_lastLureUse`, `_lureInterval` and the `last_lure_use_time` column were
  dropped from Home. **Home no longer shows when the next lure arrives.**
- **The header chip shows meat lures instead of coins** (`game_header.dart`):
  coins are not spent anywhere on that screen. `coins` left the query and the
  state with it.
- **Palette moved again, to the Booklytics `steel_blue` theme (Steel Frost).**
  Ported whole from `tokens.css` rather than eyeballed from the swatch preview:
  background `#0E1318`, surfaces `#1A2129` / `#25303C`, accent `#7FA8D4` with
  hover `#9BBDE0`, text `#E4EBF2` / `#B4C2D2` with muted at 58 % and faint at
  32 %, borders `rgba(150,168,190, .14/.18/.34)`, error `#FB7185`. The border
  alphas are the theme's own — our earlier port had `borderGlass` at 20 % where
  the theme says 14 %, which is part of why every element read as a boxed-in
  debug panel. Rarity colours were left on the old scale on purpose and now
  clash with the accent (`stray` `#4CA6FF` vs accent `#7FA8D4`) — open question.
- **Bottom navigation rebuilt from the Booklytics `#mobile-nav` recipe**
  (`frontend/lib/features/home/home_screen.dart`): 64 px + gesture inset,
  `BackdropFilter` blur 20 under `background` at 92 % alpha, top hairline of
  accent at 12 % instead of a grey border, inactive items at 40 % of the text
  colour, labels uppercase 10/w600 with 0.5 tracking. The raised centre is a
  76×70 slab at radius 18 overhanging by 22 px, filled with an accent gradient
  `.60 → .32`, bordered at `.38`, shadowed `0 10 22`. Requires
  `Scaffold.extendBody: true` — without it Flutter lays the body *above* the
  bar, leaving nothing behind the blur, and the glass reads as a flat slab.
  Home's list gained 110 px of bottom padding to clear it.
- **`Collection` → `Pets` in the tab bar, with a paw icon** instead of the
  briefcase: the old label was twice the length of its neighbours. All five nav
  labels now go through i18n (`nav_scan`/`nav_pets`/`nav_map`/`nav_walk`,
  en + ru) — they were hardcoded `isRu ? … : …` ternaries.
- **Your Squad rebuilt after the Booklytics Library**
  (`frontend/lib/features/home/widgets/squad_views.dart`): the same data in
  three views — a full-bleed `list` row (edge to edge like
  `grid-column: 1 / -1`, divider instead of card chrome), a 3-column `grid`
  with 2:3 covers, and a 4-column `compact`. Switched by the `.lib-fv-btn` icon
  trio in the section header; choice persisted. Cards follow `.book-card`: a
  white wash with an accent hairline, not a grey box.
- **No horizontal scrolling in Your Squad.** It was a fixed-height horizontal
  strip; it is now a grid inside Home's own vertical scroll, showing the whole
  collection instead of the first five plus a "+N more" tile.
- **Sorting is a real control, not a chip row.** The section header shows the
  current key and its direction (`↓ Rarity`); tapping opens a sheet with the
  four keys, and tapping the active row flips direction, so key and direction
  live in one gesture. Ties break on the next most useful key so the order
  inside a group of equals never looks arbitrary. `_pets` stays in catch order —
  the hero is specifically the latest catch and must not follow this sort.
- **Palette previously moved to the Booklytics `navy_sand` theme**: background `#0b1723`,
  surfaces `#142638` / `#1d344a`, sand accent `#c8a97a`, text `#F4EEDF` with
  four muting levels, borders keyed to `#bbaa8f` rather than to the accent (as
  in the source theme). A warm accent on a cold ground is what gives the hero
  its contrast; the earlier same-hue attempts read as flat.
- **Buttons follow `.btn-primary` / `.btn-secondary` from the Booklytics
  `global.css`**: pill shaped (`StadiumBorder`), primary 12×28 at 14/700 on the
  accent with dark label, secondary 10×18 at 13/600 on an 8 % accent wash with
  a 28 % border. An earlier pass used the 8 px radius from `components.css`,
  which is a different button family and reads as square.
- **`onboarding_guide_dialog.dart` rebuilt onto `AppDialog`.** The five
  per-step neon accents (cyan / pink / amber / purple / green), the hardcoded
  `0xFF0C1A1A` card, the 60 %-opacity glowing border and the ad-hoc radii
  (24/14/12/2) and paddings (22/16/14/12/10) are gone; only step logic, tab
  switching and the `has_seen_onboarding` write remain untouched.
- **Bottom navigation in `home_screen.dart` unified.** Four per-tab accent
  colours and the blue gradient Hub button were replaced by the single theme
  accent; `_buildNavItem` lost its `activeColor` parameter.
- **`settings_screen.dart` moved onto tokens**: `monospace` dropped from the
  app bar and section captions, spacing and dividers taken from the scale,
  `activeColor` overrides removed now that the theme carries them.
- **UI strings de-emojified and de-shouted (`core/localization.dart`, both
  locales).** Onboarding titles and hints lost their leading emoji (🗺️ 📸 🎒
  🔮 👟 👇) since the window now carries its own icon; buttons went from
  `NEXT ➡️` / `GOT IT! PLAY 🚀` to `Next` / `Start Playing` (`Далее` /
  `Начать игру`) with Material icons supplying the arrow and the play cue.
- **Home rebuilt as a dispatcher rather than a report**, after a UX and a
  visual audit of both codebases. The six-cell stat grid is gone: three of its
  cells duplicated the top bar (and disagreed with it — the top bar filters
  `['cat','dog']`, Home counted birds too), and a number without a verb is a
  dashboard, not a game screen. Level, coins and the collection count moved to
  a single top line and the squad header; lures moved onto the primary button;
  sectors became a row; injured pets became a dot on the pet tile. The newest
  catch is now the one large object — a 208dp card with an out-of-focus bloom
  of its own photo, a rarity-tinted radial glow, a 26dp lattice used exactly
  once on the screen, and the cutout standing 176dp on the card's bottom edge.
  Cutouts render with `BoxFit.contain` bottom-aligned and a shadow cast from
  the alpha: the silhouette is the asset and `cover` was cropping it. Exactly
  one accent fill exists at a time — the "Catch a pet" button carrying the lure
  pips and refill countdown; Fusion and Tutorial dropped to text links, and
  Fusion only appears when `fuse_pets` would actually succeed (level 8, 1000
  coins, five of one type and rarity) instead of leading to an exception.
  Type scale widened from 9.5–16 to 30/24/18/14/12/10 with tabular figures on
  everything that counts or ticks and negative tracking on display weights.
- **Home laid out after the Booklytics "Year in Review"** (`Statistics.tsx`,
  the `.yr-tap-tile` family) rather than as a stack of large cards: a hero
  header, then a three-up stat grid (white 3 % wash, `border-glass`, radius 12,
  16px accent icon, 16/800 value, 9.5/700 uppercase label at 0.06em, chevron
  affordance, `scale(0.96)` on press) covering pets, sectors, lures with their
  refill countdown, level, coins and injured count; a two-up highlight grid on
  a lighter wash (white 2.5 %, 7 % hairline) for latest catch, strongest pet,
  live buff and time to payout; the claim call-to-action shaped like the
  year-comparison chip; and the two remaining entries as `.btn-ghost` pills.
  Tokens added: `cardWash`, `tileWash`, `tileWashSoft`, `borderHairline`.
- **Pet photos degrade gracefully.** `cutout_photo_url` can 404; the browser's
  broken-image glyph was showing through. `_PetPhoto` now falls back to a paw
  on a surface tile for both the error and loading states.
- **Hub renamed to Home** (`nav_home` key; the bottom-bar label no longer uses
  an inline `isRu ?` ternary).
- **Navigation duplicates removed from Home.** The welcome card repeated the
  avatar, level and coins already in `TopBarHeader`; the map banner and the
  Scanner / Collection / Walk / Profile cards repeated the bottom bar and the
  top-bar profile button — roughly four fifths of the screen was a second menu.
  Only Fusion Altar and Tutorial remain, as compact tiles: neither has another
  route into it.
- **`frontend/lib/core/api_client.dart`** — `baseUrl` repointed at the current
  Cloudflare quick tunnel; the committed one was dead.
- **Generated plugin registrants for the desktop targets regenerated** by
  `flutter pub get` under the current SDK: `linux/flutter/*`,
  `macos/Flutter/GeneratedPluginRegistrant.swift`, `windows/flutter/*`. Not
  hand-edited — they are tracked, so they surface in the diff.

### Fixed

- **Pet Profile rendered as a blank page with only a back button.**
  `BoxConstraints forces an infinite height` at `pet_detail_screen.dart:417`: the
  KPI row used `CrossAxisAlignment.stretch` to make its cards equal height, but
  stretching only works once the row's own height is known, and this one sat in a
  column with no upper bound — so Flutter passed `h=Infinity` to the children and
  the first KPI row took the whole screen's layout down with it. Wrapped in
  `IntrinsicHeight`, which measures the content first.
- **Scroll stutter on Home — measured rather than guessed at, after two wrong
  fixes.** `dumpsys gfxinfo` reports nothing for a Flutter app (it renders past
  HWUI), so the numbers came from `showPerformanceOverlay` on a profile build:
  **UI 0.8 ms/frame average, raster 18.1 ms average with 86.6 ms peaks** against
  a 16.7 ms budget. The Dart side was never the problem; rasterisation was.
  What was actually costing frames:
  - `_RarityGlow` opened a `saveLayer` per card to multiply a horizontal gradient
    by a vertical fade — thirteen offscreen targets a frame. Replaced by a single
    radial gradient stretched sideways through a custom `GradientTransform`, so
    one shader falls off fast vertically and slowly horizontally. No layer, no
    second pass.
  - Every squad card is now its own `RepaintBoundary`, so scrolling re-composites
    instead of repainting gradients and photos.
  - The nav bar's blur went from sigma 20 to 8 (cost scales with sigma and it
    re-reads the scrolling content every frame), and the raised centre button
    lost its own second `BackdropFilter` — the bar beneath it already blurs.
  - Squad photos decode at `cacheWidth` 220–240 instead of native PNG size.
  Honest status: on the emulator the user still reports stutter. The emulator
  runs SwiftShader (`Pipeline=Skia (OpenGL)`, no hardware GPU), where blurs and
  layers cost disproportionately — but that is an explanation, not a verdict.
  Needs a real device and a DevTools timeline before claiming it is fixed.
- **The hero stage repainted on frames that had no reason to.** Both stage
  painters returned `shouldRepaint => true` — set while the live tuner needed
  slider feedback and never reverted — so any rebuild, including the 30 s ticker,
  redid a `saveLayer`, four `MaskFilter.blur` passes, a `Path.combine` and two
  full-size blurred draws of the cutout. Restored value comparison (`StageParams`
  gained `==`/`hashCode` for it), wrapped the stage in a `RepaintBoundary`, and
  cached the halo: it is rasterised once into a `ui.Image` via `toImageSync`,
  keyed by subject, box and strength, with a 64 px margin so the bloom is not
  sliced off square.
- **Gradients stepped in visible bands.** Skia draws gradients exactly, and a
  wide ramp from a low alpha to zero over a near-black page spans only a few
  dozen 8-bit values, so each step is 12–18 px wide. A 64×64 noise tile,
  generated once and repeated at 3 % over the gradient, scatters the boundaries.
  The emulator makes it worse but is not the cause.
- **The lure cost was stated wrong.** "1 lure per catch" ignored
  `lure_minigame_screen.dart:418`, where `_decrementLureOnMiss` charges a lure
  for a *missed* throw — you pay per attempt, not per animal caught.
- **Rarity gradient banded across the squad list.** The tier colour was a plain
  horizontal `LinearGradient` filling the whole row rectangle, so it reached the
  top and bottom edges; two rows of the same tier welded into one block with a
  hard seam at every boundary. `_RarityGlow` now draws the horizontal gradient
  into a layer and multiplies it by a vertical fade (`BlendMode.dstIn`), so each
  row's glow is an island that never touches its own edges.
- **Modal failed to render at all.** The action row used
  `crossAxisAlignment: stretch` inside a `mainAxisSize.min` column, which asks
  for infinite height: `BoxConstraints forces an infinite height` was thrown
  during `performLayout` and the dialog silently never appeared. Wrapped in
  `IntrinsicHeight`, the Flutter equivalent of CSS `align-items: stretch`.
- **Hero band collapsed to 230 px and hugged the left edge**, dragging the
  close button to the middle of the modal. Two causes in sequence: the outer
  column centred its children instead of stretching, and the enclosing `Stack`
  hands out loose constraints, so a `SizedBox` without an explicit width shrank
  to its widest child (the glow). Both pinned down.
- **Hero separator was invisible.** It was declared as `Border(bottom:)` on a
  `DecoratedBox`, which paints behind its child, so the hero content covered
  it. Now a sibling `Container(height: 1)` in the column — full width,
  painted after.
- **Paw texture bled past the hero into the title area.** `CustomPaint` does
  not clip to its own bounds and the painter loop ran to `size.height + 62`;
  wrapped in `ClipRect`.
- **Radial glow rendered as a dull grey smudge.** `Colors.transparent` is
  transparent *black*, so the gradient faded through black and killed the hue.
  Fading to a transparent accent (`AppColors.accentClear`) instead.
- **Backend crashed on startup**: `app/services/pmtiles_extractor.py` imports
  `requests`, which is missing from `backend/requirements.txt`. Installed into
  the venv; the requirements file still needs the entry (see TODO).

### Local setup

Toolchain provisioned on the Windows machine this session (nothing in the repo
depends on the paths, but a rebuild needs them): Python 3.12.10 (user scope),
Flutter 3.44.8 / Dart 3.12.2 cloned to `C:\flutter`, cloudflared 2026.7.3.
Android SDK, Android Studio JBR and Node 24 were already present; Gradle pulled
NDK 28.2.13676358, SDK Platform 34/35 and CMake 3.22.1 on the first Android
build. Windows Developer Mode had to be enabled for Flutter's plugin symlinks.

Run order — backend, then tunnel, then client, each in its own terminal:

```
cd backend && .venv\Scripts\activate && uvicorn app.main:app --reload --port 8000
cloudflared tunnel --url http://localhost:8000     # paste the URL into api_client.dart
cd frontend && flutter run                          # or: flutter run -d web-server --web-port 8081
```

`-d web-server` is preferable to `-d chrome` when the app is to be opened in an
already-running browser: `-d chrome` launches its own instance which holds the
debug service, and a second client then hangs on a white screen with the DDC
module list loaded but `main()` never invoked. Note that the dev server only
compiles at startup — without pressing `r`/`R` in its terminal, a reload of the
page serves the previous build.

### Notes / TODO

- **Five QA rows sit in the production Supabase**, seeded to compare the rarity
  treatments — one per tier, named `QA Foundling` … `QA Phantom`, owned by
  `ce44c772-3696-4bef-a0af-68bd47aceecc`, with translations in `en` and `ru`.
  Delete when the visuals are settled:
  `91985406-631f-4148-b3af-9c2b8c37243f`, `8156bc13-6667-44c8-848d-92608ccfd3a1`,
  `21853f47-d0f5-479a-b5bc-7095b2a0b617`, `5565d8ff-81e2-4251-becd-2606d6f8ddf0`,
  `a74c47c7-54b2-49f9-99ab-ffdc2d63a0f4`. They are the newest catches, so one of
  them currently occupies the Home hero.
- **Lure rules, as they actually are in the schema.** Meat (`meat_lures`, cats
  and dogs) is capped at 3 by a DB constraint (`init.sql:5`), starts at 3, and
  refills toward 3 on a timer via the `recharge_user_lures` RPC
  (`init.sql:634`). Grain (`grain_lures`, birds) is capped at **1**
  (`init.sql:6`), starts at **0** (`SET DEFAULT 0`, `init.sql:378`), and arrives
  as the level-2 reward (`init.sql:426`). No automatic refill for grain exists in
  the SQL — `recharge_user_lures` only touches meat. Either a gap in the economy
  or a top-up that lives somewhere outside these files.
- **The catch button speaks only for meat.** `catch.py:49` picks the lure field
  by animal type, so catching a bird spends grain — but the button shows the
  meat icon and a flat `-1`, and Home says nothing about grain beyond the header
  chip.
- **Two i18n keys are now orphaned** by the removal of the line under the catch
  button: `home_catch_price` and `home_lures_ready` (and `home_lures_full`, which
  it replaced). Remove them or bring the line back.
- **`pet_backdrop.dart` is dead code** after the squad rewrite — nothing imports
  it. It still holds the six rarity backdrops if they are wanted elsewhere.
- **`silhouette_glow.dart` may be dead too**: `pet_detail_screen` was its caller
  and no longer imports it. Not verified across the rest of the app.
- **Duplicate rarity-colour switches remain** in `pet_detail_screen`,
  `walk_screen` and `profile_screen`; `AppColors.forRarity` exists for them.
- **Rarity colours still come from the old palette** and now fight Steel Frost:
  `stray` `#4CA6FF` is nearly the accent `#7FA8D4`, and Phantom gold plus
  Aristocrat red read as noise on a steel page.
- **`GameHeader` overflows by 66 px** on narrow widths (`game_header.dart:88`,
  seen in the console) — the row has no flex on the chips.
- `image_converter.dart` does not compile: it imports
  `google_mlkit_object_detection`, which is not in `pubspec.yaml` (6 analyzer
  errors, pre-existing and unrelated to this work).
- `claim_sector_rewards` multiplies the payout by `days_to_reward`
  (`init.sql:347`), so a week away pays exactly what seven daily visits pay —
  the game does not reward returning. Capping it at 1–2 days is a one-line
  change if daily return is the goal.
- `v_sectors` exposes `is_tie` and the challenger's pet count, and Home already
  queries the view but keeps only the row count. A tied sector pays nothing and
  the player has no way to learn that. Surfacing contested sectors needs an
  RPC (`get_my_sector_status`) because the view only returns the leader per hex.
- The daily battle reset is reimplemented client-side in two places
  (`top_bar_header.dart`, `pet_selection_bottom_sheet.dart`); a third copy on
  Home would be a third source of truth. Belongs in an RPC.
- `max_pets_limit` is displayed in the top bar but never enforced on catch.
- Home strings exist in `en` and `ru` only; `fr`, `de` and `es` fall back to
  English.

- `AppDialog.heroStylePicker` is a temporary in-app switcher for comparing the
  three hero treatments. Once `motif` or `medallion` is chosen, delete the
  flag, `_HeroStylePicker`, the losing branches of `_Hero._subject` and the
  `heroStylePicker: true` in `OnboardingGuideDialog`.
- `backend/requirements.txt` is missing `requests` (needed by the app) and, for
  the standalone scripts, `boto3` (`upload_planet.py`) and `ultralytics`
  (`export_yolo11n.py`).
- `backend/backend.env` is committed to a public repository and carries a
  Supabase **service_role** key, a Replicate token, three apikey.fun keys and
  the Bunny CDN token-security key. These should be treated as compromised:
  rotate and purge from history.
- `GET /api/v1/map/tile-url` has no `get_current_user` dependency, so it hands
  a signed CDN URL to unauthenticated callers, unlike `/map/region`.
- Flutter Web caches the view size computed at startup from
  `devicePixelRatio`. Changing DevTools device emulation or browser zoom at
  runtime leaves the scene rendering at the old scale (the app looks zoomed)
  and can throw `ViewInsets cannot be negative`. Reload the page after
  changing emulation.
- Onboarding hint copy wraps awkwardly at the 320 px body cap
  ("…central navigation bar").
- Pre-existing dead code in `onboarding_guide_dialog.dart`: unused
  `_isFusionOpen` field and `fusion_screen.dart` import. Untouched on purpose.
