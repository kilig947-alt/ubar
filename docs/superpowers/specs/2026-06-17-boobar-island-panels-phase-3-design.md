# BooBar Island Panels Phase 3 Design

## Purpose

Phase 1 gave UBar the BooBar-style island shell, and Phase 2 made file cards visible and actionable. The next visible gap is that BooBar's expanded island shows richer calendar and system panels, while UBar still uses several hard-coded or placeholder values. Phase 3 should replace those placeholders with local, deterministic snapshots that make the existing calendar and system tabs feel alive without adding large external integrations.

## Scope

This phase builds the local island panel loop:

- Calendar panel shows today's event count and a short list of events for the selected day.
- The island header weather/location string is moved out of a hard-coded literal and into a snapshot model.
- System panel shows app-usage rows derived from recent local events.
- System panel shows network and storage rows from injectable local metrics instead of fixed numbers.
- Snapshot logic remains testable without launching SwiftUI.

This phase does not add a real weather provider, calendar account integration, activity-monitor permissions, billing, account state, POP3, Chrome extension bridging, or real token purchase. Those remain separate BooBar parity tracks.

## Current Starting Points

- `ubar/Island/IslandDashboardSnapshot.swift` already builds token text, task rows, a calendar month, and a hard-coded weather string.
- `ubar/Island/IslandCalendarPanel.swift` already renders a month card and selected-day card, but the selected-day card always shows `0` and "No schedule today".
- `ubar/Island/IslandSystemPanel.swift` already renders Most Used, Network, and Disk Space cards, but most values are static.
- `ubar/Island/IslandExpandedView.swift` already routes calendar and stats tabs.
- Existing events from `IslandEventStore` can serve as local stand-ins for tasks, app activity, web changes, mail codes, downloads, and GitHub/Codex activity.

## User Experience

The calendar tab should keep the current two-card BooBar-like layout. The left card remains the month grid. The right card now reflects the selected day:

- The green count badge shows the number of events on that day.
- When events exist, it lists up to three rows with source icon, title, status, and age.
- When there are no events, it keeps the existing empty state.
- The small weather/location pill uses a snapshot value rather than a view literal.

The system tab should keep the current three-card composition:

- Most Used lists up to three local sources/apps by recent event count.
- Network shows formatted download/upload speeds and a compact history bar.
- Disk Space shows storage used percent, used/available/total values, and app footprint text from a metrics snapshot.

The UI should remain dense, dark, and scan-friendly like the BooBar screenshots. No marketing copy or explanatory feature text should be added inside the panel.

## Data Model

Add pure snapshot models under `ubar/Island/`:

- `IslandPanelMetricsSnapshot`: storage totals, network speeds, network history, app footprint, and a capture date.
- `IslandPanelMetricsReading`: protocol for local metrics capture.
- `LocalIslandPanelMetricsReader`: default implementation using `FileManager`, `ProcessInfo`, and lightweight local fallbacks.

Extend `IslandDashboardSnapshot`:

- Calendar snapshot stores `selectedDayEventCount`, `selectedDayRows`, and `weatherText`.
- System snapshot stores `usageRows`, `network`, and `storage` display values.
- Display formatting lives in snapshots, not SwiftUI views.

The implementation may infer "app usage" from recent event source counts because real foreground app tracking is out of scope.

## Architecture

Keep collection at the edge and rendering pure:

- Metrics reader reads local filesystem/process values and returns raw numbers.
- Snapshot types transform raw numbers and events into display-ready text.
- SwiftUI panels render snapshot rows only.
- Tests inject synthetic metrics and dates to verify formatting and sorting.

`IslandExpandedView` should create one dashboard snapshot and pass the relevant pieces into the calendar and system panels. The stats and modules routes can share the same system snapshot for now, matching the current routing shape.

## Error Handling

If metrics collection fails or a value is unavailable, snapshots should fall back to stable zero/unknown display values rather than throwing from views. A missing storage total should produce `0% used` and `0 GB` style values. Network history should clamp invalid values to the `0...1` range.

## Testing

Unit tests should cover:

- Calendar selected-day counts and rows for events occurring on the current day.
- Calendar empty state remains explicit when no current-day events exist.
- Weather text is supplied by snapshot input, not hard-coded in the view.
- Usage rows group recent events by source, sort by count then recency, and cap at three rows.
- Network display formats bytes per second into KB/s or MB/s and clamps history samples.
- Storage display formats used, available, total, and percent values.
- Default expanded panel layout still fits the existing island width.

Build/test verification should use:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-island-panels-phase-3 -skip-testing:ubarUITests
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-island-panels-phase-3-build CODE_SIGNING_ALLOWED=NO
```

## Completion Criteria

Phase 3 is complete when the expanded island calendar and system tabs no longer depend on hard-coded counts, usage rows, network speeds, or storage values; their display text is produced by tested snapshots; and the app builds and passes the non-UI test suite.
