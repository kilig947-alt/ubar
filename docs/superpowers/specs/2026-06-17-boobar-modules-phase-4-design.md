# BooBar Modules Phase 4 Design

## Purpose

Phase 1 added the BooBar-style island shell, Phase 2 made file cards visible, and Phase 3 replaced calendar/system placeholders with local snapshots. The next visible gap is that UBar's `Modules` tab still reuses the system statistics panel, while the BooBar reference shows developer-style module rows/cards for coding activity, GitHub, browser/download helpers, mail relay, and smart notes.

Phase 4 should turn the `Modules` tab into a real local module status panel. It should summarize existing local events and settings in a dense dark dashboard, without adding external integrations.

## Scope

This phase builds a local modules loop:

- The `Modules` tab renders a dedicated `IslandModulesPanel`, not `IslandSystemPanel`.
- The panel shows module cards for Codex activity, GitHub, Web monitor, Downloads, Mail, and Smart Notes.
- Each module card shows enabled/disabled state, recent event count, newest activity age, and up to two recent rows.
- Snapshot logic remains pure and testable without launching SwiftUI.
- Existing `AppSettings` and `IslandEvent` data are the only data sources.

This phase does not add a Chrome extension, POP3 relay, real GitHub network behavior beyond current sources, smart-note storage, account state, billing, token purchase, or external API calls. Those remain separate BooBar parity tracks.

## Current Starting Points

- `IslandDashboardTabs.visibleTabs` already exposes `.modules` when GitHub or terminal panels are enabled.
- `IslandExpandedView` currently routes `.modules` to `IslandSystemPanel`, so system stats and modules are visually identical.
- `DeveloperFeaturePreferences` already has BooBar-style toggles for mail relay, coding activity, Chrome enhancement, resource download, and smart notes.
- `IslandPanelPreferences` already has `showsGitHubCard` and `showsTerminalCard`.
- `IslandEvent` already captures Codex, GitHub, mail, web monitor, download progress, clipboard, file, and system events.

## User Experience

The modules tab should feel like a compact developer dashboard:

- Top area shows a short status strip: number of enabled modules, number with recent activity, and total recent events.
- Cards are arranged in a two-column grid that fits the existing expanded island width.
- Each card has an icon, title, enabled/disabled label, event count, newest age, and one or two recent rows.
- Disabled modules remain visible but muted when their setting is off.
- Modules with no recent events show "No recent activity" rather than disappearing.
- The panel should use the same dark, green-accented BooBar island styling as the other tabs.

No explanatory marketing copy should be added inside the panel. Labels should be concise and operational.

## Data Model

Add pure snapshot models under `ubar/Island/`:

- `IslandModulesSnapshot`
- `IslandModulesSnapshot.ModuleCard`
- `IslandModulesSnapshot.ActivityRow`
- `IslandModulesSnapshot.Summary`

Each module card should contain display-ready values:

- `id`: stable module id.
- `title`: visible module name.
- `systemImage`: SF Symbol name.
- `isEnabled`: setting-derived enabled state.
- `stateText`: `Enabled` or `Paused`.
- `eventCountText`: pluralized count.
- `ageText`: newest event age or `No activity`.
- `rows`: up to two newest matching events.

Module mapping:

- Codex Activity: enabled by `settings.developerFeatures.codingActivity || settings.showCodexStatus`, source `.codex`.
- GitHub: enabled by `settings.monitorGitHub || settings.islandPanels.showsGitHubCard`, source `.github`.
- Web Monitor: enabled by `settings.monitorWebPages || settings.developerFeatures.chromeEnhancement`, source `.webMonitor`.
- Downloads: enabled by `settings.watchDownloadProgress || settings.developerFeatures.resourceDownload`, source `.downloadProgress`.
- Mail Relay: enabled by `settings.monitorMail || settings.developerFeatures.mailRelay`, source `.mail`.
- Smart Notes: enabled by `settings.developerFeatures.smartNotes`, sources `.clipboard` and `.fileWatcher`.

Rows should sort newest first and preserve input order for equal timestamps.

## Architecture

Keep transformation and rendering separate:

- `IslandModulesSnapshot` filters and formats events.
- `IslandModulesPanel` renders only display-ready module cards.
- `IslandExpandedView` builds the snapshot from `displayedEvents` and `model.settings`, then passes it to the panel.
- `IslandDashboardTabs.visibleTabs` keeps using existing visibility rules for now, so no settings migration is required.

## Error Handling

There should be no throwing code in the modules view path. Missing events produce stable empty rows. Disabled modules stay renderable and muted. Unknown or future event sources are ignored by the phase-specific module mapping.

## Testing

Unit tests should cover:

- Module snapshot maps settings to enabled/paused state.
- Module snapshot groups events into the expected module cards.
- Module rows sort newest first and cap at two rows.
- Summary counts enabled modules, active modules, and recent events.
- Equal timestamp rows preserve input order.
- Modules panel layout fits the default expanded island width.

Build/test verification should use:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-modules-phase-4 -skip-testing:ubarUITests
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-modules-phase-4-build CODE_SIGNING_ALLOWED=NO
```

## Completion Criteria

Phase 4 is complete when the expanded island `Modules` tab no longer renders the system stats panel, module cards are produced by tested local snapshots, disabled/empty states remain stable, and the app builds and passes the non-UI test suite.
