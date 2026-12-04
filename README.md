# Sahhalu

A quiet native macOS dua reminder app. Built around an **ink on paper, at dawn** notebook design — no streaks, no miss counters, no catch-up reminders, and no app blocking.

## Features

- **Time-of-day sets:** Morning, Throughout the day, Evening, Night, and Before sleep (past bedtime, with a gentle note when working late). Morning and evening duas run as a short sequence with progress dots and repeat counters (`1 of 3`, `2 of 3`…).
- **Always one shortcut away:** Press `⌃⌥Space` anywhere to toggle the floating dua panel, or click the menu bar icon.
- **Gentle presence:** Optional wake/unlock prompt (with a 3-hour cooldown and auto-dismiss), passive notifications with 30-minute snooze, and Launch at login.
- **In-window notebook pages:** Today, My duas (grouped by moment, with a Fajr marker on high-reward duas), and Settings (`⌘,`) all live in one fixed-size window.
- **Local-only:** State is stored locally in `~/Library/Application Support/Sahhalu/state.json`. No accounts, no telemetry, and no Accessibility or Screen Recording permissions.

## Stack

- Native macOS SwiftUI + SwiftPM (Command Line Tools, no Xcode.app required)
- `MenuBarExtra`, Carbon global hotkey (`⌃⌥Space`), `UNUserNotificationCenter`, `SMAppService`
- `SahhaluCore` pure Swift package with Swift Testing
- Bundled Noto Naskh Arabic font (SIL OFL)

## Getting started

```bash
# Run core tests + release build + bundle checks
./scripts/check.sh

# Build, install, and launch /Applications/Sahhalu.app
./scripts/build-app.sh
open "/Applications/Sahhalu.app"

# Build to dist/ without installing
MACSKILLS_SKIP_INSTALL=1 ./scripts/build-app.sh release

# Run core tests only
./scripts/test-core.sh
```

## Project structure

- `App/` — SwiftUI views (`TodayView`, `DuaViews`, `SettingsView`, `DuaPanelView`), menu bar, global hotkey, wake observer, notification scheduler, and bundled resources
- `SahhaluCore/` — pure domain logic (time-of-day schedule, sitting progress, starter duas, reminder planner, JSON store) and Swift Testing suite
- `scripts/` — SDK pin, build/sign script, starter generator, test runner, and verification gate
- `DIRECTION.md` — brand system and visual constraints
- `AGENTS.md` — architecture map and coding rules
