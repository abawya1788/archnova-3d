# ArchNova 3D

Cross-platform land-planning and architectural design app built with Flutter.

ArchNova 3D walks a user from **land boundary → layout → room design → 3D preview**,
on web, Android, iOS and desktop from a single codebase.

> **Status: Sprint 4 — 3D preview, editable rooms and outdoor areas.**
> The saved plan is extruded into an orbitable 3D model, rooms can be moved and
> resized after creation, and the site layout (entrance, garden, driveway, path)
> is drawn and stored next to the rooms.

![3D preview of a saved plan](docs/screenshots/19-3d-view.png)

## Sprint 1 to 4 scope

| Area | What is implemented |
| --- | --- |
| Splash | Animated brand launch screen, session restore, router hand-off |
| Auth | Sign in / sign up with validation, Supabase email+password, persisted session, Google button (UI) |
| Dashboard | Greeting, KPI cards, "New Project" and "Subscription" entry points, project grid |
| Land boundary | **Mandatory** plot per project: exact dimensions *or* a hand-drawn polygon on a 1 m grid, with live shoelace area/perimeter |
| Project detail | Land summary, scale drawing, design pipeline with room design gated on a saved boundary |
| Subscription | Monthly/yearly toggle, three plan tiers, upgrade placeholders |
| Admin | Total users, total projects, paid subscribers, MRR, weekly chart, newest accounts (mock) |
| Shell | Sidebar on desktop/tablet, bottom navigation on phones, role-aware admin entry |
| Room designer | **2D floor plan on the saved boundary**: drag rooms, door/window per wall, live building-rule panel, save to Supabase |
| Editing | Rooms move by dragging the body and resize from corner handles, snapped to 0.25 m and clamped to the land |
| Site layout | Entrance, garden, driveway and path zones drawn on the land, with area limits and overlap warnings |
| 3D preview | Dollhouse extrusion of walls with real door/window openings, orbit + zoom, fit-to-viewport framing |
| Backend | Supabase schema + RLS + transactional `create_project_with_plot` and `save_floor_plan` RPCs (rooms and zones in one JSON array) |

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

## Demo accounts (mock builds only)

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

The login screen shows **Try demo** / **Try admin** shortcuts only in that mode.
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
flutter test        # 91 tests: geometry, mapping, editors, rules, 3D scene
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

## Roadmap

1. ~~**Sprint 4 — 3D + layout:** extrude the saved plan into a 3D view, site
   layout (entrance, garden, driveway), room dragging/resizing after creation.~~ ✅
2. **Sprint 5 — business layer:** subscription + billing (Stripe), real admin
   aggregates from a service-role view, Google OAuth, password reset.
3. **Sprint 6 — scale:** AI layout assistant, team workspaces, exports,
   performance pass on large plots.

## Project conventions

- One feature = one folder with `domain/`, `data/`, `presentation/`.
- Widgets never talk to a repository directly; they go through providers.
- Keep entities free of Flutter UI types where practical.
- Prefer small, composable widgets in `shared/widgets` over copy-pasted styling.
