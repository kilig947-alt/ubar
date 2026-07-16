# BooBar Modules Phase 4 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the placeholder `Modules` route with a tested local BooBar-style module status panel.

**Architecture:** Add a pure `IslandModulesSnapshot` that maps local settings and events into display-ready module cards. Add a focused SwiftUI `IslandModulesPanel` to render those cards, and route `.modules` through it from `IslandExpandedView`.

**Tech Stack:** Swift 5, SwiftUI, Swift Testing, existing `AppSettings`, `IslandEvent`, `IslandDashboardTabs`, and `IslandExpandedView`.

---

## Scope And Assumptions

This plan implements `docs/superpowers/specs/2026-06-17-boobar-modules-phase-4-design.md`.

It deliberately does not add Chrome extension bridging, POP3 relay networking, real smart-note persistence, account state, billing, token purchase, or new external API calls. It uses only current local settings and island events.

The current worktree is broad and dirty from earlier phases. Do not revert unrelated changes or deleted starter files. Use unique DerivedData paths for all Xcode commands.

## File Structure

- Create `ubar/Island/IslandModulesSnapshot.swift`: pure module summary, module card, row formatting, and settings/event mapping.
- Create `ubar/Island/IslandModulesPanel.swift`: dense two-column BooBar-style modules UI.
- Modify `ubar/Island/IslandExpandedView.swift`: build `IslandModulesSnapshot` and route `.modules` to `IslandModulesPanel`.
- Modify `ubarTests/IslandDashboardSnapshotTests.swift`: add Phase 4 module snapshot and layout tests.

---

### Task 1: Module Snapshot

**Files:**
- Create: `ubar/Island/IslandModulesSnapshot.swift`
- Test: `ubarTests/IslandDashboardSnapshotTests.swift`

- [ ] **Step 1: Write failing module snapshot tests**

Add these tests inside `struct IslandDashboardSnapshotTests` in `ubarTests/IslandDashboardSnapshotTests.swift`.

```swift
    @Test
    func modulesSnapshotMapsSettingsToModuleStates() {
        var settings = AppSettings()
        settings.showCodexStatus = false
        settings.developerFeatures.codingActivity = false
        settings.monitorGitHub = true
        settings.islandPanels.showsGitHubCard = false
        settings.monitorWebPages = false
        settings.developerFeatures.chromeEnhancement = true
        settings.watchDownloadProgress = false
        settings.developerFeatures.resourceDownload = false
        settings.monitorMail = false
        settings.developerFeatures.mailRelay = false
        settings.developerFeatures.smartNotes = true

        let snapshot = IslandModulesSnapshot(events: [], settings: settings)

        #expect(snapshot.cards.map(\.title) == ["Codex Activity", "GitHub", "Web Monitor", "Downloads", "Mail Relay", "Smart Notes"])
        #expect(snapshot.card(.codexActivity)?.stateText == "Paused")
        #expect(snapshot.card(.github)?.stateText == "Enabled")
        #expect(snapshot.card(.webMonitor)?.stateText == "Enabled")
        #expect(snapshot.card(.downloads)?.stateText == "Paused")
        #expect(snapshot.card(.mailRelay)?.stateText == "Paused")
        #expect(snapshot.card(.smartNotes)?.stateText == "Enabled")
        #expect(snapshot.summary.enabledCountText == "3 enabled")
    }

    @Test
    func modulesSnapshotGroupsEventsAndSummarizesActivity() {
        let now = Date(timeIntervalSince1970: 1_781_568_000)
        let events = [
            IslandEvent(source: .codex, kind: .task, title: "Build release", summary: "Running.", createdAt: now.addingTimeInterval(-60)),
            IslandEvent(source: .codex, kind: .task, title: "Write tests", summary: "Queued.", createdAt: now.addingTimeInterval(-120)),
            IslandEvent(source: .github, kind: .github, title: "PR reviewed", summary: "Needs changes.", createdAt: now.addingTimeInterval(-240)),
            IslandEvent(source: .webMonitor, kind: .webChange, title: "Docs changed", summary: "Updated.", createdAt: now.addingTimeInterval(-360)),
            IslandEvent(source: .clipboard, kind: .clipboard, title: "JSON copied", summary: "Potential note.", createdAt: now.addingTimeInterval(-30))
        ]

        let snapshot = IslandModulesSnapshot(events: events, settings: AppSettings(), now: now)

        #expect(snapshot.summary.activeCountText == "4 active")
        #expect(snapshot.summary.eventCountText == "5 events")
        #expect(snapshot.card(.codexActivity)?.eventCountText == "2 events")
        #expect(snapshot.card(.codexActivity)?.ageText == "1m")
        #expect(snapshot.card(.codexActivity)?.rows.map(\.title) == ["Build release", "Write tests"])
        #expect(snapshot.card(.smartNotes)?.rows.map(\.title) == ["JSON copied"])
    }

    @Test
    func modulesSnapshotCapsRowsAndPreservesInputOrderForEqualTimestamps() {
        let now = Date(timeIntervalSince1970: 1_781_568_000)
        let first = IslandEvent(source: .codex, kind: .task, title: "First", summary: "", createdAt: now)
        let second = IslandEvent(source: .codex, kind: .task, title: "Second", summary: "", createdAt: now)
        let third = IslandEvent(source: .codex, kind: .task, title: "Third", summary: "", createdAt: now.addingTimeInterval(-1))

        let snapshot = IslandModulesSnapshot(events: [first, second, third], settings: AppSettings(), now: now)

        #expect(snapshot.card(.codexActivity)?.rows.map(\.title) == ["First", "Second"])
        #expect(snapshot.card(.codexActivity)?.eventCountText == "3 events")
    }
```

