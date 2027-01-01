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
flutter test                    # 27 tests (geometry, mapper, editor, app flows)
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

## UI verification

Playwright + `/usr/bin/chromium` is available and was used to verify the built
web app end-to-end (splash → login → dashboard → land editor → project detail).
Screenshots live in `docs/screenshots/`.

Flutter web renders to canvas, so text is only in the DOM once semantics is on:

```python
await page.evaluate("document.querySelector('flt-semantics-placeholder')?.click()")
```

Then `page.inner_text("body")` returns the whole tree. Text nodes intercept
pointer events, so click with `page.mouse.click(*bbox_centre)` (or
`force=True`); `ChoiceChip`s surface as `role="checkbox"` with an `aria-label`.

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
