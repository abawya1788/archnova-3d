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
flutter test                    # 10 unit + widget tests
flutter build web --release     # output: build/web
cd build/web && python3 -m http.server 12000   # preview build on port 12000
```

`flutter build web` takes ~65 s; run it in the background and poll the log when
working with tool timeouts.

## Architecture rules

- `lib/core` = framework wiring (theme, routing, config, utils).
- `lib/shared` = reusable widgets/painters with no feature knowledge.
- `lib/features/<feature>/{domain,data,presentation}`. Widgets never touch
  repositories directly; they read Riverpod providers.
- Mock data lives in `features/*/data/repositories/mock_*_repository.dart`
  behind an interface in `features/*/domain/repositories/`. Swapping to
  Supabase means a new implementation + one provider override.
- Router branches must stay in the same order as `AppNavDestinations.forRole`
  (`projects`, `subscription`, `admin`).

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

## UI verification

Playwright + `/usr/bin/chromium` is available and was used to verify the built
web app end-to-end (splash → login → dashboard → admin → new project). Console
errors were empty at the time of the last sprint. Screenshots live in
`docs/screenshots/`.