Add this helper inside the test file after the test struct:

```swift
private extension IslandModulesSnapshot {
    func card(_ id: IslandModulesSnapshot.ModuleID) -> IslandModulesSnapshot.ModuleCard? {
        cards.first { $0.id == id }
    }
}
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-modules-phase-4-task-1-red -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesSnapshotMapsSettingsToModuleStates -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesSnapshotGroupsEventsAndSummarizesActivity -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesSnapshotCapsRowsAndPreservesInputOrderForEqualTimestamps
```

Expected: FAIL because `IslandModulesSnapshot` does not exist.

- [ ] **Step 3: Create `IslandModulesSnapshot.swift`**

Create `ubar/Island/IslandModulesSnapshot.swift` with:

```swift
import Foundation

struct IslandModulesSnapshot: Equatable {
    let summary: Summary
    let cards: [ModuleCard]

    init(events: [IslandEvent], settings: AppSettings, now: Date = .now) {
        let moduleSpecs = ModuleSpec.all(settings: settings)
        cards = moduleSpecs.map { spec in
            ModuleCard(spec: spec, events: events, now: now)
        }
        summary = Summary(cards: cards)
    }

    enum ModuleID: String, CaseIterable {
        case codexActivity
        case github
        case webMonitor
        case downloads
        case mailRelay
        case smartNotes
    }

    struct Summary: Equatable {
        let enabledCountText: String
        let activeCountText: String
        let eventCountText: String

        init(cards: [ModuleCard]) {
            let enabled = cards.filter(\.isEnabled).count
            let active = cards.filter { !$0.rows.isEmpty }.count
            let events = cards.reduce(0) { $0 + $1.eventCount }
            enabledCountText = "\(enabled) enabled"
            activeCountText = "\(active) active"
            eventCountText = "\(events) \(events == 1 ? "event" : "events")"
        }
    }

    struct ModuleCard: Identifiable, Equatable {
        let id: ModuleID
        let title: String
        let subtitle: String
        let systemImage: String
        let isEnabled: Bool
        let stateText: String
        let eventCount: Int
        let eventCountText: String
        let ageText: String
        let rows: [ActivityRow]

        fileprivate init(spec: ModuleSpec, events: [IslandEvent], now: Date) {
            let matchingEvents = events
                .enumerated()
                .filter { spec.sources.contains($0.element.source) }
                .sorted { lhs, rhs in
                    if lhs.element.createdAt == rhs.element.createdAt {
                        return lhs.offset < rhs.offset
                    }
                    return lhs.element.createdAt > rhs.element.createdAt
                }
                .map(\.element)

            id = spec.id
            title = spec.title
            subtitle = spec.subtitle
            systemImage = spec.systemImage
            isEnabled = spec.isEnabled
            stateText = spec.isEnabled ? "Enabled" : "Paused"
            eventCount = matchingEvents.count
            eventCountText = "\(matchingEvents.count) \(matchingEvents.count == 1 ? "event" : "events")"
            ageText = matchingEvents.first.map { IslandDashboardSnapshot.relativeAgeText(from: $0.createdAt, to: now) } ?? "No activity"
            rows = matchingEvents.prefix(2).map { ActivityRow(event: $0, now: now) }
        }
    }

    struct ActivityRow: Identifiable, Equatable {
        let id: UUID
        let iconName: String
        let title: String
        let detailText: String
        let ageText: String

        init(event: IslandEvent, now: Date) {
            id = event.id
            iconName = event.kind.symbolName
            title = event.title
            detailText = event.summary
            ageText = IslandDashboardSnapshot.relativeAgeText(from: event.createdAt, to: now)
        }
    }
}

private struct ModuleSpec {
    let id: IslandModulesSnapshot.ModuleID
    let title: String
    let subtitle: String
    let systemImage: String
    let isEnabled: Bool
    let sources: Set<IslandEvent.Source>

    static func all(settings: AppSettings) -> [ModuleSpec] {
        [
            ModuleSpec(
                id: .codexActivity,
                title: "Codex Activity",
                subtitle: "Local coding sessions",
                systemImage: "terminal.fill",
                isEnabled: settings.developerFeatures.codingActivity || settings.showCodexStatus,
                sources: [.codex]
            ),
            ModuleSpec(
                id: .github,
                title: "GitHub",
                subtitle: "Repository activity",
                systemImage: "chevron.left.forwardslash.chevron.right",
                isEnabled: settings.monitorGitHub || settings.islandPanels.showsGitHubCard,
                sources: [.github]
            ),
            ModuleSpec(
                id: .webMonitor,
                title: "Web Monitor",
                subtitle: "Page changes",
                systemImage: "globe",
                isEnabled: settings.monitorWebPages || settings.developerFeatures.chromeEnhancement,
                sources: [.webMonitor]
            ),
            ModuleSpec(
                id: .downloads,
                title: "Downloads",
                subtitle: "Resource progress",
                systemImage: "arrow.down.circle",
                isEnabled: settings.watchDownloadProgress || settings.developerFeatures.resourceDownload,
                sources: [.downloadProgress]
            ),
            ModuleSpec(
                id: .mailRelay,
                title: "Mail Relay",
                subtitle: "Codes and messages",
                systemImage: "envelope.badge",
                isEnabled: settings.monitorMail || settings.developerFeatures.mailRelay,
                sources: [.mail]
            ),
            ModuleSpec(
                id: .smartNotes,
                title: "Smart Notes",
                subtitle: "Clipboard and files",
                systemImage: "note.text.badge.plus",
                isEnabled: settings.developerFeatures.smartNotes,
                sources: [.clipboard, .fileWatcher]
            )
        ]
    }
}
```

