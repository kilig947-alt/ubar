# BooBar Shell Parity Phase 6 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the compact and expanded island shell use one tested BooBar-style status snapshot for weather, token, live state, battery, and short activity summaries.

**Architecture:** Add a pure `IslandShellSnapshot` for shell formatting/counting, then pass it through `TopIslandBarView`, `IslandExpandedView`, and `IslandDashboardTabBar`. Keep SwiftUI views focused on layout while tests verify all display strings and panel fit.

**Tech Stack:** Swift 5, SwiftUI, Swift Testing, existing `AppSettings`, `IslandEvent`, `IslandEventStore`, `TopIslandBarView`, and `IslandDashboardTabs`.

---

## Scope And Assumptions

This plan implements `docs/superpowers/specs/2026-06-17-boobar-shell-parity-phase-6-design.md`.

It deliberately does not add real weather networking, real battery monitoring, account state, token purchasing, browser extensions, POP3 mail fetching, OCR, cloud sync, or natural-language file recovery. Shell values are local, deterministic, and testable.

The current worktree is broad and dirty from earlier parity phases. Do not revert unrelated changes or deleted starter files. Use unique DerivedData paths for all Xcode commands. Do not commit unless the user explicitly asks.

## File Structure

- Create `ubar/Island/IslandShellSnapshot.swift`: pure snapshot for weather/token/live/battery/activity segments.
- Modify `ubar/Island/TopIslandBarView.swift`: use `IslandShellSnapshot` instead of local weather/token formatting.
- Modify `ubar/Island/IslandDashboardTabs.swift`: pass shell snapshot into tab bar and render snapshot-driven battery/status plus activity strip.
- Modify `ubar/Island/IslandExpandedView.swift`: build shell snapshot once and pass it into the header.
- Modify `ubarTests/IslandDashboardSnapshotTests.swift`: add shell snapshot and layout tests.

---

### Task 1: Shell Snapshot

**Files:**
- Create: `ubar/Island/IslandShellSnapshot.swift`
- Modify: `ubarTests/IslandDashboardSnapshotTests.swift`

- [ ] **Step 1: Write failing shell snapshot tests**

Add these tests inside `struct IslandDashboardSnapshotTests` in `ubarTests/IslandDashboardSnapshotTests.swift`:

```swift
    @Test
    func shellSnapshotFormatsReferenceStatusValues() {
        let snapshot = IslandShellSnapshot(
            events: [],
            settings: AppSettings(
                islandAppearance: IslandAppearancePreferences(
                    textDisplayMode: .full,
                    tokenBalance: 37_736
                )
            ),
            weatherText: "☁ Hangzhou 30°C H65% W2",
            batteryPercent: 100,
            isLive: true
        )

        #expect(snapshot.weatherText == "☁ Hangzhou 30°C H65% W2")
        #expect(snapshot.compactWeatherText == "☁ 30°C H65% W2")
        #expect(snapshot.displayWeatherText == "☁ Hangzhou 30°C H65% W2")
        #expect(snapshot.tokenText == "37736 Token")
        #expect(snapshot.batteryText == "100%")
        #expect(snapshot.liveStatusText == "Live")
        #expect(snapshot.statusSegments.map(\.text) == ["5h 0 active", "7d 0 events"])
    }

    @Test
    func shellSnapshotUsesCompactWeatherWhenConfigured() {
        let snapshot = IslandShellSnapshot(
            events: [],
            settings: AppSettings(
                islandAppearance: IslandAppearancePreferences(textDisplayMode: .compact)
            ),
            weatherText: "☀ Shenzhen 26°C H92% W13"
        )

        #expect(snapshot.displayWeatherText == "☀ 26°C H92% W13")
    }

    @Test
    func shellSnapshotClampsBatteryAndFormatsPausedState() {
        let low = IslandShellSnapshot(events: [], settings: AppSettings(), batteryPercent: -40, isLive: false)
        let high = IslandShellSnapshot(events: [], settings: AppSettings(), batteryPercent: 140)

        #expect(low.batteryText == "0%")
        #expect(low.liveStatusText == "Paused")
        #expect(high.batteryText == "100%")
    }

    @Test
    func shellSnapshotBuildsActivitySegmentsFromLocalEvents() {
        let now = Date(timeIntervalSince1970: 1_781_568_000)
        let activeRecent = IslandEvent(
            source: .codex,
            kind: .task,
            title: "Running",
            summary: "",
            status: .pending,
            createdAt: now.addingTimeInterval(-60 * 60)
        )
        let resolvedRecent = IslandEvent(
            source: .mail,
            kind: .mail,
            title: "Done",
            summary: "",
            status: .completed,
            createdAt: now.addingTimeInterval(-2 * 60 * 60)
        )
        let activeOlderThanFiveHours = IslandEvent(
            source: .webMonitor,
            kind: .webChange,
            title: "Older active",
            summary: "",
            status: .pending,
            createdAt: now.addingTimeInterval(-6 * 60 * 60)
        )
        let olderThanSevenDays = IslandEvent(
            source: .downloadProgress,
            kind: .download,
            title: "Old",
            summary: "",
            status: .pending,
            createdAt: now.addingTimeInterval(-8 * 24 * 60 * 60)
        )

        let snapshot = IslandShellSnapshot(
            events: [activeRecent, resolvedRecent, activeOlderThanFiveHours, olderThanSevenDays],
            settings: AppSettings(),
            now: now
        )

        #expect(snapshot.statusSegments.map(\.text) == ["5h 1 active", "7d 3 events"])
    }
```

