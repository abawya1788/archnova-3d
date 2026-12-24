# ArchNova 3D

Cross-platform land-planning and architectural design app built with Flutter.

ArchNova 3D walks a user from **land boundary → layout → room design → 3D preview**,
on web, Android, iOS and desktop from a single codebase.

> **Status: Sprint 1 — foundation.** All screens are built and wired to in-memory
> mock repositories. No database, payment provider or 3D engine is connected yet.

![Splash and login](docs/screenshots/01-login.png)

## Sprint 1 scope

| Area | What is implemented |
| --- | --- |
| Splash | Animated brand launch screen, session restore, router hand-off |
| Auth | Sign in / sign up form with validation, password visibility, Google button (UI only) |
| Dashboard | Greeting, KPI cards, "New Project" and "Subscription" entry points, project grid |
| New Project | Plot dimensions, live area + perimeter calculation, mock project creation |
| Subscription | Monthly/yearly toggle, three plan tiers, upgrade placeholders |
| Admin | Total users, total projects, paid subscribers, MRR, weekly chart, newest accounts |
| Shell | Sidebar on desktop/tablet, bottom navigation on phones, role-aware admin entry |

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
│   ├── bootstrap/              # startup wiring (optional Supabase init)
│   ├── config/                 # AppConfig (app name, dart-defines, mock latency)
│   ├── constants/              # layout + timing constants
│   ├── routing/                # RoutePaths + GoRouter provider with guards
│   ├── theme/                  # colours, Material 3 light/dark themes, theme mode
│   └── utils/                  # responsive helpers, validators, formatters
├── shared/
│   ├── painters/               # blueprint grid painter
│   └── widgets/                # AppLogo, AppCard, GradientButton, fields, grids
└── features/
    ├── splash/
    ├── auth/                   # domain/entities, data/mock repo, presentation
    ├── projects/               # project entity, mock repo, dashboard, new project
    ├── subscription/           # plans, billing cycle, pricing screen
    ├── admin/                  # admin overview entity, mock repo, dashboard
    └── shell/                  # adaptive navigation shell
```

**Data flow.** Widgets read Riverpod providers → providers call a repository
interface → a mock implementation returns data after a simulated latency.
Swapping in Supabase later means adding a new repository implementation and
changing one `Provider` override; no widget changes.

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

### 3. Run

```bash
# Web (Chrome)
flutter run -d chrome

# Android (emulator or device)
flutter run -d android

# iOS (macOS + Xcode only)
flutter run -d ios

# Desktop
flutter run -d macos     # or -d windows / -d linux
```

### 4. Build

```bash
flutter build web --release        # output in build/web
flutter build apk --release
flutter build ipa --release
```

To preview the web build locally:

```bash
cd build/web && python3 -m http.server 12000
```

## Demo accounts (Sprint 1)

The auth repository is in-memory, so nothing leaves the device.

| Goal | Credentials |
| --- | --- |
| Standard user | any email + password with 6+ characters (prefilled: `demo@archnova.com` / `archnova123`) |
| Admin dashboard | any email starting with `admin`, e.g. `admin@archnova.com` + 6+ characters |

The login screen also has **Try demo** and **Try admin** shortcuts. Sessions are
not persisted, so reloading the page returns to the login screen.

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
flutter test        # unit tests + widget smoke tests
```

The widget tests drive the real app: launch → splash → login, sign in → dashboard,
and a phone-sized layout check that guards against overflow regressions.

## Connecting Supabase (Sprint 2 preview)

`AppBootstrap` initialises Supabase only when both defines are present:

```bash
flutter run -d chrome \
  --dart-define=SUPABASE_URL=https://your-project.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=your-anon-key
```

Without them the app logs `running on mock data` and uses the mock repositories.

## Roadmap

1. **Sprint 2 — identity and persistence:** Supabase auth, projects table with
   RLS, real session restore, map boundary drawing.
2. **Sprint 3 — design tools:** 2D room editor (walls, doors, windows),
   structural rule validation, 3D preview, subscription + billing.
3. **Sprint 4 — scale:** AI layout assistant, team workspaces, exports,
   performance pass on large plots.

## Project conventions

- One feature = one folder with `domain/`, `data/`, `presentation/`.
- Widgets never talk to a repository directly; they go through providers.
- Keep entities free of Flutter UI types where practical.
- Prefer small, composable widgets in `shared/widgets` over copy-pasted styling.
