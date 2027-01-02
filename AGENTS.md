# AGENTS.md — ArchNova 3D

Repository notes for future agents working on this Flutter app.

## Environment

- Flutter SDK is **not** preinstalled in this sandbox. It lives at
  `/workspace/sdk/flutter` (3.50.4 stable, Dart 3.14.4) when installed by a
  previous session. Export it before running any Flutter command:

  ```bash
  export PATH="/workspace/sdk/flutter/bin:$PATH"
  ```

  If missing, download `flutter_linux_<version>-stable.tar.xz` from
  `https://storage.googleapis.com/flutter_infra_release/releases/` and extract
  to `/workspace/sdk` (the `openhands` user cannot write to `/opt`).

- Flutter 3.50 moved Material widgets to the **`material_ui`** package.
  Import `package:material_ui/material_ui.dart`; `package:flutter/material.dart`
  is deprecated and will trigger lint warnings.

## Commands

```bash
flutter pub get
flutter analyze                 # must stay at "No issues found!"
flutter test                    # 193 tests (geometry, mapper, editors, 3D, zones, AI, billing, PDF, DXF, Arabic)
flutter test test/layout_generator_test.dart   # ~1 s, pure Dart, iterate here
flutter build web --release --dart-define-from-file=.env   # output: build/web
cd build/web && python3 -m http.server 12000   # preview build on port 12000
```

`flutter build web` takes ~65 s; run it in the background and poll the log when
working with tool timeouts.

## Backend (Sprint 2)

- Credentials come from `.env` (git-ignored, template in `.env.example`) via
  `--dart-define-from-file`. `AppConfig.hasSupabaseCredentials` decides whether
  the app uses Supabase or the mock repositories; widget tests run keyless, so
  they always exercise the mock path.
- `AppBootstrap.initialize()` calls `Supabase.initialize` only when
  credentials exist, so `Supabase.instance` is safe only inside repositories
  built by `authRepositoryProvider` / `projectRepositoryProvider`.
- Schema lives in `supabase/migrations/`. It is idempotent and must be applied
  once per project (SQL editor or `supabase db push`).
- Land data model: `projects` 1:1 `plots`. Creation goes through the
  `create_project_with_plot` RPC (project + plot in one transaction, area and
  perimeter recomputed server-side). A deferred constraint trigger rejects
  projects without a plot.
- RLS everywhere; `public.users.role` has no update grant, so users cannot
  promote themselves. Admin aggregates will need the service role later.
- Geometry helpers are pure Dart in `lib/core/geometry/plot_geometry.dart`
  (shoelace area, closed perimeter, snapping) and are unit tested.

## Design feature (Sprint 3)

- `features/design/domain` is pure Dart: `Room` (axis-aligned rect + openings),
  `RoomOpening` (door/window on a `WallSide` with offset/width), `FloorPlan`
  (list of rooms, JSON round-trip) and `BuildingRules.validate()`.
- Errors block saving, warnings do not. Any new rule belongs in
  `BuildingRules` with a stable `code`, a message naming the room, and a test in
  `test/floor_plan_rules_test.dart`.
- Plan coordinates are plot metres with the origin at the land's top-left and y
  growing downwards, so `WallSide.north` is the smallest y.
- `FloorPlanWorkspace` (page file) is provider-free on purpose: it owns the
  `FloorPlanController` and calls `onSave(plan)`; the page injects the
  repository. Widget tests drive the workspace directly, no `ProviderScope`.
- The whole workspace rebuilds through `AnimatedBuilder(animation: controller)`.
  The canvas listening alone is not enough: the metrics/rules panel silently
  goes stale (this bit us once).
- Plans persist as `projects.floor_plan` (jsonb array) through the
  `save_floor_plan` RPC, which also syncs the derived `projects.rooms` counter.
- `ProjectRepository.saveFloorPlan` takes the whole `FloorPlan`, not a room
  list, so zones are saved with the rooms.

## 3D and site zones (Sprint 4)

