# ArchNova 3D

Cross-platform land-planning and architectural design app built with Flutter.

ArchNova 3D walks a user from **land boundary → layout → room design → 3D preview**,
on web, Android, iOS and desktop from a single codebase.

> **Status: Sprint 12 — the boundary can be surveyed, not only drawn.**
> A plot can now be entered the way a deed writes it: a compass traverse
> (`N 20 m`, `E 15 m` …) with a deviation angle per side, or a table of X/Y
> corner coordinates. The closure has to reach 0.00 m before the boundary can
> be saved, and a hand-drawn boundary shows the length of every side and lets
> you retype one exactly. All of it is saved to Supabase like any other plot,
> in English and in Arabic.

![Arabic survey table on the live backend](docs/screenshots/sprint12-08b-survey-arabic-readout.png)

## Sprint 1 to 12 scope

| Area | What is implemented |
| --- | --- |
| Splash | Animated brand launch screen, session restore, router hand-off |
| Auth | Sign in / sign up with validation, Supabase email+password, **Google OAuth**, persisted session |
| Dashboard | Greeting, KPI cards, "New Project" and "Subscription" entry points, project grid |
| Land boundary | **Mandatory** plot per project: exact dimensions, custom sides, a compass survey or a hand-drawn polygon on a 1 m grid, with live shoelace area/perimeter |
| Project detail | Land summary, scale drawing, design pipeline with room design gated on a saved boundary |
| Subscription | Monthly/yearly toggle, three tiers, **Stripe Checkout**, customer portal, live plan banner |
| Admin | Total users, projects, paid subscribers, MRR, weekly chart, newest accounts — live `admin_overview()` RPC (sample data without credentials) |
| Shell | Sidebar on desktop/tablet, bottom navigation on phones, role-aware admin entry |
| Room designer | **2D floor plan on the saved boundary**: drag rooms, door/window per wall, live building-rule panel, save to Supabase |
| Editing | Rooms move by dragging the body and resize from corner handles, snapped to 0.25 m and clamped to the land |
| Site layout | Entrance, garden, driveway and path zones drawn on the land, with area limits and overlap warnings |
| 3D preview | Dollhouse extrusion of walls with real door/window openings, orbit + zoom, fit-to-viewport framing |
| Backend | Supabase schema + RLS + transactional `create_project_with_plot` and `save_floor_plan` RPCs (rooms and zones in one JSON array) |
| Billing | `subscriptions` + `billing_events` tables, three Stripe Edge Functions (checkout, portal, webhook), webhook as the only plan writer |
| **AI layout** (Sprint 6) | Natural-language brief (Arabic/English) → rooms, doors, windows and outdoor zones inside the saved boundary; accept or edit in the designer |
| **Cost estimate** (Sprint 6) | Itemised budget (structure, finishes, doors, windows, outdoor works, contingency) with Economy / Standard / Premium rates, repriced instantly |
| **DXF export** (Sprint 8) | AutoCAD R12 ASCII drawing in metres with `WALLS`, `DOORS`, `WINDOWS`, `ROOMS` and `SITE` layers: wall faces broken at openings, door leaf + swing arc, window glass lines, room and plot labels |
| **Arabic plans** (Sprint 8) | Arabic project, owner and room names print properly: Noto Naskh Arabic is embedded in the PDF, letters are joined into their positional forms and the line is reordered for right-to-left reading |
| **DXF import** (Sprint 9) | Reads an AutoCAD R12 drawing back into the draft: `LINE`/`POLYLINE`/`LWPOLYLINE`/`ARC`/`TEXT`, mm or m units, rooms from closed polylines, doors and windows from arcs on walls, far-from-origin drawings re-anchored to the land corner, then the usual rule check before it is applied |
| **Team workspaces** (Sprint 9) | Owner / editor / viewer per project, invite by email with duplicate and workspace-limit checks, role changes and removals; viewers keep the whole designer and exports but every mutating control is disabled |
| **Large plots** (Sprint 9) | Adaptive grid on a 1-2-5 ladder with a hard line budget drawn in two batched paths, sweep-based overlap detection, repaint-only-when-visible-changes, cached 3D extrusion |
| **Arabic interface** (Sprint 10) | ~700-entry Arabic dictionary, `{n}` template matching resolved most-specific-first, nested translation of interpolated values, RTL direction and painted-canvas labels |
| **Admin demo** (Sprint 10) | One-tap *Admin demo* sign-in: any `admin…` address gets the role, the sidebar grows an **Admin** entry and the dashboard renders the sample metrics |
| **Live persistence** (Sprint 11) | Auth sessions, projects, plots, floor plans, team membership and subscriptions all read and written through Supabase; the dashboard footer says whether the data came from the backend or the mock repository |
| **Team RLS** (Sprint 11) | `project_members` rewritten with owner / editor / viewer policies, a guard trigger (valid address, exactly one owner, eight-seat cap) and email lookup that keeps an unknown invitee `invited` until they sign up |
| **Language persistence** (Sprint 11) | The Arabic / English choice is stored in `SharedPreferences` and restored during bootstrap, before the first frame |
| **Password reset** (Sprint 11) | *Forgot password?* on the login screen sends a Supabase reset mail and reports the same neutral message whether or not the address exists |
| **Compass traverse** (Sprint 12) | Sides entered in walking order — N/E/S/W plus a length and an optional deviation angle — turned into corners; the closure reads *north ≠ south* or *east ≠ west* with the missing metres, and the corner angles are checked against `(n−2)×180°` |
| **Coordinate traverse** (Sprint 12) | The same boundary as an X (east) / Y (north) corner table, closed by repeating the first peg; 1 cm tolerance, self-intersection check |
| **Exact side lengths** (Sprint 12) | A drawn polygon labels every side in metres; tapping a side opens *Side n · exact length*, slides the far corner along that side and recalculates the shape, the area and the closure |

| Land editor (dimensions) | Land editor (drawn polygon) |
| --- | --- |
| ![Dimensions](docs/screenshots/08-land-dimensions.png) | ![Polygon](docs/screenshots/09-land-polygon.png) |

| Room designer (rules passing) | Room designer on a phone |
| --- | --- |
| ![Room designer](docs/screenshots/15-room-designer-plan.png) | ![Mobile room designer](docs/screenshots/16-room-designer-mobile.png) |

| Site layout (garden + entrance) | Room moved and selected |
| --- | --- |
| ![Site layout](docs/screenshots/17-site-plan.png) | ![Room moved](docs/screenshots/18-room-moved.png) |

| 3D preview (desktop) | 3D preview (phone) |
| --- | --- |
| ![3D preview](docs/screenshots/19-3d-view.png) | ![Mobile 3D](docs/screenshots/21-mobile-3d.png) |

| AI assistant on a phone | AI assistant (dark) |
| --- | --- |
| ![AI assistant mobile](docs/screenshots/28-ai-assistant-mobile.png) | ![AI assistant dark](docs/screenshots/29-ai-assistant-dark.png) |

| Project detail | Live backend login |
| --- | --- |
| ![Project detail](docs/screenshots/10-project-detail.png) | ![Auth error](docs/screenshots/13-login-live-auth-error.png) |

| Empty room designer | |
| --- | --- |
| ![Empty room designer](docs/screenshots/14-room-designer-empty.png) | |

| Dashboard | Admin (light) |
| --- | --- |
| ![Dashboard](docs/screenshots/02-dashboard.png) | ![Admin light](docs/screenshots/06-admin-light.png) |

| Admin (dark) | Dashboard on a phone |
| --- | --- |
| ![Admin dark](docs/screenshots/05-admin-dark.png) | ![Mobile dashboard](docs/screenshots/07-dashboard-mobile.png) |

