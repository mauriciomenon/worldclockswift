# menuClock

macOS menu bar world clock, inspired by "The Clock" dropdown panel.

![status](https://img.shields.io/badge/macOS-14%2B-black) ![swift](https://img.shields.io/badge/Swift-6%20strict-orange) ![license](https://img.shields.io/badge/license-GPL--2.0-blue)

## Features

- Menu bar label with live time of a chosen primary city (default: Sao Paulo),
  or "Local system"; configurable font size (11-22 pt), transparent or gradient
  background (3 presets + custom 2-color), additive components: HH:mm,
  HH:mm:ss, date (day / month+day / year+month+day) with order presets
  ISO `yyyy-MM-dd` (default), US `MM/dd/yyyy`, EU-BR `dd/MM/yyyy`.
  Unix epoch is panel-only by design.
- Dropdown panel (click the label): header with primary city, world clock rows
  with analog faces (Canvas, quarter numerals), live GMT offset (DST aware,
  supports :30/:45 zones), relative day vs the primary city (Today/Yesterday/
  Tomorrow), big digital time, optional 24h secondary (hidden when the main
  time is already 24h), epoch.
- Add city: offline ranked search with curated exonyms in pt/en/es
  (Pequim/Beijing -> Asia/Shanghai, Londres -> Europe/London, Curitiba ->
  America/Sao_Paulo on Apple's pruned tzdata) plus optional online geocoding
  enrichment (Open-Meteo, keyless, silently degrades to offline on any
  failure). GMT offset shown on every suggestion and picker row.
- Copy: click a row to copy the configured format (ISO 8601 / epoch / HH:mm,
  choice in settings); right-click for the three formats; transient "Copied"
  badge.
- Manual DST toggle per city (+1h, user-owned).
- Settings (gear icon in the panel footer): Cities tab (add from any IANA zone
  or Local system, rename, reorder, restore defaults, sort by GMT, pick the
  menubar city) and Display tab (density presets TLDR/Classic/Decorated as
  snapshots plus per-element checkboxes, hour cycle, date component/order,
  font sizes, background).
- English UI with pt-BR and es-419 localization (String Catalog).

## Git remotes

Both remotes use SSH (no gh/glab CLIs on this machine; OAuth only as
fallback, VPN if SSH fails):

```bash
git remote add github git@github.com:mauriciomenon/worldclockswift.git
git remote add gitlab  git@gitlab.com:mauricio.menon/worldclockswift.git

git push github main --tags
git push gitlab  main --tags
```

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

Debug hooks: `MENUCLOCK_DEBUG_OPEN=1` opens the panel right after launch,
`MENUCLOCK_DEBUG_SETTINGS=1` opens the settings window.

## Layout

- `Sources/menuClockCore/` pure logic: models, `ClockFormatter`, `ZoneSearch`
  (offline exonym index), `OnlineZoneSearchService`, persistence
  (UserDefaults blob `menuClock.settings.v1`, lenient per-field decode,
  corrupt-blob backup)
- `Sources/menuClock/` AppKit shell + SwiftUI views (`NSStatusItem` +
  `NSHostingView` label, `NSPopover` panel, settings `NSWindow`)
- `Tests/menuClockTests/` Swift Testing suite (78 tests, locale/timezone pinned)
- `Scripts/` packaging (ad-hoc signed, `LSUIElement`, `NSHighResolutionCapable`)

## Tests

```bash
DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer swift test
```

## Credentials (standard, system Keychain)

No tokens are stored in the repo. GitLab API credentials live in the macOS
Keychain via the native git credential interface, so any tool or agent can
discover them without custom scripts:

```bash
printf "protocol=https\nhost=gitlab.com\nusername=mauricio.menon\n" \
  | git credential fill          # returns username + password (GitLab PAT)
```

- Git operations use SSH keys (git@github.com / git@gitlab.com).
- For GitLab API calls, use the password from `git credential fill` as the
  `PRIVATE-TOKEN` header.
- To rotate: gitlab.com > user settings > Personal access tokens (token
  `menuClock-local`, expires 2026-10-10).

## License

GPL-2.0 — see [LICENSE](LICENSE).