- `SiteZone` (entrance/garden/driveway/path) is a second entity next to `Room`.
  Both serialise into the **same** `floor_plan` array; zones add `"type": "zone"`,
  which is how `FloorPlan.fromJson` tells them apart and how rows written in
  Sprint 3 keep parsing as rooms. Never add a separate column or table for this
  without updating the mapper, the RPC and `test/site_zone_test.dart`.
- Zone rules live in `BuildingRules` with the `zone_` code prefix: inside the
  land is an error, overlapping the building is a warning, each kind has a
  minimum size, and a plan is capped at 20 zones.
- `BuildingScene.fromPlan` (pure Dart) turns a plan into `SceneFace`s:
  floors, extruded walls split around openings (door = 2 segments + lintel,
  window = sill + lintel + glass pane) and one flat patch per zone.
  `Scene3DPainter` is the only renderer.
- Painter order matters: the land polygon is painted first (its centroid depth
  lies about the walls standing on it), then faces sorted by rank (floors and
  site patches, then walls and glass), then far-to-near inside a rank. The
  projection is translated and scaled to fit the viewport, so framing never
  depends on the plot shape. Framing on the *building* radius instead of the
  land was a real bug: the preview looked zoomed into a wall.
- `_DragMode` in the canvas is `none/draw/drawZone/move/moveZone/resize`;
  `RoomHandle` (four corners) drives resizing. Keep move/resize clamping inside
  the controller, not the painter.

## Billing, admin and OAuth (Sprint 5)

- Plan state has exactly one source of truth: `public.subscriptions`. The client
  reads it through `currentSubscriptionProvider` (a `FutureProvider` keyed by
  `currentUserProvider`, so switching accounts cannot show a stale plan). The
  `BillingController` only holds `BillingPhase` + a one-shot `message`; it never
  stores the plan. Do not put the subscription back into the controller state —
  that is what made the first version race with the initial load.
- Writes happen in the `stripe-webhook` Edge Function only (service role). The
  client can do no more than ask `stripe-checkout` / `stripe-portal` for a URL.
  Keep it that way: a client that "sets" its own plan is a billing bypass.
- Plan keys are `explorer | architect | studio` in SQL and Stripe; the marketing
  ids `free | pro | studio` live in `SubscriptionPlan.id` and are bridged by
  `databaseId` / `appPlanId`. Prices in `demo_subscription_plans.dart` must match
  the Stripe prices, otherwise the banner and the invoice disagree.
- `stripe-webhook` must be deployed with `--no-verify-jwt` (Stripe cannot send a
  Supabase JWT) and verifies the signature with `constructEventAsync`. Retries are
  absorbed by the unique `billing_events.stripe_event_id` insert; a `23505` means
  "already handled" and must answer 200, not 500.
- Stripe statuses are wider than the table check constraint; `normalizeStatus`
  folds `unpaid`/`incomplete` onto `past_due` and everything else unknown onto
  `canceled`. Adding a status to the DB check without updating that function will
  make webhooks fail with `23514`.
- `admin_overview()` is `security definer` + explicit `role = 'admin'` check
  (raises `42501`); `anon` has no execute grant. Never read other users' rows
  client-side to compute the dashboard — that is what RLS is there to prevent.
- After returning from the Stripe tab the pricing page refetches in
  `didChangeAppLifecycleState(resumed)`; there is no "payment succeeded" callback
  the app can trust, only the webhook.
- Google OAuth: `signInWithGoogle()` returns `true` when a session already exists
  (mobile, mock) and `false` on a web hand-off or failure. On web the session
  arrives later through `authStateChanges`; do not treat `false` as an error.

## AI assistant (Sprint 6)

- Feature `lib/features/assistant`: `domain/` is pure Dart and carries all the
  thinking — `DesignBrief` (+ bilingual parser), `LayoutGenerator`,
  `CostEstimator`, `PlanPayloadParser`; `data/` holds the two engines;
  `presentation/` the page, providers and cards.
- `DesignBrief.parse` reads Arabic and English, folds Arabic-Indic digits,
  and never throws: an empty/garbled prompt falls back to
  `DesignBrief.inferred(landArea)` and says so in `notes`.