- [ ] **Step 4: Run tests and verify pass**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-modules-phase-4-task-1-green -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesSnapshotMapsSettingsToModuleStates -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesSnapshotGroupsEventsAndSummarizesActivity -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesSnapshotCapsRowsAndPreservesInputOrderForEqualTimestamps
```

Expected: `TEST SUCCEEDED`.

---

### Task 2: Modules Panel Rendering

**Files:**
- Create: `ubar/Island/IslandModulesPanel.swift`
- Test: `ubarTests/IslandDashboardSnapshotTests.swift`

- [ ] **Step 1: Write failing layout test**

Add this test inside `struct IslandDashboardSnapshotTests`.

```swift
    @Test
    func modulesPanelLayoutFitsDefaultExpandedIslandContentWidth() {
        let availableContentWidth = IslandAppearancePreferences().maximumPanelWidth - 36

        #expect(IslandModulesPanel.layout.contentWidth <= availableContentWidth)
        #expect(IslandModulesPanel.layout.cardWidth * 2 + IslandModulesPanel.layout.columnSpacing == IslandModulesPanel.layout.contentWidth)
    }
```

- [ ] **Step 2: Run test and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-modules-phase-4-task-2-red -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesPanelLayoutFitsDefaultExpandedIslandContentWidth
```

