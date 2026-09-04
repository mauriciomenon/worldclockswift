# menuClock

macOS menu bar world clock, inspired by "The Clock" dropdown panel.

![status](https://img.shields.io/badge/macOS-14%2B-black) ![swift](https://img.shields.io/badge/Swift-6%20strict-orange)

## Features

- Menu bar label with live time of a chosen primary city (default: Sao Paulo),
  or "Local system"; configurable font size (11-22 pt), transparent or gradient
  background (3 presets + custom 2-color), additive components: HH:mm,
  HH:mm:ss, date (day / month+day / year+month+day) with order presets
  ISO `yyyy-MM-dd` (default), US `MM/dd/yyyy`, EU-BR `dd/MM/yyyy`, and Unix epoch.
- Dropdown panel (click the label): header with primary city, world clock rows
  with analog faces (Canvas, quarter numerals), live GMT offset (DST aware,
  supports :30/:45 zones), relative day vs the primary city (Today/Yesterday/
  Tomorrow), big digital time, optional 24h secondary, epoch.
- Copy: click a row to copy ISO 8601 with offset; right-click for epoch unix /
  ISO 8601 / HH:mm; transient "Copied" badge.
- Settings (gear icon in the panel footer): Cities tab (add from any IANA zone
  or Local system, rename, reorder, remove, pick the menubar city) and Display
  tab (density presets TLDR/Classic/Decorated as snapshots plus per-element
  checkboxes, hour cycle, date component/order, font size, background).
- English UI with pt-BR localization (String Catalog).

## Build and run

Requirements: Swift 6 toolchain (uses Xcode's via DEVELOPER_DIR when
CommandLineTools lacks Swift Testing macros).

```bash
Scripts/compile_and_run.sh          # kill, package (release), launch
Scripts/compile_and_run.sh --test   # also runs swift test first
Scripts/package_app.sh release      # build menuClock.app only
```

Always run the packaged app (not `swift run`): unbundled runs use a different
UserDefaults domain and do not show the menu bar item properly.

Debug hook: `MENUCLOCK_DEBUG_OPEN=1 ./menuClock.app/Contents/MacOS/menuClock`
opens the panel right after launch.

## Layout

- `Sources/menuClockCore/` pure logic: models, `ClockFormatter`, persistence
  (UserDefaults blob `menuClock.settings.v1`, lenient decode, corrupt-blob backup)
- `Sources/menuClock/` AppKit shell + SwiftUI views (`NSStatusItem` +
  `NSHostingView` label, `NSPopover` panel, settings `NSWindow`)
- `Tests/menuClockTests/` Swift Testing suite (55 tests, locale/timezone pinned)
- `Scripts/` packaging (ad-hoc signed, `LSUIElement`, `NSHighResolutionCapable`)

## Tests

```bash
DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer swift test
```