- `LayoutGenerator` is deterministic (no clock, no randomness) and produces
  plans that pass `BuildingRules` with zero errors. Tests assert no overlap,
  grid alignment, a door per room, and a window per exterior wall; keep those
  green when touching geometry.
- Geometry in one sentence: the envelope (setback-inset rect, or the largest
  inscribed rect for irregular plots) is filled by a **squarified treemap**,
  split lines snapped to 0.25 m, then `_placeRooms` widens the footprint (and
  finally shrinks its height) until every room clears 1.5 m minimum side.
- `CostEstimator` is the only source of prices. `MaterialTier` holds the rates;
  `CostEstimate.total = subtotal * 1.08`, the UI shows `low..high`. Never let a
  model compute money.
- `DemoLayoutAssistant` (offline, latency from `AppConfig.mockLatency`) runs
  whenever `AppConfig.hasSupabaseCredentials` is false. `EdgeLayoutAssistant`
  (Sprint 7) calls the `design-plan` Edge Function instead; its plan replaces the
  local one **only if** `BuildingRules` finds no errors.
- **No API key exists in the app** (Sprint 7 removed `openai_prompt.dart`,
  `openai_layout_assistant.dart` and the key provider). The OpenAI key is a
  Supabase function secret; the client posts `{project, land, brief,
  user_request, material_tier}` and gets `{plan, model}` back. `LayoutFunctionClient`
  is the seam: tests inject a fake and the repository's parsing/rule-checking
  runs for real.
- `AssistantWorkspace` is deliberately provider-free (same pattern as
  `FloorPlanWorkspace`) so widget tests pump it with a fake engine and a spy
  `onApply`.

## AI Edge Function (Sprint 7)

- `supabase/functions/design-plan/`: `prompt.ts` builds the messages server-side
  (the client cannot rewrite the prompt) and `index.ts` is the Deno handler.
  Deploy with `supabase functions deploy design-plan`, then
  `supabase secrets set OPENAI_API_KEY=sk-...` (`OPENAI_MODEL` optional,
  default `gpt-4o-mini`).
- The handler verifies the caller's JWT (`SUPABASE_URL` + `SUPABASE_ANON_KEY` +
  the user's bearer token) before spending tokens, caps the body at 16 kB and the
  boundary at 24 corners, and answers `{error, code}` for everything that fails.
- Codes the client maps to messages: `unauthorized` (401), `rate_limited` (429),
  `engine_unavailable` (503 / provider 401-403), `timeout`, `bad_response`,
  `payload_too_large`. Never echo the provider's error body: it can leak key
  hints. The structured log line carries user id, model, token counts and
  duration — never the brief or the plan.
- `index.ts` imports `@supabase/supabase-js` from `esm.sh` (Deno style); `tsc`
  outside Deno reports that import as unresolved, which is expected.

## PDF export (Sprint 7)

- `lib/features/export/domain/plan_pdf_builder.dart` is pure Dart (`pdf`
  package, A4 landscape): land polygon, zones, rooms, doors (wall gaps) and
  windows (double lines), plus an areas/legend panel. `PrintingPlanExportService`
  wraps `Printing.sharePdf` (download on web, share on mobile) and is injected
  into `FloorPlanWorkspace` so tests capture the call instead of a dialog.
- **Gotcha:** a `pw.CustomPaint` painter receives a `PdfGraphics` whose origin is
  the **bottom-left** of the box with y pointing **up**, while widget coordinates
  are y-down. `_Sheet` keeps two mappers (`_at` for widgets, `_atCanvas` for the
  painter) — mixing them mirrors the drawing. Also `fillPath()` consumes the
  path, so fill+stroke needs the single `fillAndStrokePath()` op.
- Text uses the PDF core font (Latin-1) unless `PlanTypography` can load the
  bundled Arabic font (`assets/fonts/NotoNaskhArabic-Regular.ttf`, declared in
  `pubspec.yaml`). `PlanPdfBuilder.printable()` still strips anything the core
  font cannot draw; `PlanTypography.resolve()` decides which font a label uses.