Expected: FAIL because `IslandModulesPanel` does not exist.

- [ ] **Step 3: Create `IslandModulesPanel.swift`**

Create `ubar/Island/IslandModulesPanel.swift` with:

```swift
import SwiftUI

struct IslandModulesPanel: View {
    let snapshot: IslandModulesSnapshot

    static let layout = Layout()

    struct Layout: Equatable {
        let columnSpacing: CGFloat = 10
        let cardWidth: CGFloat = 277
        let rowSpacing: CGFloat = 10

        var contentWidth: CGFloat {
            cardWidth * 2 + columnSpacing
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            summaryStrip

            LazyVGrid(
                columns: [
                    GridItem(.fixed(Self.layout.cardWidth), spacing: Self.layout.columnSpacing),
                    GridItem(.fixed(Self.layout.cardWidth), spacing: Self.layout.columnSpacing)
                ],
                alignment: .leading,
                spacing: Self.layout.rowSpacing
            ) {
                ForEach(snapshot.cards) { card in
                    moduleCard(card)
                }
            }
        }
    }

    private var summaryStrip: some View {
        HStack(spacing: 10) {
            summaryPill(snapshot.summary.enabledCountText)
            summaryPill(snapshot.summary.activeCountText)
            summaryPill(snapshot.summary.eventCountText)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(BooBarTheme.islandCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private func summaryPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundStyle(BooBarTheme.islandGreen)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(BooBarTheme.islandGreen.opacity(0.12), in: Capsule())
    }

    private func moduleCard(_ card: IslandModulesSnapshot.ModuleCard) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                Image(systemName: card.systemImage)
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(card.isEnabled ? BooBarTheme.islandGreen : .white.opacity(0.42))
                    .frame(width: 32, height: 32)
                    .background((card.isEnabled ? BooBarTheme.islandGreen : Color.white).opacity(0.13), in: RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 2) {
                    Text(card.title)
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(card.subtitle)
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.52))
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                Text(card.stateText)
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .foregroundStyle(card.isEnabled ? BooBarTheme.islandGreen : .white.opacity(0.45))
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                Text(card.eventCountText)
                    .foregroundStyle(BooBarTheme.islandGreen)
                Text(card.ageText)
                    .foregroundStyle(.white.opacity(0.56))
            }
            .font(.system(size: 10, weight: .heavy, design: .rounded))

            if card.rows.isEmpty {
                Text("No recent activity")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.42))
                    .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
            } else {
                VStack(spacing: 6) {
                    ForEach(card.rows) { row in
                        activityRow(row)
                    }
                }
            }
        }
        .padding(10)
        .frame(width: Self.layout.cardWidth, minHeight: 132, alignment: .topLeading)
        .background(BooBarTheme.islandPanel, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(card.isEnabled ? BooBarTheme.islandGreen.opacity(0.42) : BooBarTheme.islandStroke, lineWidth: 1))
        .opacity(card.isEnabled ? 1 : 0.66)
    }

    private func activityRow(_ row: IslandModulesSnapshot.ActivityRow) -> some View {
        HStack(spacing: 7) {
            Image(systemName: row.iconName)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: 20, height: 20)
                .background(BooBarTheme.islandGreen, in: RoundedRectangle(cornerRadius: 5))

            VStack(alignment: .leading, spacing: 1) {
                Text(row.title)
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(row.detailText)
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Text(row.ageText)
                .font(.system(size: 9, weight: .heavy, design: .rounded))
                .foregroundStyle(.white.opacity(0.42))
                .lineLimit(1)
        }
    }
}
```