- [ ] **Step 2: Run the new tests and verify they fail**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-shell-parity-phase-6-task-1-red -only-testing:ubarTests/IslandDashboardSnapshotTests/shellSnapshotFormatsReferenceStatusValues -only-testing:ubarTests/IslandDashboardSnapshotTests/shellSnapshotUsesCompactWeatherWhenConfigured -only-testing:ubarTests/IslandDashboardSnapshotTests/shellSnapshotClampsBatteryAndFormatsPausedState -only-testing:ubarTests/IslandDashboardSnapshotTests/shellSnapshotBuildsActivitySegmentsFromLocalEvents
```

Expected: FAIL because `IslandShellSnapshot` does not exist.

- [ ] **Step 3: Add the pure shell snapshot**

Create `ubar/Island/IslandShellSnapshot.swift`:

```swift
import Foundation

struct IslandShellSnapshot: Equatable {
    let weatherText: String
    let compactWeatherText: String
    let displayWeatherText: String
    let tokenText: String
    let batteryText: String
    let liveStatusText: String
    let isLive: Bool
    let statusSegments: [ActivitySegment]

    init(
        events: [IslandEvent],
        settings: AppSettings,
        now: Date = .now,
        weatherText: String = "☁ Hangzhou 30°C H65% W2",
        batteryPercent: Int = 100,
        isLive: Bool = true
    ) {
        self.weatherText = weatherText
        compactWeatherText = Self.compactWeather(from: weatherText)
        switch settings.islandAppearance.textDisplayMode {
        case .compact:
            displayWeatherText = compactWeatherText
        case .full:
            displayWeatherText = weatherText
        }
        tokenText = "\(settings.islandAppearance.tokenBalance) Token"

        let clampedBattery = min(100, max(0, batteryPercent))
        batteryText = "\(clampedBattery)%"
        self.isLive = isLive
        liveStatusText = isLive ? "Live" : "Paused"
        statusSegments = Self.makeStatusSegments(events: events, now: now)
    }

    struct ActivitySegment: Identifiable, Equatable {
        let id: String
        let text: String
    }

    private static func compactWeather(from text: String) -> String {
        let parts = text.split(separator: " ", maxSplits: 2).map(String.init)
        guard parts.count == 3 else {
            return text
        }
        return "\(parts[0]) \(parts[2])"
    }

    private static func makeStatusSegments(events: [IslandEvent], now: Date) -> [ActivitySegment] {
        let fiveHoursAgo = now.addingTimeInterval(-5 * 60 * 60)
        let sevenDaysAgo = now.addingTimeInterval(-7 * 24 * 60 * 60)
        let recentActiveCount = events.filter { event in
            event.createdAt >= fiveHoursAgo && event.createdAt <= now && !event.status.isResolvedForShell
        }.count
        let recentEventCount = events.filter { event in
            event.createdAt >= sevenDaysAgo && event.createdAt <= now
        }.count

        return [
            ActivitySegment(id: "5h", text: "5h \(recentActiveCount) active"),
            ActivitySegment(id: "7d", text: "7d \(recentEventCount) events")
        ]
    }
}

private extension IslandEvent.Status {
    var isResolvedForShell: Bool {
        switch self {
        case .completed, .dismissed:
            true
        case .pending, .waitingForConfirmation:
            false
        }
    }
}
```

- [ ] **Step 4: Run shell snapshot tests and verify they pass**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-shell-parity-phase-6-task-1-green -only-testing:ubarTests/IslandDashboardSnapshotTests/shellSnapshotFormatsReferenceStatusValues -only-testing:ubarTests/IslandDashboardSnapshotTests/shellSnapshotUsesCompactWeatherWhenConfigured -only-testing:ubarTests/IslandDashboardSnapshotTests/shellSnapshotClampsBatteryAndFormatsPausedState -only-testing:ubarTests/IslandDashboardSnapshotTests/shellSnapshotBuildsActivitySegmentsFromLocalEvents
```

Expected: PASS.

---

### Task 2: Wire Compact And Expanded Shell Views

**Files:**
- Modify: `ubar/Island/TopIslandBarView.swift`
- Modify: `ubar/Island/IslandDashboardTabs.swift`
- Modify: `ubar/Island/IslandExpandedView.swift`
- Modify: `ubarTests/IslandDashboardSnapshotTests.swift`

- [ ] **Step 1: Add failing layout coverage for the activity strip**

Add this test inside `struct IslandDashboardSnapshotTests` in `ubarTests/IslandDashboardSnapshotTests.swift`:

```swift
    @Test
    func shellActivityStripFitsDefaultExpandedIslandContentWidth() {
        let availableContentWidth = IslandAppearancePreferences().maximumPanelWidth - 36

        #expect(IslandShellActivityStrip.layout.contentWidth <= availableContentWidth)
        #expect(
            IslandShellActivityStrip.layout.segmentWidth * 2
            + IslandShellActivityStrip.layout.segmentSpacing
            == IslandShellActivityStrip.layout.contentWidth
        )
    }
```

- [ ] **Step 2: Run the layout test and verify it fails**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-shell-parity-phase-6-task-2-red -only-testing:ubarTests/IslandDashboardSnapshotTests/shellActivityStripFitsDefaultExpandedIslandContentWidth
```

Expected: FAIL because `IslandShellActivityStrip` does not exist.

- [ ] **Step 3: Use shell snapshot in the compact island**

In `ubar/Island/TopIslandBarView.swift`, replace the `weatherLabel` text source with `shellSnapshot.displayWeatherText`, replace the token badge source with `shellSnapshot.tokenText`, and add:

```swift
    private var shellSnapshot: IslandShellSnapshot {
        IslandShellSnapshot(
            events: store.displayEvents(includeHistory: model.settings.showCompletedEventHistory),
            settings: model.settings
        )
    }
```

Remove the old `snapshot` and `weatherText` computed properties from this view.

- [ ] **Step 4: Add expanded shell activity strip and snapshot-driven tab bar**

In `ubar/Island/IslandDashboardTabs.swift`:

1. Change `IslandDashboardTabBar` to take `let shellSnapshot: IslandShellSnapshot`.
2. Replace the hard-coded `Text("100%")` with `Text(shellSnapshot.batteryText)`.
3. Add a tiny live indicator near the right side:

```swift
            Circle()
                .fill(shellSnapshot.isLive ? BooBarTheme.islandGreen : Color.white.opacity(0.28))
                .frame(width: 8, height: 8)
                .help(shellSnapshot.liveStatusText)
```

4. Add this view below `IslandDashboardTabBar`:

```swift
struct IslandShellActivityStrip: View {
    let snapshot: IslandShellSnapshot

    static let layout = Layout()

    struct Layout: Equatable {
        let segmentWidth: CGFloat = 282
        let segmentSpacing: CGFloat = 10

        var contentWidth: CGFloat {
            segmentWidth * 2 + segmentSpacing
        }
    }

    var body: some View {
        HStack(spacing: Self.layout.segmentSpacing) {
            ForEach(snapshot.statusSegments) { segment in
                Text(segment.text)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(0.82))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 12)
                    .frame(width: Self.layout.segmentWidth, height: 31, alignment: .leading)
                    .background(BooBarTheme.islandPanel, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.1), lineWidth: 1))
            }
        }
        .frame(width: Self.layout.contentWidth)
    }
}
```

- [ ] **Step 5: Pass shell snapshot from expanded view**

In `ubar/Island/IslandExpandedView.swift`, add:

```swift
    private var shellSnapshot: IslandShellSnapshot {
        IslandShellSnapshot(
            events: displayedEvents,
            settings: model.settings
        )
    }
```

Then update the header:

```swift
            IslandDashboardTabBar(
                selectedTab: $selectedTab,
                tabs: visibleTabs,
                shellSnapshot: shellSnapshot,
                onOpenSettings: { onOpenSettings?() }
            )

            IslandShellActivityStrip(snapshot: shellSnapshot)
```

Keep the existing divider below the activity strip.

- [ ] **Step 6: Run the layout test and targeted shell tests**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-shell-parity-phase-6-task-2-green -only-testing:ubarTests/IslandDashboardSnapshotTests/shellActivityStripFitsDefaultExpandedIslandContentWidth -only-testing:ubarTests/IslandDashboardSnapshotTests/shellSnapshotFormatsReferenceStatusValues -only-testing:ubarTests/IslandDashboardSnapshotTests/shellSnapshotBuildsActivitySegmentsFromLocalEvents
```

Expected: PASS.

---

### Task 3: Verification

**Files:**
- No production edits expected unless verification finds an issue.

- [ ] **Step 1: Run Phase 6 targeted tests**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-shell-parity-phase-6-targeted -only-testing:ubarTests/IslandDashboardSnapshotTests
```

Expected: PASS.

- [ ] **Step 2: Run non-UI test suite**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-shell-parity-phase-6-full -skip-testing:ubarUITests
```

Expected: PASS.

- [ ] **Step 3: Run app build**

Run:

```bash
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-shell-parity-phase-6-build CODE_SIGNING_ALLOWED=NO
```

Expected: `** BUILD SUCCEEDED **`.

- [ ] **Step 4: Inspect diff**

Run:

```bash
git diff -- ubarTests/IslandDashboardSnapshotTests.swift ubar/Island/IslandShellSnapshot.swift ubar/Island/TopIslandBarView.swift ubar/Island/IslandDashboardTabs.swift ubar/Island/IslandExpandedView.swift docs/superpowers/specs/2026-06-17-boobar-shell-parity-phase-6-design.md docs/superpowers/plans/2026-06-17-boobar-shell-parity-phase-6.md
```

Expected: diff contains only Phase 6 shell parity changes.