- Arabic (Sprint 8): `package:pdf` has no shaping, so `arabic_shaper.dart` joins
  letters into Presentation Forms-B and reorders the line for LTR drawing before
  `pw.Text` sees it. Never pass raw Arabic to a `pw.Text` with no font: the pdf
  package silently draws nothing and logs "Unable to find a font". Wrap every
  user string in `PlanTypography.text(...)`.
- Verify a sheet without a viewer: `pip install pymupdf`, then
  `pymupdf.open('plan.pdf')[0].get_pixmap(dpi=110).save('x.png')`; `pypdf`'s
  `extract_text()` confirms labels and area maths.

## DXF export (Sprint 8)

- `lib/features/export/domain/plan_dxf_writer.dart` writes AutoCAD **R12
  (AC1009) ASCII** by hand: group-code/value pairs, CRLF, `POLYLINE`/`VERTEX`/
  `SEQEND` (R12 has no `LWPOLYLINE`), one layer per drawing group
  (`WALLS`/`DOORS`/`WINDOWS`/`ROOMS`/`SITE`, colours in `layerColours`).
- Units are metres and `$MEASUREMENT = 1`. **y is negated** (`y_dxf = -y_plot`)
  so the plan is not mirrored in CAD; `_along()` is the single place that maps
  a distance along a room wall to a DXF point, and its `inset` is positive
  inward on every side.
- Wall faces are broken by subtracting opening intervals from the side length;
  door swing arcs are ordered so the CCW sweep stays 90° (DXF arcs are always
  counter-clockwise).
- The file leaves the platform through `Printing.sharePdf` with a `.dxf`
  filename: on the web that is a blob download, on mobile a share sheet.
- Validate output with `pip install ezdxf`: `ezdxf.readfile(p).audit()
  .has_errors` must be False. `ezdxf` + `matplotlib` also render a preview
  (`ezdxf.addons.drawing`), which is how `docs/screenshots/33-*` was made.
- Arabic names are dropped from DXF text (R12 text is ASCII); the PDF carries
  them.

## DXF import (Sprint 9)

- `plan_dxf_reader.dart` parses group-code **pairs** into sections/entities;
  `SEQEND` must be skipped or the note reports phantom unknown entities.
  Supported: `LINE`, `POLYLINE`/`VERTEX`, `LWPOLYLINE` (closed), `ARC`, `TEXT`.
- Rooms come from closed polylines, zones from polylines on a site layer,
  openings from arcs whose centre sits on a wall — the opening width is
  `radius * unit`, and the hit test needs `_hit(room, hinge, 0)` (offset 0 is
  on the wall; a non-zero offset lands inside the room).
- `$INSUNITS = 4` means millimetres (`/1000`), everything else is metres.
  A drawing far from the origin is translated so its bounding box starts at the
  land corner before validation.
- `DxfImportService.importInto` returns `DxfImportOutcome` (plan + counts +
  rule violations). The sheet keeps *Import N rooms* disabled while there are
  blocking errors; warnings are listed but do not block.
- `FloorPlanController.loadImported` swaps the draft and keeps the stored plan
  so `reset()` discards the import.
- `file_picker` 13 needs `withData: true` on web/desktop, otherwise the path is
  a fake blob URL.

## Team workspaces (Sprint 9)

- `features/team/{domain,data,presentation}`; `TeamRules` is the single source of
  truth for invite/remove/demote rules and is called by both the sheet (inline
  messages) and `MockTeamRepository` (`TeamFailure`).
- Roles are **per project**, resolved by `myProjectRoleProvider(projectId)`
  from the members list + `currentUserProvider`. An address not in the list is
  treated as **owner** (an account only sees a project it created) — keep that
  fallback when the Supabase repository arrives, or every demo user becomes a
  viewer.
- Viewers must stay able to export and switch 2D/3D; only mutating controls
  (`RulesPanel` save/reset, toolbar, import, AI, delete, clear) are gated on
  `ProjectRole.canEdit`. `FloorPlanCanvas(enabled: false)` disables the pan
  gesture but keeps tap-to-select.
