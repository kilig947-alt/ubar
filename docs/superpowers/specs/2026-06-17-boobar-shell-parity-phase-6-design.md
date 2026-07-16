# BooBar Shell Parity Phase 6 Design

## Purpose

UBar now has local loops for file cards, island panels, modules, and smart notes, but the first impression still differs from BooBar. The reference puts several high-signal status values into the compact island and repeats the same product identity in the expanded shell: mascot, weather/location, token balance, live status, battery, and compact icon navigation.

Phase 6 should make the shell itself more BooBar-like by centralizing those top-level signals into a tested snapshot and rendering them consistently in the compact island and expanded dashboard header.

## Scope

This phase builds a local shell status loop:

- Add a pure `IslandShellSnapshot` that formats mascot identity, weather text, token text, live status, battery text, and feature counts.
- Use the shell snapshot in `TopIslandBarView` instead of duplicating formatting there.
- Replace the expanded dashboard tab bar's hard-coded `100%` battery text with snapshot-driven status.
- Add a compact activity strip under the expanded header that mirrors the reference's short “5h / 7d” status rows using local event counts and recency.
- Keep the expanded panel dense, dark, and scan-friendly without adding marketing copy.

This phase does not add real weather networking, real battery monitoring, account state, token purchases, cloud sync, browser extensions, POP3 mail fetching, OCR, or natural-language file recovery. Values remain local and deterministic until those systems have their own specs.

## Current Starting Points

- `IslandDashboardSnapshot` already formats `tokenText` and default weather text.
- `TopIslandBarView` renders mascot, weather, token badge, and green live dot, but it owns compact/full weather formatting.
- `IslandDashboardTabBar` renders mascot, icon tabs, hard-coded `100%`, battery icon, and settings.
- `IslandExpandedView` creates several per-panel snapshots but has no shared shell/header snapshot.
- `IslandDashboardSnapshotTests` already covers pure display logic and layout bounds.

## User Experience

The compact island should remain one line: mascot, weather/location, token badge, and live dot. The text should scale within the configured width and should not jump between refreshes.

The expanded island header should look like the same shell opened up:

- Left: mascot.
- Center: compact icon tabs.
- Right: battery text/icon and settings.
- Under the header: a slim two-segment activity strip that shows short range summaries, for example `5h 2 active / 7d 9 events`.

The activity strip is not a tutorial or explanation. It is operational status, formatted for quick scanning. Empty states should still look intentional, such as `5h 0 active` and `7d 0 events`.

## Data Model

Create `ubar/Island/IslandShellSnapshot.swift`:

- `IslandShellSnapshot`
- `IslandShellSnapshot.ActivitySegment`

Snapshot inputs:

- `events: [IslandEvent]`
- `settings: AppSettings`
- `now: Date`
- `weatherText: String`
- `batteryPercent: Int`
- `isLive: Bool`

Snapshot outputs:

- `weatherText`: full reference-style weather text.
- `compactWeatherText`: removes the leading `Hangzhou ` style location token when text display mode is compact.
- `tokenText`: uses `settings.islandAppearance.tokenBalance`.
- `batteryText`: clamps `batteryPercent` to `0...100` and formats as `100%`.
- `liveStatusText`: `Live` or `Paused`.
- `statusSegments`: exactly two segments, one for the last 5 hours and one for the last 7 days.

The 5-hour segment counts unresolved events. The 7-day segment counts all events created within the last seven days. Both preserve stable labels even when counts are zero.

## Architecture

Keep status formatting pure and view rendering thin:

- `IslandShellSnapshot` owns all shell display strings and count logic.
- `TopIslandBarView` builds one shell snapshot from model settings and displayed events.
- `IslandExpandedView` builds one shell snapshot and passes it into `IslandDashboardTabBar`.
- `IslandDashboardTabBar` renders tab controls plus snapshot status, while a new `IslandShellActivityStrip` renders the two-segment strip.

This keeps future real integrations simple: weather, battery, token, or account providers can feed raw values into the snapshot without rewriting the shell views.

## Error Handling

Snapshot construction should never throw. Invalid battery values are clamped. Future or missing dates should not produce negative ages. Missing weather input falls back to the current reference default.

## Testing

Unit tests should cover:

- Token, battery, live, full weather, and compact weather formatting.
- Battery clamping below `0` and above `100`.
- Five-hour active segment counts unresolved recent events only.
- Seven-day segment counts all recent events and excludes older events.
- Empty status segments remain stable at zero.
- The shell activity strip fits the default expanded island content width.

Build/test verification should use:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-shell-parity-phase-6 -skip-testing:ubarUITests
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-shell-parity-phase-6-build CODE_SIGNING_ALLOWED=NO
```

## Completion Criteria

Phase 6 is complete when compact and expanded island shell status come from `IslandShellSnapshot`, the expanded header no longer hard-codes battery/status text, the two-segment activity strip renders from local events, tests cover the formatting/counting behavior, and the app builds and passes the non-UI test suite.