- [ ] **Step 4: Run layout test and snapshot tests**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-modules-phase-4-task-2-green -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesPanelLayoutFitsDefaultExpandedIslandContentWidth -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesSnapshotMapsSettingsToModuleStates -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesSnapshotGroupsEventsAndSummarizesActivity -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesSnapshotCapsRowsAndPreservesInputOrderForEqualTimestamps
```

Expected: `TEST SUCCEEDED`.

---

### Task 3: Expanded View Routing

**Files:**
- Modify: `ubar/Island/IslandExpandedView.swift`
- Test: `ubarTests/IslandDashboardSnapshotTests.swift`

- [ ] **Step 1: Write failing routing support test**

Add this test inside `struct IslandDashboardSnapshotTests`.

```swift
    @Test
    func modulesTabIsVisibleWhenModulePanelSettingsAreEnabled() {
        var settings = AppSettings()
        settings.islandPanels.showsGitHubCard = false
        settings.islandPanels.showsTerminalCard = false

        #expect(!IslandDashboardTab.visibleTabs(for: settings).contains(.modules))

        settings.islandPanels.showsTerminalCard = true
        #expect(IslandDashboardTab.visibleTabs(for: settings).contains(.modules))
    }
```

This test protects the existing route visibility contract while replacing the rendered panel.

- [ ] **Step 2: Run test before changing routing**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-modules-phase-4-task-3-baseline -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesTabIsVisibleWhenModulePanelSettingsAreEnabled
```

Expected: `TEST SUCCEEDED`. This is a characterization test for current visibility behavior.

- [ ] **Step 3: Route modules to the new panel**

In `ubar/Island/IslandExpandedView.swift`, add:

```swift
    private var modulesSnapshot: IslandModulesSnapshot {
        IslandModulesSnapshot(events: displayedEvents, settings: model.settings)
    }
```

Then replace the `.modules` case:

```swift
                case .modules:
                    IslandModulesPanel(snapshot: modulesSnapshot)
```

Leave `.stats` routed to `IslandSystemPanel(snapshot: systemSnapshot)`.

- [ ] **Step 4: Run routing and module tests**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-modules-phase-4-task-3-green -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesTabIsVisibleWhenModulePanelSettingsAreEnabled -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesPanelLayoutFitsDefaultExpandedIslandContentWidth -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesSnapshotMapsSettingsToModuleStates -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesSnapshotGroupsEventsAndSummarizesActivity -only-testing:ubarTests/IslandDashboardSnapshotTests/modulesSnapshotCapsRowsAndPreservesInputOrderForEqualTimestamps
```

Expected: `TEST SUCCEEDED`.

---

## Final Verification

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-modules-phase-4-final-tests -skip-testing:ubarUITests
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-modules-phase-4-final-build CODE_SIGNING_ALLOWED=NO
```

Expected: both commands succeed.

## Final Review Prompt

After all tasks pass, dispatch a final reviewer with:

```text
Review the BooBar Modules Phase 4 implementation against docs/superpowers/specs/2026-06-17-boobar-modules-phase-4-design.md and docs/superpowers/plans/2026-06-17-boobar-modules-phase-4.md. Focus on modules snapshot correctness, enabled/disabled settings mapping, event grouping/sorting, SwiftUI layout fit, routing from IslandExpandedView, and test coverage. Report Critical/Important/Minor issues with file paths and line numbers. Do not modify files.
```

## Self-Review Checklist

- The plan implements every requirement from the spec.
- No Chrome extension, POP3 relay, smart-note storage, billing, account, or external API behavior is included.
- Snapshot formatting lives outside SwiftUI.
- `Modules` tab no longer routes to `IslandSystemPanel`.
- Tests cover settings mapping, event grouping, row cap, stable ordering, layout width, and route visibility.
- No TBD/TODO/implement-later placeholders are present.