- The sheet stacks under 560 px (`narrow`): email field on its own row, role
  picker + *Invite* below, member controls on a second line.

## Performance guardrails (Sprint 9)

- The plan grid is `PlanGrid.forView` (1-2-5 ladder, ≥ 9 px spacing, ≤ 90 lines
  per axis) and is painted as two `Path`s. Do not go back to one `drawLine` per
  grid line: a 5 km plot at the smallest zoom used to emit ~10⁵ calls.
- Overlap detection uses a sorted sweep (`_overlappingPairs`); it must keep
  reporting pairs in plan order because the messages read *A overlaps B*.
- `FloorPlanPainter.shouldRepaint` compares `errorRoomIds` by **content**
  (`setEquals`), not length: swapping which room is broken must repaint.
- `Scene3DView` caches `BuildingScene` keyed by `FloorPlan` (value equality),
  so orbiting does not re-extrude. Do not rebuild it inside `build`.

## Architecture rules

- `lib/core` = framework wiring (theme, routing, config, geometry, utils).
- `lib/shared` = reusable widgets/painters with no feature knowledge.
- `lib/features/<feature>/{domain,data,presentation}`. Widgets never touch
  repositories directly; they read Riverpod providers.
- Mock data lives in `features/*/data/repositories/mock_*_repository.dart`
  behind an interface in `features/*/domain/repositories/`. `Supabase*Repository`
  is the live implementation, chosen by the provider based on credentials.
- Router branches must stay in the same order as `AppNavDestinations.forRole`
  (`projects`, `subscription`, `admin`). `/projects/new` and `/projects/:id`
  push on the root navigator; keep `new` declared before `:id`.

## Gotchas

- Never put `Spacer`/`Expanded` inside a `Column` that sits in a
  `SingleChildScrollView` (unbounded height). Use fixed spacing instead.
- `CrossAxisAlignment.stretch` in a `Row` needs bounded height; wrap in
  `IntrinsicHeight` (see `EqualHeightGrid`, dashboard creation row).
- Widget tests render with the Ahem test font, which is much wider than the real
  fonts. Text-heavy rows must use `Flexible`/`FittedBox`/`Wrap` or the tests
  will fail with RenderFlex overflows.
- Mock latency is 700 ms (`AppConfig.mockLatency`); tests must `pump` past it
  twice (sign-in, then project fetch) before asserting on dashboard data.
- `google_fonts` fetches at runtime on web. Tests disable fetching with
  `GoogleFonts.config.allowRuntimeFetching = false`.
- `flutter test` failing inside framework files (`notifyListeners isn't
  defined`, `ValueListenable isn't a type`) means a corrupt incremental compiler
  cache, usually after a `flutter build web` ran in parallel with something
  else. `flutter clean && flutter pub get` fixes it; the code is fine.

- The assistant page's prompt field is a **`textarea`** in the semantics DOM
  (multiline `AppTextField`), not an `input`. `page.locator("textarea")` is the
  handle; typing Arabic through `page.keyboard.type` works.
- ActionChip labels with long Arabic strings are clipped by the canvas text
  shaper even with `maxLines: 2`; keep example chips short.
- `PlanView`/`FloorPlanPainter` are reused for the proposal preview with view
  corners taken from the *building* bounds (+4 m) — framing the whole 1,400 m²
  plot makes the proposal unreadable.
- Generator area maths is gross: `footprint = Σ room areas × 1.12`, so rooms
  come out ~12 % larger than their target areas. That is intentional (walls and
  circulation), not a rounding bug.

## UI verification

Playwright + `/usr/bin/chromium` is available and was used to verify the built
web app end-to-end (splash → login → dashboard → land editor → project detail).
Screenshots live in `docs/screenshots/`.

### Signing in headless (Sprint 9)