| New project | Subscription |
| --- | --- |
| ![New project](docs/screenshots/03-new-project.png) | ![Subscription](docs/screenshots/04-subscription.png) |

## Tech stack

| Package | Why |
| --- | --- |
| [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) | State management and dependency injection |
| [`go_router`](https://pub.dev/packages/go_router) | Declarative routing, auth guards, persistent tab shell |
| [`supabase_flutter`](https://pub.dev/packages/supabase_flutter) | Auth/database client, initialised only when credentials are supplied |
| [`google_fonts`](https://pub.dev/packages/google_fonts) | Outfit (headings) + Inter (body) |
| [`flutter_svg`](https://pub.dev/packages/flutter_svg) | Logo and Google mark rendering |

Minimum toolchain: **Flutter 3.50+ / Dart 3.14+**.

> Flutter 3.50 moved Material widgets into the `material_ui` package. New code
> imports `package:material_ui/material_ui.dart` instead of the deprecated
> `package:flutter/material.dart`.

## Architecture

Clean Architecture with feature-first folders. Every feature owns its own
`domain` (entities + repository contracts), `data` (implementations) and
`presentation` (screens, widgets, providers).

```
lib/
├── main.dart                   # entry point: bootstrap + ProviderScope
├── app.dart                    # MaterialApp.router, themes, scroll behaviour
├── core/
│   ├── bootstrap/              # startup wiring (Supabase init when configured)
│   ├── config/                 # AppConfig (app name, dart-defines, plot limits)
│   ├── constants/              # layout + timing constants
│   ├── geometry/               # PlotPoint, shoelace area, perimeter, snapping
│   ├── routing/                # RoutePaths + GoRouter provider with guards
│   ├── theme/                  # colours, Material 3 light/dark themes, theme mode
│   └── utils/                  # responsive helpers, validators, formatters
├── shared/
│   ├── painters/               # blueprint grid painter
│   └── widgets/                # AppLogo, AppCard, GradientButton, fields, grids
├── features/
│   ├── splash/
│   ├── auth/                   # domain/entities, mock + Supabase repos
│   ├── projects/               # project + land entities, repos, dashboard,
│   │                           # new project (land editor), project detail
│   ├── design/                 # floor plan: rooms, openings, site zones,
│   │                           # building rules, 2D canvas, 3D scene + painter
│   ├── subscription/           # plans, billing cycle, pricing screen
│   ├── admin/                  # admin overview entity, mock repo, dashboard
│   └── shell/                  # adaptive navigation shell
└── supabase/
    └── migrations/             # schema, triggers, RPCs, RLS policies
                                # (Sprint 2 land core, Sprint 3 floor plan,
                                # Sprint 4 site zones)
```

**Data flow.** Widgets read Riverpod providers → providers call a repository
interface → either the Supabase implementation (live) or the mock one (tests,
offline UI work). The switch lives in `authRepositoryProvider` and
`projectRepositoryProvider` and depends only on whether credentials were
compiled in; no widget knows which backend is active.

**Routing.** `/splash`, `/login`, then a `StatefulShellRoute` with three
branches (`/projects`, `/subscription`, `/admin`). `/projects/new` is pushed on
the root navigator as a full-screen flow. Redirects are driven by auth state:

- `unknown` → stay on `/splash`
- `unauthenticated` → `/login`
- `authenticated` + admin route without the admin role → `/projects`
- `authenticated` + splash/login → `/projects`

## Getting started

### 1. Prerequisites

- Flutter 3.50 or newer (`flutter --version`)
- A device, emulator or Chrome for web

```bash
flutter doctor
```

### 2. Install dependencies

```bash
flutter pub get
```

### 3. Configure the backend (optional)

Copy the environment template and fill in your Supabase project:

```bash
cp .env.example .env
```

```dotenv
SUPABASE_URL=https://your-project-ref.supabase.co
SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

`.env` is git-ignored. The same file feeds `--dart-define-from-file`.

### 4. Run

```bash
# Web (Chrome) with the live backend
flutter run -d chrome --dart-define-from-file=.env

# Web without credentials: the app runs on mock data
flutter run -d chrome

# Android (emulator or device)
flutter run -d android --dart-define-from-file=.env

# iOS (macOS + Xcode only)
flutter run -d ios --dart-define-from-file=.env

# Desktop
flutter run -d macos --dart-define-from-file=.env   # or -d windows / -d linux
```

### 5. Build

```bash
flutter build web --release --dart-define-from-file=.env   # output in build/web
flutter build apk --release --dart-define-from-file=.env
flutter build ipa --release --dart-define-from-file=.env
```

To preview the web build locally:

```bash
cd build/web && python3 -m http.server 12000
```

## Deployment: GitHub Pages

The demo runs at **https://abawya1788.github.io/archnova-3d/** (mock data, no
credentials in the bundle).

```bash
./tool/deploy_gh_pages.sh              # build + commit + push gh-pages
./tool/deploy_gh_pages.sh --no-push    # stage the commit only
```

Two things make or break that URL, and the script does both:

- **`--base-href /archnova-3d/`** — the site is served from a sub-path, so a
  default build asks for `/main.dart.js` at the domain root, every asset 404s
  and the page stays blank.
- **`404.html`** — GitHub Pages has no SPA rewrite. Any deep link
  (`/archnova-3d/projects`) is answered with `404.html`, so that file must be a
  byte-for-byte copy of `index.html` for the router to boot. `.nojekyll` keeps
  Jekyll from touching the assets.

Pages is configured with source = `gh-pages`, folder = `/`, and the previous
deploy's `flutter_service_worker.js` can keep serving a stale shell: if a
device shows a blank page after a deploy, hard-reload once (or clear site data)
and it picks up the new build.

## Backend: Supabase (Sprint 2)

### 1. Environment variables

| Variable | Required | Used by | Notes |
| --- | --- | --- | --- |
| `SUPABASE_URL` | yes | app | `https://<ref>.supabase.co` |
| `SUPABASE_PUBLISHABLE_KEY` | yes | app | `sb_publishable_...`; safe in a client build because RLS decides access |
| `SUPABASE_ANON_KEY` | optional | app | legacy anon key, used only if the publishable key is empty |
| `SUPABASE_DB_URL` | no | Supabase CLI | needed only to `db push` migrations from a machine; contains the DB password |
| `SUPABASE_SERVICE_ROLE_KEY` | no | trusted backend only | bypasses RLS; never in a client build |

### 2. Apply the schema (one-time)

The migration creates four tables, the triggers that keep them consistent, the
transactional create RPC and every Row Level Security policy.

**Dashboard route (no secrets needed):** open your project → **SQL Editor** →
paste, in order:

1. [`supabase/migrations/20261224120000_sprint2_land_core.sql`](supabase/migrations/20261224120000_sprint2_land_core.sql)
   — users, projects, plots, subscriptions, RLS, `create_project_with_plot`.
2. [`supabase/migrations/20261224_sprint3_floor_plan.sql`](supabase/migrations/20261224_sprint3_floor_plan.sql)
   — `projects.floor_plan`, its array constraint and the `save_floor_plan` RPC.
3. [`supabase/migrations/20261225_sprint4_site_plan.sql`](supabase/migrations/20261225_sprint4_site_plan.sql)
   — replaces `save_floor_plan` with the zone-aware version (same signature, so
   it is safe to re-run and safe to skip until you draw outdoor areas).
4. [`supabase/migrations/20261226_sprint5_billing_admin.sql`](supabase/migrations/20261226_sprint5_billing_admin.sql)
   — billing columns and `billing_events` on top of the Sprint 2
   `subscriptions` table, the `admin_overview()` aggregate and its admin-only
   guard.

Then run `notify pgrst, 'reload schema';` (or Project settings → API → *Reload
schema cache*). Without that reload PostgREST keeps answering `PGRST205 /
PGRST202` (“table/function not found in the schema cache”) even though the
objects exist.

**CLI route:** export `SUPABASE_DB_URL` (connection string with the database
password) and run `npx supabase db push`.

Until the migration runs, the app stays usable: signing in works and the
dashboard shows *"The backend schema is not ready. Run the Sprint 2
migration…"* instead of a crash.

### 3. What the database enforces

| Rule | Mechanism |
| --- | --- |
| A project can never exist without a land boundary | deferred constraint trigger `projects_require_plot` |
| Area and perimeter cannot be forged | `create_project_with_plot` recomputes them in SQL (shoelace for polygons) |
| Users only read/write their own projects and plots | RLS policies + `owner_id = auth.uid()` filters in the client |
| Nobody can self-promote to admin | column-level grants on `public.users` (no grant on `role`) |
| Subscription rows are read-only for users | select-only grant; writes belong to a service-role backend |
| Every new auth user gets a profile row | `handle_new_user` trigger on `auth.users` |
| A floor plan can only be written by its owner, and the room counter cannot drift | `save_floor_plan` RPC: `owner_id = auth.uid()` filter, JSON array checks, `rooms` counts only room entries |
| A malformed plan can never be stored | payload validation (ids, names, numeric positive geometry, known zone kinds) + `projects_floor_plan_is_array` check constraint |

### 4. How the client talks to it

| Layer | Mock build | Supabase build |
| --- | --- | --- |
| Auth | `MockAuthRepository` | `SupabaseAuthRepository` — persisted session, `onAuthStateChange` keeps the router in sync |
| Projects | `MockProjectRepository` | `SupabaseProjectRepository` — `select` with embedded `plots`, creation through the RPC |
| Floor plan | in-memory update on save | `save_floor_plan` RPC, then a reload of the row |
| Billing | `MockBillingRepository` (in-memory upgrade) | `SupabaseBillingRepository` → Stripe Edge Functions; plan read from `subscriptions` |
| Admin | `MockAdminRepository` (sample numbers) | `SupabaseAdminRepository` → `admin_overview()` RPC |

## Billing with Stripe (Sprint 5)

The app never touches card data and never decides that a user is subscribed. It
asks a Supabase Edge Function for a Stripe URL, opens it, and then reads the
result from `public.subscriptions` — which only the webhook writes.

```
Pricing screen ──▶ stripe-checkout (JWT)  ──▶ Stripe Checkout ──▶ user pays
                                                                     │
public.subscriptions ◀── stripe-webhook (signature) ◀────────────────┘
        │
        └──▶ currentSubscriptionProvider (app reads plan on every launch)
```

| Piece | File |
| --- | --- |
| Checkout session | [`supabase/functions/stripe-checkout/index.ts`](supabase/functions/stripe-checkout/index.ts) |
| Customer portal (change card, invoices, cancel) | [`supabase/functions/stripe-portal/index.ts`](supabase/functions/stripe-portal/index.ts) |
| Webhook (the only writer of paid plans) | [`supabase/functions/stripe-webhook/index.ts`](supabase/functions/stripe-webhook/index.ts) |
| Shared Stripe helpers (price map, status folding) | [`supabase/functions/_shared/stripe.ts`](supabase/functions/_shared/stripe.ts) |

### 1. Create the prices

In the Stripe dashboard create four recurring prices and copy their ids:

| Plan | Cycle | Env var |
| --- | --- | --- |
| Architect ($19/mo) | monthly | `STRIPE_PRICE_ARCHITECT_MONTHLY` |
| Architect ($180/yr) | yearly | `STRIPE_PRICE_ARCHITECT_YEARLY` |
| Studio ($49/mo) | monthly | `STRIPE_PRICE_STUDIO_MONTHLY` |
| Studio ($490/yr) | yearly | `STRIPE_PRICE_STUDIO_YEARLY` |

### 2. Deploy the functions

```bash
supabase functions deploy stripe-checkout --no-verify-jwt=false
supabase functions deploy stripe-portal
supabase functions deploy stripe-webhook --no-verify-jwt   # Stripe cannot send a JWT
```

Secrets (project → Edge Functions → Secrets, or `supabase secrets set`):

```bash
STRIPE_SECRET_KEY=sk_live_...            # or sk_test_... while testing
STRIPE_WEBHOOK_SECRET=whsec_...
STRIPE_PRICE_ARCHITECT_MONTHLY=price_...
STRIPE_PRICE_ARCHITECT_YEARLY=price_...
STRIPE_PRICE_STUDIO_MONTHLY=price_...
STRIPE_PRICE_STUDIO_YEARLY=price_...
APP_URL=https://app.archnova3d.com       # return target after checkout
```

`SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are injected by the platform.

### 3. Point Stripe at the webhook

Add an endpoint `https://<ref>.supabase.co/functions/v1/stripe-webhook` and
subscribe to `checkout.session.completed`, `customer.subscription.created`,
`customer.subscription.updated` and `customer.subscription.deleted`. Copy the
signing secret into `STRIPE_WEBHOOK_SECRET`.

### 4. What the client does

| Action | Path |
| --- | --- |
| Choose a paid plan | `BillingController.choose` → `stripe-checkout` → open URL |
| Downgrade to Explorer | `BillingController.manage` → `stripe-portal` (Stripe cancels the paid subscription) |
| Manage card / invoices | `Manage billing` button → `stripe-portal` |
| Show the current plan | `currentSubscriptionProvider` reads `subscriptions` (free tier when the row says `explorer`) |

Without Supabase credentials the app uses `MockBillingRepository`: the upgrade
completes in memory, the plan banner and cards update, and nothing is charged.
Without deployed functions the screen explains that billing is not configured
yet instead of failing silently.

### 5. Admin metrics

`admin_overview()` returns one JSONB document — totals, plan breakdown, revenue
in cents, seven-day activity and the newest accounts — and raises `42501` for
anyone without `role = 'admin'` in `public.users`. Promote an account with:

```sql
update public.users set role = 'admin' where email = 'you@example.com';
```

| Admin dashboard (sample data) | Subscription on a paid plan |
| --- | --- |
| ![Admin](docs/screenshots/25-admin-dashboard.png) | ![Architect plan](docs/screenshots/23-subscription-architect.png) |

### 6. Google sign-in

Enable **Authentication → Providers → Google** in Supabase and paste the OAuth
client id/secret. Add `https://<ref>.supabase.co/auth/v1/callback` to the Google
authorized redirect URIs, and add your app origin (e.g.
`http://localhost:8080`) to Supabase's redirect allow-list. On web the browser
is handed off and the session arrives through `onAuthStateChange`; on Android
and iOS the flow returns to the app directly.

## Land boundary editor

A project is created together with its boundary; there is deliberately no
"create first, draw later" path.

- **Dimensions** — width × length in metres, area and fence length update live.
- **Draw polygon** — drag to trace an irregular boundary, tap to drop single
  corners, drag a corner to fine-tune, undo or clear. Coordinates snap to
  0.5 m, the canvas spans 40 × 40 m with an adaptive metre grid, and the area
  uses the shoelace formula (`lib/core/geometry/plot_geometry.dart`).
- The **Save land & create project** action stays disabled until the boundary is
  valid, so the room designer can only ever open on real land.

## Room designer and 3D view (Sprint 3 + 4)

`/projects/:id/design` — rooms, walls, openings and outdoor areas drawn on top
of the stored boundary, plus a 3D preview of the result.

- **Draw** — drag on the land to create an axis-aligned room; coordinates snap
  to 0.25 m, the room is named after its kind (`Living 1`, `Bedroom 2`, …) and
  selected immediately. Tap a room to select it, tap empty land to deselect.
- **Openings** — pick the *Door* or *Window* tool, then a wall (North / East /
  South / West). Doors are 0.9 m, windows 1.4 m with a 1.0 m sill, both centred
  on the wall and clamped to the wall length.
- **Rules** (`lib/features/design/domain/building_rules.dart`, pure Dart)
  — boxed inside the boundary, 0.5 m setback, minimum 4 m² and 1.5 m per side,
  no overlapping rooms, door 0.7–2.4 m, window 0.4–4.0 m, openings must fit the
  wall and must not overlap, one door per room (warning), 60 % coverage and 12
  rooms (warnings). Errors block saving, warnings do not; offending rooms are
  outlined in red and every message names the room, so nothing is a mystery.
- **Move and resize** — drag a room body to move it, drag a corner handle to
  resize; both snap to 0.25 m and are clamped to the boundary, so a plan cannot
  be pushed off the land by accident.
- **Site areas** (Sprint 4) — the *Site area* tool draws entrance, garden,
  driveway and path zones. Each kind has its own minimum size, zone-inside-land
  is an error, zone-over-building is a warning, and a plan is capped at 20
  outdoor areas.
- **3D preview** (Sprint 4) — `BuildingScene.fromPlan` extrudes every wall,
  splits walls around doors (two segments + lintel) and windows (sill + lintel +
  glass), and paints a dollhouse view with `CustomPainter`. Drag to orbit,
  scroll or use the +/- buttons to zoom, and the reset button re-frames the
  land. Faces are painted floors-first and far-to-near, and the projection is
  scaled to fit the viewport, so any plot shape stays on screen.
- **Save** — `FloorPlanWorkspace` → repository → `save_floor_plan` RPC, then the
  project list is patched in place so the detail page shows the new room count
  and built area without a refetch. Rooms and zones travel in one JSON array;
  zone entries carry `"type": "zone"`, so the RPC can keep `projects.rooms`
  honest and rows written in Sprint 3 stay readable.
- **Geometry helpers** live in `lib/core/geometry/plot_geometry.dart`:
  ray-casting point-in-polygon, distance to polygon boundary, grid snapping.

## AI layout assistant (Sprint 6)

`/projects/:id/assistant` — write what you want in plain words, get a complete
plan on the land you already saved, and a budget to go with it.

- **Brief parsing** (`lib/features/assistant/domain/entities/design_brief.dart`,
  pure Dart) — reads Arabic *and* English, Arabic-Indic digits included:
  `فيلا 3 غرف نوم، مطبخ وصالة` → 3 bedrooms, 1 kitchen, 1 living room, 2
  bathrooms. Storeys and a plot area mentioned in the text are reported back
  rather than silently ignored. No counts at all? The programme is inferred from
  the plot size.
- **Layout engine** (`layout_generator.dart`) — a squarified treemap partitions
  the building envelope by the requested room areas, so rooms tile the footprint
  exactly: no overlaps, no gaps, shared walls, every coordinate on the same
  0.25 m grid as the canvas. A public band faces the street, a corridor spine
  separates it from the private block, windows go on the longest external wall,
  and a garden band and driveway are added when the plot has room. Optional rooms are dropped (and said so) before
  any room is pushed under the legal minimum.
- **Cost estimation** (`cost_estimator.dart`) — gross area × structure and
  finishes rates, plus per-door, per-window and outdoor-works quantities, an 8 %
  contingency and a ±10 % band. Switching Economy / Standard / Premium reprices
  locally: no new request, no new rooms.
- **Corridors** — the private block (bedrooms, bathrooms) is split by a corridor
  spine running from the public band to the rear wall, and doors are cut against
  the room each one actually opens from: private rooms onto the corridor, public
  rooms onto the living room.
- **Engines** — `DemoLayoutAssistant` runs the bundled engine (offline, used by
  every test and by builds without Supabase credentials); `EdgeLayoutAssistant`
  asks the `design-plan` Edge Function (Sprint 7). A model answer is *only* used
  if it passes `BuildingRules`; otherwise the local engine's plan is shown with a
  note, and the budget is always computed locally.
- **The key** — the OpenAI key is a Supabase function secret. It is never
  compiled into the app, never entered by the user and never sent to the device:
  the client posts the brief and the plot, the function calls the model and
  returns a plan. See *AI layout assistant: deploying the function* below.
- **Accept or edit** — *Apply to plan* validates the proposal again, calls
  `save_floor_plan`, patches the project list and opens the room designer, where
  every wall, door and window can be moved by hand.

```bash
# bundled engine only: no backend, no key
flutter run -d chrome

# model-backed: point the app at the project whose function holds the key
flutter run -d chrome \
  --dart-define=SUPABASE_URL=https://<project>.supabase.co \
  --dart-define=SUPABASE_KEY=<anon key>
```

## AI layout assistant: deploying the function (Sprint 7)

The model call moved off the device. `supabase/functions/design-plan/` holds the
prompt (`prompt.ts`) and the handler (`index.ts`), and the key lives in function
secrets.

```bash
supabase functions deploy design-plan
supabase secrets set OPENAI_API_KEY=sk-...
# optional: supabase secrets set OPENAI_MODEL=gpt-4o-mini
```

The handler:

- verifies the caller's JWT (anon key + the user's access token) before doing
  anything, so an anonymous script cannot spend your tokens;
- caps the body at 16 kB and the boundary at 24 corners, then validates the plot
  and the brief;
- asks for `response_format: json_object`, times out after 45 s, and maps
  provider failures to `engine_unavailable` / `rate_limited` / `timeout` codes
  the app turns into readable messages;
- logs one structured line per call (`user`, `model`, token counts, duration)
  without the brief or the plan, so cost tracking never stores user content;
- never echoes the provider's error body, which can contain key hints.

The client (`edge_layout_assistant.dart`) re-validates the returned plan with
`BuildingRules`, falls back to the bundled engine when the model breaks a rule,
and keeps pricing local. On a 404 or an unconfigured project the app degrades to
the offline engine instead of failing.

## PDF export of the plan (Sprint 7)

![Exported floor plan PDF](docs/screenshots/30-plan-pdf-export.png)

*An AI-generated 9-room plan exported from the designer: corridor, garden and
driveway included, areas checked against the coverage limit.*

*Export PDF* in the room designer header turns the current draft into an A4
landscape sheet (`lib/features/export/`):

- the land boundary at true shape, site zones, every room with its colour, name
  and area, doors as gaps in the wall and windows as a double line;
- an areas table (land, built, coverage against the 60 % limit) and a legend
  with per-room areas;
- the platform's share/download sheet via `Printing.sharePdf`, so it works on
  web (download), mobile (share) and desktop (save dialog).

Notes: the sheet is fitted to the page and labelled *indicative drawing, not for
construction*.

### Arabic text in the PDF (Sprint 8)

![Arabic plan PDF](docs/screenshots/32-arabic-plan-pdf.png)

*Exported sheet with Arabic names: "فيلا روزا" as the title,
"غرفة النوم الرئيسية" and "المطبخ" inside the rooms, "سارة العبيدي" as the
owner. Rendered straight from the PDF the app produced.*

`package:pdf` draws one glyph per code point — it has no HarfBuzz, so Arabic
would come out as disconnected letters in the wrong order. `lib/features/export/
domain/arabic_shaper.dart` fixes that in two pure-Dart steps:

1. **join** — each letter becomes the positional form the font ships in the
   Arabic Presentation Forms-B block (initial / medial / final / isolated), and
   lam + alef collapse into their ligature;
2. **reorder** — the shaped line is flipped into left-to-right drawing order,
   keeping Latin words and numbers in their own reading order.

`assets/fonts/NotoNaskhArabic-Regular.ttf` (OFL, 200 kB, static instance of the
variable Noto Naskh) is embedded only when a label actually contains Arabic, so
Latin-only sheets stay small. Without the asset, names fall back to English
labels — a plan still prints, it just says *Floor plan* instead of the Arabic
name. The shaping tables are covered by reference vectors from `arabic_reshaper`
+ `python-bidi`, and `test/plan_pdf_test.dart` asserts the font is really
embedded (`/FontFile2`).

## DXF export (Sprint 8)

![DXF drawing rendered from an exported file](docs/screenshots/33-dxf-cad-preview.png)

*`docs/samples/villa-rosa.dxf` as a CAD renderer draws it: the notched boundary
on `SITE` with its area, walls as double lines broken at every opening, door
leaves with their 90° swing arcs, windows as glass lines across the gap, and
room labels with areas.*

![Export buttons in the room designer](docs/screenshots/31-dxf-export.png)

*The room designer header: the PDF button, and beside it the new DXF button.*

The **DXF button** next to *Export PDF* writes an AutoCAD **R12 (AC1009) ASCII**
drawing (`lib/features/export/domain/plan_dxf_writer.dart`):

| Layer | Contents |
| --- | --- |
| `SITE` | land boundary as a closed POLYLINE, outdoor zones, plot area label |
| `WALLS` | both faces of every wall, at the real `wallThicknessM`, broken exactly where a door or window cuts them |
| `DOORS` | leaf line at the hinge plus the quarter-circle swing arc, radius = clear width |
| `WINDOWS` | two glass lines across the opening, at a third and two thirds of the wall |
| `ROOMS` | room outline plus a `name area` label |

Details that matter when a CAD user opens the file:

- **Units are metres** and the drawing declares `$MEASUREMENT = 1`; coordinates
  are the plot coordinates from the editor.
- **Y is flipped** (`y_dxf = -y_plot`) so the plan is not mirrored: north stays
  up in CAD.
- R12 has no `LWPOLYLINE`, so polylines are written the long way
  (`POLYLINE` / `VERTEX` / `SEQEND`), and the file uses CRLF pairs like AutoCAD
  itself writes.
- Text follows the DXF R12 rule that it is ASCII, so Arabic names are dropped
  from the CAD text labels; the PDF is the sheet that carries them.

## DXF import (Sprint 9)

![Imported drawing in the room designer](docs/screenshots/40-dxf-import-applied.png)

*The bundled `docs/samples/villa-rosa.dxf` imported into a 32 × 45 m plot: three
rooms, a garden and an entrance zone, three doors and four windows, 71.5 m²
built — and the rule panel already says *No rule violations*.*

The **import button** in the designer header (next to *Export DXF*) opens a
sheet with three ways in: pick a `.dxf` file (`file_picker`, data in memory so
the web build works too), paste DXF text, or load the bundled sample.

| Import sheet, sample analysed | A file that is not a DXF |
| --- | --- |
| ![Import sheet](docs/screenshots/39-dxf-import-sample.png) | ![Invalid DXF](docs/screenshots/41-dxf-import-invalid.png) |

| Step | Where |
| --- | --- |
| Parse group-code pairs into sections and entities | `lib/features/export/domain/plan_dxf_reader.dart` |
| Entities → `FloorPlan`, units, placement, rule check | `lib/features/export/data/dxf_import_service.dart` |
| Review sheet with live stats and violations | `lib/features/design/presentation/widgets/dxf_import_sheet.dart` |
| Draft swap on *Import* (nothing saved until *Save floor plan*) | `FloorPlanController.loadImported` |

What the reader understands, and what it deliberately ignores:

- `LINE` (walls), `POLYLINE` / `VERTEX` / `LWPOLYLINE` (rooms when closed, zones
  on a site layer), `ARC` (door swing or window arc on a wall), `TEXT`
  (room and zone labels). `SEQEND` records and unknown entity types are skipped
  and reported as a note instead of failing the import.
- **Units**: `$INSUNITS = 4` (mm) is divided by 1000; anything else is metres,
  matching what the exporter writes.
- **Placement**: a drawing whose coordinates sit far from the origin is
  translated so its bounding box starts at the land corner — a CAD file in
  millimetres at (120000, 48000) still lands on the plot.
- Doors and windows are derived from arcs whose centre sits on a wall; the arc
  radius becomes the opening width. Missing openings are then added by the
  rule checker as warnings, not errors.
- Every imported room is validated with `BuildingRules.validate` before the
  *Import N rooms* button enables: blocking errors keep it disabled, warnings
  are listed in amber.

## Team workspaces (Sprint 9)

| Team sheet on desktop | Team sheet on a phone |
| --- | --- |
| ![Team sheet](docs/screenshots/37-team-sheet-invited.png) | ![Team sheet mobile](docs/screenshots/43-team-sheet-mobile.png) |

| Role | Can do |
| --- | --- |
| Owner | Everything, including inviting, re-roling and removing collaborators |
| Editor | Draw, import, run the AI assistant and save the plan |
| Viewer | Inspect the plan, the rule panel, the 3D view and every export; nothing that changes it |

- The project detail page carries a **Team & sharing** card with the signed-in
  account's role and the people on the project; the sheet behind *Share project*
  invites by email, re-roles and removes.
- `lib/features/team/domain/team_rules.dart` holds the rules both the UI and the
  repository enforce: valid address, no duplicate, no second owner, eight people
  per project, the owner cannot be removed, the last owner cannot be demoted.
- The designer asks `myProjectRoleProvider` for the role: a viewer gets a
  read-only toolbar, no import, AI or delete buttons, and the rule panel replaces
  *Save floor plan* with an explanation. Exports and the 2D/3D switch stay live.
- Nothing is persisted yet: `MockTeamRepository` seeds the demo projects with a
  believable team and keeps changes in memory for the session. An unlisted
  address is treated as the owner, because an account only sees a project it
  created. The Supabase version will read `project_members` rows and send
  invitation emails through an Edge Function.

## Large plots (Sprint 9)

A 5,000 × 5,000 m plot at the smallest zoom used to ask the grid for hundreds of
thousands of 0.25 m lines, and the rule engine compared every room with every
other room. Both are bounded now:

- `lib/features/design/presentation/widgets/plan_grid.dart` picks the smallest
  1-2-5 ladder step (0.25 m … 1,000 m) whose on-screen spacing stays at least
  9 px, caps each axis at 90 lines, marks every fifth line major and paints all
  of them as **two** paths — the grid is one draw call per pen, not per line.
- Overlap detection sorts rooms by left edge and stops the inner loop at the
  first room that starts past the current one, so a 200-room import costs
  hundreds of comparisons instead of 40,000 — same violations, same order.
- `FloorPlanPainter.shouldRepaint` compares the error set by content (not count),
  the selected zone, the terrace corners, the theme colours and the zoom.
- The 3D view caches its extrusion keyed by `FloorPlan` (which compares by
  value), so orbiting and zooming no longer re-extrude the building.
- `test/sprint11_persistence_test.dart` — `project_members` row mapping (role,
  status, lowered address, missing profile), the pinned `user_id` embed, the
  language store surviving a restart, and password reset refusing an empty
  address without touching the backend.
- `test/performance_test.dart` pins the grid budget at six zoom levels, the
  200-room sweep, the repaint conditions and a 200-room canvas render.

## Demo accounts

Mock builds (`flutter run` without `--dart-define-from-file=.env`) keep the auth
repository in memory:

| Goal | Credentials |
| --- | --- |
| Standard user | any email + password with 6+ characters (prefilled: `demo@archnova.com` / `archnova123`) |
| Admin dashboard | any email starting with `admin`, e.g. `admin@archnova.com` |

For quick manual testing against a brand-new project, turn off
**Authentication → Providers → Email → Confirm email** in the Supabase
dashboard; sign-up then returns a session immediately. With confirmation on
(the default), the app tells the user to confirm the address before signing in.

Real builds use real accounts. These are seeded in the project for review:

| Role | Email | Password |
| --- | --- | --- |
| Owner of the demo project | `archnova.demo.owner@gmail.com` | `ArchNova-Demo-2026` |
| Viewer of the demo project | `archnova.demo.viewer@gmail.com` | `ArchNova-Demo-2026` |
| Admin (platform dashboard) | `k772335513@gmail.com` | *(kept out of the repo)* |

The login screen shows **Try demo** / **Try admin** shortcuts only in mock mode.
With Supabase credentials the shortcuts disappear and real accounts are used:
sign up with your email, confirm the address if the project requires it, then
sign in. Sessions persist across reloads.

## Theming and responsiveness

- Material 3 themes for light and dark, driven by `themeModeProvider`
  (system → light → dark via the header toggle).
- Brand palette: blueprint blue `#2F6BFF`, teal accent `#16C7A8`, amber for
  subscription surfaces.
- Breakpoints: phone `< 700`, tablet `700–1079`, desktop `≥ 1080` px.
  `ResponsiveGrid` / `EqualHeightGrid` / `PageContainer` handle layout changes;
  the shell switches between sidebar and bottom navigation at 900 px.

## Testing and quality

```bash
flutter analyze     # zero issues expected
flutter test        # 269 tests: geometry, mapping, editors, rules, 3D, billing, AI, PDF, DXF in and out, Arabic, team, persistence, performance
```

Coverage highlights:

- `test/land_geometry_test.dart` — shoelace area in both winding orders,
  closed perimeter, duplicate-point normalisation, grid snapping.
- `test/project_mapper_test.dart` — PostgREST row → entity mapping (embedded
  plots as list *and* object), legacy rows without a plot, RPC payloads.
- `test/land_editor_test.dart` — dragging on the grid produces a valid polygon,
  tap/undo/clear, and the create button stays locked until the land is valid.
- `test/floor_plan_rules_test.dart` — every building rule: outside the boundary,
  setback, minimum size, overlap, door/window envelopes, openings off the wall or
  overlapping, coverage warnings, polygon land with a notch, JSON round-trip.
- `test/plan_dxf_import_test.dart` — writer → reader round trip (rooms, zones,
  doors, windows, metres), a millimetre drawing, an `LWPOLYLINE` room, a drawing
  far from the origin, and non-DXF text.
- `test/dxf_import_sheet_test.dart` — the bundled sample analyses, shows stats
  and imports into the draft; garbage keeps the import button disabled.
- `test/team_test.dart` — sharing rules (address, duplicates, second owner,
  workspace limit, last owner), the mock repository, role resolution per
  address, and the sheet for an owner (invite, duplicate error) and a viewer.
- `test/performance_test.dart` — grid step and line budget across six zooms,
  sweep overlap results in plan order, repaint conditions, 200-room canvas.
- `test/plan_dxf_test.dart` — the DXF is parsed back group-code by group-code:
  R12 header and units, the five layers, the land boundary in metres, wall faces
  that stop at each opening, the door swing arc (radius = width, 90° sweep) and
  window glass lines.
- `test/arabic_text_test.dart` — positional forms, lam-alef ligature, harakat
  between joining letters, right-to-left reordering with numbers and Latin words,
  bracket mirroring — all against reference vectors from `arabic_reshaper` and
  `python-bidi`.
- `test/floor_plan_editor_test.dart` — controller (snapping, door/window
  insertion, delete/clear, dirty tracking), canvas drag and tap gestures, the
  rules panel disabling/enabling save, and the workspace saving end to end.
- `test/building_scene_test.dart` — wall extrusion, door and window opening
  splitting, footprint framing, empty plan, projection maths.
- `test/room_transform_test.dart` — move/resize snapping, boundary clamping,
  dirty tracking, corner handles, unknown-room handling.
- `test/site_zone_test.dart` — zone JSON round-trip, Sprint 3 arrays still read
  as rooms, zone rules (too small, off the land, over the building), zone
  creation/move/delete through the controller, 3D patches per zone.
- `test/billing_controller_test.dart` — mock upgrade, Stripe URL hand-off,
  missing Edge Function, portal refusal for free users, failed URL open, message
  acknowledgement.
- `test/user_subscription_test.dart` — `subscriptions` row → entity (plan, cycle,
  status, period end), canceled subscriptions losing paid status, free defaults.
- `test/admin_overview_mapper_test.dart` — `admin_overview()` JSONB → dashboard
  entity, cents → dollars, tolerance for an older migration.
- `test/auth_google_test.dart` — mock Google sign-in, disabled provider error,
  web hand-off leaves no error behind.
- `test/subscription_page_test.dart` — free banner and plan cards, then an
  upgrade that flips the card to *Current plan* and reveals *Manage billing*.
- `test/edge_assistant_test.dart` — the client posts the brief and the plot and
  nothing secret, uses a valid model plan, replaces a rule-breaking plan with the
  bundled engine, and surfaces rate limits.
- `test/plan_pdf_test.dart` — the export is a real PDF (`%PDF` magic + EOF), an
  empty plan and a plot without corners still render, and non-Latin names fall
  back instead of printing empty boxes.
- `test/design_brief_test.dart` — Arabic and English briefs, Arabic-Indic
  digits, explicit bathroom counts, area mismatch notes, inferred programmes.
- `test/layout_generator_test.dart` — full programme inside the boundary, no
  overlapping rooms, coverage limit, a door per room and a window per outside
  wall, grid alignment, determinism, small plots dropping optional rooms,
  L-shaped plots, missing boundary.
- `test/cost_estimator_test.dart` — empty plan, contingency maths, tier
  ordering, per-room costs summing to the line items, bigger house costs more.
- `test/ai_plan_parser_test.dart` — model JSON (aliases, string numbers,
  malformed rooms skipped), typed failure when nothing usable comes back.
- `test/openai_assistant_test.dart` — signed request, budget computed locally,
  401 → `invalid_key`, unreadable answer, rule-breaking model plan replaced by
  the local engine, no call without a key.
- `test/ai_assistant_page_test.dart` — demo pill and inferred programme,
  generation into a proposal with rooms and cost, accept handing the plan to the
  caller, tier switch repricing without regenerating.
- `test/widget_test.dart` — launch → splash → login, sign in → dashboard, phone
  layout overflow guard.

Both migrations were additionally verified against a real PostgreSQL instance:

- Sprint 2 — rectangle 20 × 30 → 600 m² / 100 m, polygon square → 100 m² / 40 m,
  inserts without a plot rejected, cross-user reads return 0 rows,
  `update users set role='admin'` denied, subscription writes denied.
- Sprint 3 — `save_floor_plan` stores two rooms and syncs `projects.rooms`,
  a non-array payload and a negative room size are rejected, another account
  cannot write the plan, `anon` has no execute grant, and re-running the
  migration is a no-op.
- Sprint 4 — a plan with two rooms and two zones stores four entries but
  `projects.rooms = 2`, an unknown zone kind or a zero-sized zone is rejected,
  a room without a name is still rejected, and another account cannot write the
  plan.
- Sprint 5 — `admin_overview()` returns the full aggregate for an admin, raises
  `42501` for a signed-in non-admin and refuses `anon`; the migration re-runs
  as a no-op. `test/plan_contract_test.dart` covers the same RPCs from Dart when
  `ARCHNOVA_PG_TEST` points at a migrated database.

## Arabic interface (Sprint 10)

| Subscription in Arabic | Admin dashboard in Arabic |
| --- | --- |
| ![Arabic subscription](docs/screenshots/53-subscription-ar.png) | ![Arabic admin](docs/screenshots/58-admin-ar.png) |

*The language chip in the header swaps the dictionary, the text direction and
the numerals' context in one rebuild — the sidebar, the stat tiles, the chart
legends and the payment note all follow.*

| Room designer | AI assistant |
| --- | --- |
| ![Arabic designer](docs/screenshots/63-designer-2d-ar.png) | ![Arabic assistant](docs/screenshots/65-assistant-ar.png) |

How it fits together:

- **One dictionary, no code generation.** `lib/core/localization/arabic_strings.dart`
  is a `const Map<String, String>` of English → Arabic pairs; missing keys fall
  back to the English source, so a new widget never crashes the app.
- **Templates for composed strings.** Keys may carry `{0}`, `{1}` placeholders
  (`'{0} m walls · {1} rooms'`). `AppLocalizations.translate` turns each key into
  a regex and tries the **most specific** template first, so the generic
  `'{0} · {1}'` separator entry never swallows a dedicated line.
- **Values are translated too.** A filled value is re-translated one level deep
  (`'0 m²'`, `'mock repository'`), which keeps area and source labels in Arabic
  without threading the localizer through formatting helpers.
- **Painted text follows the language.** `FloorPlanPainter` takes a `translate`
  callback (defaulting to identity) so room names, the plot area label and the
  dimension chips drawn on the canvas are Arabic as well.
- **Direction.** `MaterialApp` is given `language.locale`, and the localization
  delegates turn Arabic into `TextDirection.rtl` for the whole tree, so rows,
  icons and scrollbars mirror without per-widget work.
- **Numbers and currency.** Money keeps `$` and thousands separators; the
  Arabic strings around them carry the percent sign as `٪` where the sentence
  needs it.

`AppText` — the app's replacement for `Text` — performs the lookup, so the
common case is free: write the English sentence and add one dictionary line.

### Verified on the live build

| Custom sides, L-shaped plot | Admin dashboard |
| --- | --- |
| ![Arabic custom sides](docs/screenshots/70-live-sides-ar.png) | ![Arabic admin live](docs/screenshots/73-live-admin-ar.png) |

*A walk through the deployed site on 2026-01-02: sign in, switch to Arabic,
enter a six-side L-shaped boundary (N20 E10 S8 E12 S12 W22 → **344 m²**, the
area the shoelace formula gives), save it, and the project page draws the same
outline with its perimeter of 84 m. The admin demo account then reaches the
Arabic admin dashboard.*

Two defects surfaced only on that walk and are fixed: the compass picker
printed `N/E/S/W` (now `ش/ق/ج/غ`), and the gap pill rendered the raw
`Gap {0} m` key instead of the measured distance.

### Demo admin access

The login screen lists two ready-made accounts. *Admin demo*
(`admin@archnova.dev`) signs in with the admin role, and the mock repository
grants that role to **any** address starting with `admin` (for example
`admin.noor@studio.ae`), so the admin dashboard is reachable without a Supabase
project. Regular accounts never see the entry; `AppNavDestinations.forRole`
filters it, and `test/admin_demo_test.dart` pins both directions.

## Live backend (Sprint 11)

Sprint 10 could run without a server; this sprint makes the server the source
of truth. With `.env` present the app boots `Supabase.initialize()` inside
`AppBootstrap`, and every provider picks the Supabase repository instead of the
mock one (`AppConfig.hasBackend` is the single switch).

| Data | Table | Written by |
| --- | --- | --- |
| Accounts and sessions | `auth.users` | `SupabaseAuthRepository` (password grant, Google OAuth, reset mail) |
| Profile row | `public.users` | sign-up trigger, then the profile screen |
| Projects | `public.projects` | `create_project_with_plot()` RPC, then edits through the REST API |
| Land boundary | `public.plots` | the same RPC, transactionally with the project |
| Rooms and site zones | `projects.floor_plan` (one JSON array) | `save_floor_plan()` RPC |
| Team | `public.project_members` | `SupabaseTeamRepository` (invite, role change, remove) |
| Plan and payments | `public.subscriptions`, `public.billing_events` | Stripe webhook (service role), read by the app and by `admin_overview()` |

### The `project_members` migration

`supabase/migrations/20261227090000_sprint11_project_members.sql` rebuilds the
team table that Sprint 9 kept in memory:

- **Policies.** Owners insert, update and delete; members select their own
  project's rows. A member can always read the project they belong to
  (`projects_select_member`), which is what makes a shared project appear on
  the invitee's dashboard.
- **Guard trigger.** Rejects a malformed address, a second owner, a ninth seat
  and an owner removal — but allows the cascade that runs when the project
  itself is deleted, since the parent row is gone by then.
- **Invitations.** `user_id` is resolved with `lower(email)` at insert time.
  An address without an account stays `invited` and starts working the moment
  that person signs up with the same email.
- **Billing audit.** Admins get a read policy on `billing_events` so the
  revenue tiles never depend on the client's own rows.

Apply it with the Supabase CLI (`supabase db push`) or by running the file
against the database; `tool/verify_supabase.py` then proves the policies still
behave.

### Backend and browser verification

```bash
# 1. Schema, policies and RPCs, without the UI (needs SUPABASE_DB_URL to seed
#    throwaway accounts; every assertion after that goes through PostgREST with
#    that account's own JWT, so RLS is exercised exactly like a real client)
python3 tool/verify_supabase.py

# 2. Sign in an account that has no password yet (service role, bypasses RLS)
python3 tool/create_supabase_user.py --email you@example.com --password '...'

# 3. Serve the release build locally and walk it in a browser
flutter build web --release --base-href /archnova-3d/ --dart-define-from-file=.env
python3 -m http.server 12000 --directory build
```

The same walk ran twice on 2026-01-02: against the local release build, and
against the deployed site at
<https://abawya1788.github.io/archnova-3d/> (bundle `0f50e6d`, checked byte for
byte against `origin/gh-pages` before the browser run).

| Step | Result |
| --- | --- |
| Sign in as the demo owner | Dashboard, empty state, footer *data source: Supabase* |
| New project — `Villa Noor`, Riyadh, 20 × 25 m | Project page shows 500 m² and a 90 m perimeter; the row and its plot are in Postgres |
| Draw two rooms, save | `rooms = 2`, `floor_plan` holds both rooms with their openings; the 3D tab extrudes the same plan |
| Export | `archnova-villa-noor.pdf` and `archnova-villa-noor.dxf` land in the browser downloads |
| Share project → invite as **Viewer** | `project_members` gains the row, the sheet resolves the invitee's real name |
| Sign in as that viewer | The shared project appears; the project page says *Read-only access · ask the owner to edit* |
| Sign in as the admin | Admin dashboard reports 6 users, 4 projects, 0 paid subscribers — computed by `admin_overview()` |
| Switch to Arabic, reload | The UI stays Arabic, the session survives, the sidebar moves to the right |

| New project on the live backend | Team sheet | Floor plan saved to Postgres |
| --- | --- | --- |
| ![New project](docs/screenshots/82-real-new-project-form.png) | ![Team sheet](docs/screenshots/88-real-team-invited.png) | ![Saved plan](docs/screenshots/84-real-floor-plan-saved.png) |

| Viewer access | Live admin metrics | Arabic dashboard |
| --- | --- | --- |
| ![Viewer](docs/screenshots/89-real-viewer-readonly.png) | ![Admin](docs/screenshots/90-real-admin-dashboard.png) | ![Arabic](docs/screenshots/91-real-dashboard-ar.png) |

On the deployed site the owner sign-in lands on a dashboard holding *Villa
Noor* with its real 500 m², the footer reports *Sprint 11 · synced with
Supabase*, the Arabic switch survives a reload together with the session, and
the admin account reads 6 users and 5 projects from `admin_overview()`.

| Live dashboard | Arabic after reload | Live admin metrics |
| --- | --- | --- |
| ![Live dashboard](docs/screenshots/95-live-dashboard-owner.png) | ![Arabic reload](docs/screenshots/96-live-dashboard-ar-reload.png) | ![Live admin](docs/screenshots/97-live-admin.png) |

Two defects surfaced on that walk and are fixed: the team select embedded
`users` through two foreign keys at once (PostgREST answers `PGRST201` until the
`user_id` constraint is named), and deleting a project tripped the owner-removal
guard on the cascading `project_members` row.

### Sign-up mail on a fresh project

New Supabase projects send confirmation mail through a shared, heavily
rate-limited SMTP relay (`429 over_email_send_rate_limit`), and addresses on
reserved TLDs such as `.test` are rejected outright. While evaluating:

- turn **Authentication → Providers → Email → Confirm email** off, or
- configure a custom SMTP provider, or
- create accounts ahead of time with `tool/create_supabase_user.py`, which
  writes an already-confirmed user through the service role.

## Survey input (Sprint 12)

`LandInputMode.survey` sits next to *Dimensions*, *Custom sides* and *Draw
polygon*. Two tabs share one result:

- **Sides & bearings** — `SurveySide(list: CompassSide.north, lengthMeters: 20)`
  and friends, with an optional `deviationDegrees` that tilts a side off the
  compass. `SurveyOutline.build` walks the sides from the first peg; the table
  shows the running corner count, the closing gap and the corner angles.
- **Coordinates** — `SurveyOutline.fromCoordinates`, one X (east) / Y (north)
  pair per corner; repeating the first peg closes the loop.

`SurveyOutline.lShapeExample()` is the built-in sample: an L-shaped plot of
244 m², 70 m perimeter, six corners and one reflex 270° corner. The closure is
the gate: a traverse that misses by more than `toleranceMeters` (1 cm) reports
which axis is short and by how much, and the save button stays disabled until
it is repaired.

`SurveyResult` carries the failure twice — `error` is the finished English
sentence and `errorKey` + `errorValues` hold the `{0}`/`{1}` template, so
`localisedError(context.tr)` prints the same diagnosis in Arabic with the
numbers substituted.

The walk below ran against the local release build with the real Supabase
project, signing up a throw-away account (`tool/e2e_sprint12.py`), and passed
unchanged on the deployed site at <https://abawya1788.github.io/archnova-3d/>
(`gh-pages` `eab4d0f`, `main.dart.js` sha256 `271c5f5f338cfe87793ce16d…`,
checked byte for byte against the local build before the browser run):

| Step | Result |
| --- | --- |
| Sign up, open *New project* → *Precise survey* | Seeded 20 × 30 m traverse closes at 600 m², 0.00 m gap |
| *Load the L-shaped example* | 244 m², 70 m perimeter, one 270° corner, angles total 720° |
| Retype the south side 12 → 10 m | *Closure: Open*, gap 2.00 m, **"The north sides add up to 20.00 m but the south sides add up to 18.00 m — 2.00 m is missing"**, save disabled |
| Restore 12 m, name it *Survey L plot*, save | Project page: free polygon · 6 corners · 244 m² · 70 m, persisted in Postgres |
| Draw a boundary, tap a side, type 12 m | *Side 1 is now 12.00 m · 507.00 m² · closed*; the neighbouring side recalculates to 30.02 m |
| Switch to Arabic, load the example | 244 م² · 70.00 م · 6 زوايا · 0.00 م gap · مغلق, compass initials ش/ق/ج/غ in RTL |

| Compass traverse | Closure refused, in words | Arabic traverse |
| --- | --- | --- |
| ![Survey table](docs/screenshots/sprint12-04-survey-l-shape.png) | ![Closure error](docs/screenshots/sprint12-05-survey-north-south-gap.png) | ![Arabic survey](docs/screenshots/sprint12-08b-survey-arabic-readout.png) |

| Exact side length dialog | After retyping a side | Saved to Postgres |
| --- | --- | --- |
| ![Side dialog](docs/screenshots/sprint12-11-side-length-dialog.png) | ![Retyped side](docs/screenshots/sprint12-12-polygon-after-edit.png) | ![Saved survey plot](docs/screenshots/sprint12-06-project-saved.png) |

| Sign-up | Dashboard | Survey mode, before the first side |
| --- | --- | --- |
| ![Sign-up](docs/screenshots/sprint12-01-auth.png) | ![Dashboard](docs/screenshots/sprint12-02-dashboard.png) | ![Empty survey](docs/screenshots/sprint12-03-survey-empty.png) |

| Traverse closed again | Saved project, Arabic | Every side labelled |
| --- | --- | --- |
| ![Closed traverse](docs/screenshots/sprint12-05b-survey-closed.png) | ![Arabic project](docs/screenshots/sprint12-07-project-arabic.png) | ![Side labels](docs/screenshots/sprint12-10-polygon-with-side-lengths.png) |

The Arabic traverse at the top of this section is the same table after the
language switch (`sprint12-08-survey-arabic-example.png` is the unscrolled
view), and `sprint12-13-polygon-final.png` shows the finished hand-drawn plot
once the edited side is accepted.

## Roadmap

1. ~~**Sprint 4 — 3D + layout:** extrude the saved plan into a 3D view, site
   layout (entrance, garden, driveway), room dragging/resizing after creation.~~ ✅
2. ~~**Sprint 5 — business layer:** Stripe Checkout + customer portal, webhook
   as the single plan writer, `admin_overview()` aggregate, Google OAuth.~~ ✅
3. ~~**Sprint 6 — scale:** AI layout assistant, cost estimation.~~ ✅
4. ~~**Sprint 7 — secure AI and exports:** server-side model call, corridor
   circulation, PDF plan export.~~ ✅
5. ~~**Sprint 8 — CAD export and Arabic plans:** AutoCAD R12 DXF with layer
   split, embedded Noto Naskh Arabic with shaping and right-to-left ordering.~~ ✅
6. ~~**Sprint 9 — collaboration and polish:** team workspaces with owner /
   editor / viewer roles, DXF round-trip import, performance pass on large
   plots.~~ ✅
7. ~~**Sprint 10 — Arabic interface and demo access:** full Arabic
   localization of every screen, RTL layout, admin demo sign-in.~~ ✅
8. ~~**Sprint 11 — persistence:** real `project_members` table with RLS,
   guarded invitations, password reset, live projects and floor plans, and a
   language choice that survives a reload.~~ ✅
9. ~~**Sprint 12 — precise survey input:** compass traverse with deviation
   angles, X/Y coordinate traverse, closure diagnostics in plain words, exact
   side lengths on a drawn boundary.~~ ✅
10. **Sprint 13 — paid seats and offline drafts:** per-seat limits enforced by
    plan, invitation emails through a real SMTP provider, cached drafts that
    upload when the connection returns, and Stripe price ids wired per role.

## Project conventions

- One feature = one folder with `domain/`, `data/`, `presentation/`.
- Widgets never talk to a repository directly; they go through providers.
- Keep entities free of Flutter UI types where practical.
- Prefer small, composable widgets in `shared/widgets` over copy-pasted styling.
