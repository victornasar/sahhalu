# Sahhalu — Agent Guide

Native macOS dua reminder app (SwiftUI + SwiftPM, **no Xcode.app**). Built around the **Ink on paper, at dawn** brand system (`DIRECTION.md`).

## Commands (source of truth)

| Goal | Command |
| --- | --- |
| Full verification gate (run before reporting done) | `./scripts/check.sh` |
| Unit tests (`SahhaluCore` only, Swift Testing) | `./scripts/test-core.sh` |
| Build `.app` into `dist/` only | `MACSKILLS_SKIP_INSTALL=1 ./scripts/build-app.sh release` |
| Build, install & launch `/Applications/Sahhalu.app` (run after any app change) | `./scripts/build-app.sh && open "/Applications/Sahhalu.app"` |

Do **not** run bare `swift build` or `swift test` — Command Line Tools on macOS 27+ needs the macOS 26 SDK pin (`scripts/sdk.sh`) and the `TestingMacros` plugin path (`scripts/test-core.sh`).

## Architecture & Boundaries

```text
SahhaluCore/   Pure Swift logic + Swift Testing tests. NO SwiftUI, AppKit, or UserNotifications.
  Sources/SahhaluCore/
    AppState.swift      Codable state, starter seeding, JSONStateStore (atomic save/load)
    DuaProgress.swift   DuaItem, StarterDuas, DuaLog (moments only; gap detection for "Welcome back")
    Reminders.swift     TimeOfDay, ReminderSettings, pure ReminderPlanner
App/           macOS SwiftUI app (@main SahhaluApp, MenuBarExtra, UNUserNotificationCenter).
  Model/                AppStore (@Observable single source of truth), MainWindowOpener, TimeOfDay+Date
  Notifications/        ReminderScheduler (passive notifications + 30m snooze)
  Views/                Theme (color/motion/font tokens), Brand, TodayView, DuaViews, MenuBarViews, SettingsView
  Resources/            Loose files copied into Contents/Resources (loaded via Bundle.main)
scripts/       sdk.sh, build-app.sh, test-core.sh, check.sh
DIRECTION.md   Brand system, color tokens, voice, and pass/fail visual constraints.
```

### Hard Rules

1. **Test logic in `SahhaluCore`:** any new scheduling, state, filtering, or persistence rule goes in `SahhaluCore` with Swift Testing coverage in `SahhaluCore/Tests/SahhaluCoreTests/`.
2. **State lives in one place:** `~/Library/Application Support/Sahhalu/state.json` via `JSONStateStore`. `AppStore` saves immediately on every mutation and re-plans reminders.
3. **Brand constraints (`DIRECTION.md`):**
   - Palette: Paper (`#F6F3EC` / `#141416`), Midād (`#1A1918` / `#EFEAE0`), Graphite (`#6E6A63` / `#9A958C`), Fajr (`#3E5A7A` / `#8FA9C8`).
   - **No green, no gold, no gradients.** Fajr is reserved strictly for meaningful moments (dua made, dua saved).
   - **Motion:** 300–450ms gentle ease-in-out (`SahhaluTheme.settle`). Never bouncy.
   - **Voice:** warm, brief, guilt-free. `"Welcome back"` after missed days. **Never add streaks, miss counters, catch-up reminders, or app blocking.**
4. **Resources:** ship loose files in `App/Resources/` and load through `Bundle.main` — never rely on `Bundle.module` or `actool`. Fonts (`*.ttf`) are registered at launch with `BundledFonts.register()`. Arabic dua text uses Noto Naskh Arabic (`BundledFonts.arabicFamily`), with line spacing from `BundledFonts.arabicLineSpacing(size:)`. Never add tracking to Arabic, and never override layout direction on Arabic `Text`.
5. **Build & launch after every app change:** at the end of every ticket/change that touches the app, run `./scripts/check.sh` and then `./scripts/build-app.sh && open "/Applications/Sahhalu.app"` so the updated app is installed and running.

## Known Gotchas

- **Design archive folders:** `Sahhalu Logo Assets/` and `Sahhalu Logo Assets v2.zip` in the repo root are source design exports, not build inputs.
- **Permissions:** never add Accessibility or Screen Recording entitlements; Sahhalu is reminders-only.