The login **email** field ignores `keyboard.type` / `fill` in headless Chromium
(the password field accepts both), so scripted E2E should use the
*Continue with Google* button — the mock repository signs in as
`demo.google@archnova.com` and every seeded project is treated as yours (owner).
Team-sheet text fields do work with `page.keyboard.insert_text`.

`tool/deploy_gh_pages.sh` builds with `--base-href /archnova-3d/`, so a local
preview must serve the build under that path:

```bash
mkdir -p /tmp/preview && ln -sfn "$PWD/build/web" /tmp/preview/archnova-3d
(cd /tmp/preview && python3 -m http.server 12000)
# http://localhost:12000/archnova-3d/
```



Flutter web renders to canvas, so text is only in the DOM once semantics is on:

```python
await page.evaluate("document.querySelector('flt-semantics-placeholder')?.click()")
```

Then `page.inner_text("body")` returns the whole tree. Text nodes intercept
pointer events, so click with `page.mouse.click(*bbox_centre)` (or
`force=True`); `ChoiceChip`s surface as `role="checkbox"` with an `aria-label`
only (no text node), so resolve them with `[aria-label="..."]` when
`get_by_text` finds nothing.

Drags never reach the canvas while semantics is on: the semantics DOM overlays
it (`elementFromPoint` returns `FLT-SEMANTICS`). Either remove the host before
dragging (semantics cannot be re-enabled without a reload, so measure every
chip/tap position first):

```python
boxes = {label: await bbox(label) for label in ["Door", "Window", "Bedroom"]}
await page.evaluate("document.querySelector('flt-semantics-host')?.remove()")
# now page.mouse drag/tap reaches the glass pane (elementFromPoint = FLUTTER-VIEW)
```

Wall chips (`North/East/South/West`) only exist while a non-draw tool is active,
so their coordinates have to be derived from the kind-chip row or the screenshot.

Better than removing the host: keep the text tree and let clicks through with
`document.querySelector('flt-semantics-host').style.pointerEvents = 'none'`.
Semantics keeps updating, so `get_by_text` and `[aria-label="..."]` still resolve
chips and buttons after each tool switch, while `page.mouse` drags reach the
canvas. `2D`/`3D` are plain `role="button"` nodes with text (not `aria-label`),
so try `[aria-label="3D"]` then `[role="button"]:has-text("3D")`.

On a phone viewport the designer stacks vertically: the toolbar sits above the
canvas, so canvas drags start below ~y=500. Always
`locator.scroll_into_view_if_needed()` before clicking on narrow layouts,
otherwise the click lands outside the viewport and silently does nothing.

## Local database verification

A throwaway PostgreSQL 19 (portable tarball from
`theseus-rs/postgresql-binaries`) plus a stub `auth` schema (`auth.users`,
`auth.uid()` reading `request.jwt.claim.sub`, roles `anon/authenticated/
service_role`) is enough to apply the migration and test RLS locally:

```bash
set role authenticated;
set request.jwt.claim.sub = '<uuid>';
select public.create_project_with_plot('Plot', null, 'rectangle', 20, 30, null);
```

Notes that bit us: the stub needs `grant usage on schema auth to authenticated`
and `grant execute on function auth.uid() to public`, otherwise the RPC fails
with "permission denied for schema auth". Roles are cluster-wide, so the stub
must guard `create role` with `pg_roles` lookups to stay re-runnable, and each
run should start from a fresh database (`drop database ... create database`).

The full check list (18 assertions: profile trigger, rectangle and polygon
area/perimeter computed server-side, landless project rejection, cross-user
isolation, anon denial, no role escalation, no subscription writes) lives in the
throwaway `/tmp/verify_migration.sh` from Sprint 2; recreate it when needed
rather than committing it.

Sprint 4 additions worth re-running after any RPC change:

- all three migrations apply cleanly in order on the stub schema (Sprint 4 only
  replaces `save_floor_plan`, it adds no column);
- a plan with 2 rooms + 2 zones stores 4 array entries and `projects.rooms = 2`;
- `kind: "pool"`, a zone without an id and a zero-width zone are rejected;
- a second account gets `Project not found or not owned by you` (errcode 42501).

Sprint 5 checks (`/tmp/pgtest/sprint5_test.sql`, plus `test/plan_contract_test.dart`
with `ARCHNOVA_PG_TEST` set):

- `admin_overview()` returns the full JSONB aggregate for an admin, raises
  `42501` for a signed-in non-admin and is not executable by `anon`;
- the Sprint 5 migration re-runs as a no-op (`billing_events`, indexes and the
  RPC are all `if not exists` / `create or replace`);
- `save_floor_plan` returns its row id, not a composite — `(public.save_floor_plan(...)).id`
  is the assertion the Dart contract test needs, because `func() is not null` is
  false whenever any returned column is null.

Also note the stub needs `raw_user_meta_data jsonb` on `auth.users`, because the
`handle_new_user` trigger reads it; without the column every insert fails.

## Pushing to GitHub

The sandbox already configures a URL-scoped credential helper
(`credential.https://github.com.helper` in `~/.gitconfig`) that injects a GitHub
App token scoped to a fixed repo list. A generic `-c credential.helper=...`
override does **not** win against it — clear the URL-scoped helper first:

```bash
git -c credential.https://github.com.helper= \
    -c credential.https://github.com.helper='!f() { echo username=oauth2; echo "password=$PAT"; }; f' \
    push -u origin main
```

Symptom when the token lacks access to the repo: `remote: Write access to
repository not granted` (HTTP 403), and `GET /repos/<owner>/<repo>` returns 404
for that token even though the repo exists.

## Arabic localization (Sprint 10)

- Every user-facing string goes through `AppText` (or `context.tr(...)` outside
  widgets); the Arabic dictionary is `kArabicStrings` in
  `lib/core/localization/arabic_strings.dart`. Missing keys fall back to the
  English source, so an untranslated string never throws.
- Templated keys (`'{0} m walls · {1} rooms'`) are matched as regexes and sorted
  by **literal length, longest first**. Without that, the generic `'{0} · {1}'`
  entry matches any `a · b` string and blocks the dedicated line.
- Values filled into a template are translated one level deep, so `'0 m²'` and
  `'mock repository'` do not need to be translated at the call site.
- Canvas text is painted, not built: `FloorPlanPainter` takes a `translate`
  callback (identity by default) and callers pass `context.tr`.
- After a bulk append to the dictionary, dedupe keys (dart errors on duplicate
  map keys), then `dart format` and `flutter analyze`.
- Playwright + Flutter web: the auth page has **three** buttons named
  `Sign in`/`تسجيل الدخول` (segmented tab, submit, and the demo rows). Pick by
  `bounding_box().y` — the submit sits between 380 and 760 px on a 1440 × 1000
  viewport; grabbing the last one silently signs in as the *Admin demo* row.

## Live Supabase backend (Sprint 11)

- `AppConfig.hasBackend` is the single switch: with `.env` present every
  provider returns the Supabase repository, otherwise the in-memory mock. Never
  branch on `kIsWeb` or on the environment for this.
- `AppBootstrap` runs before `runApp`: `Supabase.initialize()`, then
  `LanguageStore.load()`, so the first frame is already in the saved language.
  Anything else that must exist before the first frame belongs there.
- Team rows come from `project_members`. The PostgREST select **must** name the
  constraint — `user:users!project_members_user_id_fkey(full_name)` — because
  the table has two foreign keys into `users` (`user_id`, `invited_by`) and the
  ambiguous embed fails with `PGRST201`, which looks like an infinite spinner
  in the team sheet (`Invite` stays disabled while members load).
- The `project_members_guard` trigger allows an owner-row delete only when the
  parent project is already gone, otherwise deleting a project fails with
  `23514 The owner cannot be removed…` from the cascade.
- `projects_select_member` must include `owner_id = auth.uid()`; without it the
  `INSERT … RETURNING` of a new project is rejected mid-transaction.
- Sign-ups on a fresh project: `.test`/`.invalid` addresses are refused
  (`email_address_invalid`) and the built-in SMTP relay rate-limits fast
  (`429 over_email_send_rate_limit`). Seed accounts with
  `python3 tool/create_supabase_user.py --email … --password …` (service role,
  already confirmed) instead of driving the signup form.
- Verify without a browser first: `SUPABASE_DB_URL=… python3 tool/verify_supabase.py`
  covers accounts, session, tables, project + plot creation, floor-plan save,
  membership visibility and the admin aggregate.
- Browser walks (Playwright + `/usr/bin/chromium`):
  - click `flt-semantics-placeholder` after every navigation before querying
    the semantics tree, and again after each action that changes the route;
  - filter textboxes by `bounding_box().y > 60`; stale widgets at `y ≈ 0` are
    still listed and shift every index by two;
  - dropdown menu items are not buttons — open the menu, then use
    `ArrowDown`/`Enter` (the role picker needs exactly one `ArrowDown` for
    *Viewer*);
  - downloads: `page.on("download", …)` catches both the PDF (via
    `Printing.sharePdf`) and the DXF blob.

## Survey input (Sprint 12)

- `lib/features/projects/domain/survey_outline.dart` is the whole survey model:
  `SurveySide` (compass direction, length, optional deviation) →
  `SurveyOutline.build`, or `SurveyOutline.fromCoordinates` for an X/Y table.
  Both return a `SurveyResult` with the closed corners, area, perimeter,
  interior angles and the axis totals.
- `SurveyOutline.lShapeExample()` (244 m² / 70 m / one 270° corner) is used by
  the editor's *Load the L-shaped example* button and by the tests; keep it
  closed when editing it, tests assert the closure.
- A closure failure is reported twice. `error` is the finished English
  sentence; `errorKey` + `errorValues` hold the same sentence as a dictionary
  template with `{0}`, `{1}` … placeholders, and
  `result.localisedError(context.tr)` fills them in. Domain code must never
  build only the English sentence, or the Arabic screen falls back to English
  (this is how the north/south message used to leak).
- `LandInputMode.survey` is wired in `new_project_page.dart`; `_landHint` now
  takes a `BuildContext` because the survey diagnosis needs `context.tr`.
  `{0}`-style dictionary entries need `.replaceAll` at the call site —
  `context.tr` only maps whole keys, it takes no arguments.
- `plot_polygon_editor.dart` draws a label per side (`sideLabels`) and a tap
  within ~14 px of an edge opens *Side n · exact length*; the far corner slides
  along that side, so the neighbouring side and the area change too.

### Canvas taps and the semantics overlay

Drawing a polygon in a Playwright walk needs a page where the semantics tree
was **never** switched on: with `flt-semantics` active, every mouse click on
the drawing surface lands on the canvas centre instead of the click point
(one corner, wherever you click). `tool/e2e_sprint12.py` therefore runs two
pages — part A drives the survey table through the semantics tree, part B signs
in and draws with blind desktop coordinates (1440 × 1000: email `y=406`,
password `y=499`, *Sign in* `y=600`, *Start planning* `(410, 427)`,
*Draw polygon* `(806, 559)`) and only switches semantics on afterwards to read
the result back.

- `page.locator("flt-semantics-placeholder").click()` is refused ("outside of
  the viewport"); use
  `page.evaluate("() => document.querySelector('flt-semantics-placeholder')?.click()")`.
- Tooltip-wrapped buttons (`LanguageButton`, the page back arrow) sit in an
  outer `flt-semantics` node with `pointer-events: none` that carries the
  tooltip as its `aria-label`; the clickable node is the inner
  `role="button"`. Query with `get_by_role("button", name=…)` and skip nodes
  whose computed `pointer-events` is `none`, or the click never becomes
  actionable.
- Header buttons live at `y ≈ 6` on the compact pages and `y ≈ 28` on the
  dashboard, so an `y > 40` filter silently drops them.
- Flutter re-creates the `<input>` element when a field gains focus; handle
  lists go stale mid-form. Re-query the inputs, keep their centre coordinates
  and `page.mouse.click(x, y)` before `keyboard.insert_text`.
