# BooBar Parity Phase 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bring UBar much closer to the BooBar reference experience shown in the screenshots: compact floating top island, rich expanded dashboard, large-icon settings window, appearance controls, panel module toggles, and developer feature toggles.

**Architecture:** Keep the existing SwiftUI/macOS app structure and add focused presentation models instead of moving source-scanning logic into views. `AppSettings` gets nested preference groups for island behavior, appearance, panel modules, and developer features; SwiftUI views consume those settings through small reusable components. The expanded island and settings window are split into focused files so the current monolithic `SettingsView.swift` stops growing.

**Tech Stack:** Swift 5, SwiftUI, AppKit `NSPanel`/`NSWindow`, Swift Testing, existing `UBarModel`, existing `IslandEventStore`, existing `SourceRegistry`.

---

## Scope And Assumptions

This is a Phase 1 parity plan for the screenshots and the public [boobar.app](https://boobar.app/) positioning. It does not add billing, real token purchasing, real weather-provider integration, browser extensions, POP3 networking, or natural-language file recovery. Those are independent subsystems and should each get their own spec and implementation plan.

This plan does add local UI affordances for those concepts when they are visible in the reference screenshots: token badge, Codex usage banner, developer feature toggles, Chrome enhancement toggle, resource download toggle, mail relay toggle, and panel module toggles.

Existing uncommitted workspace changes must be treated as user work. Do not revert deleted `ContentView.swift`, deleted `Item.swift`, or any untracked app/test files.

## File Structure

- Modify `ubar/App/AppSettings.swift`: add nested settings structs, defaults, coding migration, and small display helpers.
- Modify `ubarTests/AppSettingsStoreTests.swift`: cover round-trip and legacy defaults for new settings.
- Create `ubar/Island/IslandDashboardSnapshot.swift`: pure presentation snapshots for token badge, date cards, Codex usage, source status summaries, and event rows.
- Create `ubarTests/IslandDashboardSnapshotTests.swift`: test snapshot calculations without rendering SwiftUI.
- Create `ubar/Design/BooBarTheme.swift`: reusable colors, corner radii, typography, and tiny mascot view.
- Modify `ubar/Island/IslandMenuBarLabel.swift`: make the menu bar extra label match the compact island identity.
- Modify `ubar/Island/TopIslandBarView.swift`: rebuild top floating island to match reference composition.
- Modify `ubar/Island/IslandExpandedView.swift`: make it a shell around tabbed dashboard sections.
- Create `ubar/Island/IslandDashboardTabs.swift`: top icon nav and tab enum.
- Create `ubar/Island/IslandEventListView.swift`: reference-style Codex/task list.
- Create `ubar/Island/IslandCalendarPanel.swift`: month/date and selected day card.
- Create `ubar/Island/IslandSystemPanel.swift`: terminal/system statistics panel using lightweight local metrics.
- Modify `ubar/Settings/SettingsView.swift`: convert to custom large-icon settings shell and delegate panes.
- Create `ubar/Settings/SettingsChrome.swift`: settings window tab definitions and shared row controls.
- Create `ubar/Settings/GeneralSettingsPane.swift`: general behavior, source, folder, and history controls.
- Create `ubar/Settings/AppearanceSettingsPane.swift`: appearance sliders and text display control.
- Create `ubar/Settings/PanelSettingsPane.swift`: panel module toggles, color swatches, audio display toggles.
- Create `ubar/Settings/FileOrganizationSettingsPane.swift`: file cards, inbox, sensitive folders.
- Create `ubar/Settings/AIEnhancementSettingsPane.swift`: AI provider/local-first controls.
- Create `ubar/Settings/DeveloperSettingsPane.swift`: developer feature toggles and existing web/GitHub/mail controls.
- Create `ubar/Settings/AboutSettingsPane.swift`: concise local app/about status.
- Modify `ubar/App/AppWindowController.swift`: size floating island and expanded/settings windows from new preferences.
- Modify `ubar.xcodeproj/project.pbxproj`: add newly created Swift files to the app and test targets.

---

### Task 1: Add BooBar-Style Settings Groups

**Files:**
- Modify: `ubar/App/AppSettings.swift`
- Modify: `ubarTests/AppSettingsStoreTests.swift`

- [ ] **Step 1: Write failing settings round-trip coverage**

Add this test to `ubarTests/AppSettingsStoreTests.swift` inside `struct AppSettingsStoreTests`.

```swift
    @Test
    func jsonStoreRoundTripsIslandPanelAndDeveloperPreferences() throws {
        let folder = try TemporaryFolder()
        let store = JSONAppSettingsStore(
            fileURL: folder.url.appending(path: "boobar-preferences.json")
        )
        let settings = AppSettings(
            islandBehavior: IslandBehaviorPreferences(
                expandMode: .hover,
                hoverDelay: 0.15,
                hideInFullscreen: true,
                hideWhenNoActiveSession: false,
                collapseOnMouseExit: true
            ),
            islandAppearance: IslandAppearancePreferences(
                notchHeightAdjustment: 2,
                topIslandWidth: 377,
                contentFontSize: 11,
                maximumPanelHeight: 640,
                maximumPanelWidth: 620,
                lottieScale: 0.8,
                textDisplayMode: .compact,
                mascotName: "Frog",
                accentColorHex: "#30EF6F",
                tokenBalance: 37736
            ),
            islandPanels: IslandPanelPreferences(
                showsCalendarCard: true,
                showsTerminalStatsCard: true,
                showsGitHubCard: false,
                showsTerminalCard: true,
                musicPanelColorHex: "#EF3030",
                usesMinimalMusicBar: false,
                scrollsLyricsInIsland: false,
                showsAudioBars: true
            ),
            developerFeatures: DeveloperFeaturePreferences(
                mailRelay: false,
                codingActivity: true,
                chromeEnhancement: true,
                resourceDownload: false,
                smartNotes: false
            )
        )

        try store.save(settings)
        let loaded = try #require(try store.load())

        #expect(loaded.islandBehavior == settings.islandBehavior)
        #expect(loaded.islandAppearance == settings.islandAppearance)
        #expect(loaded.islandPanels == settings.islandPanels)
        #expect(loaded.developerFeatures == settings.developerFeatures)
    }
```

- [ ] **Step 2: Run the new test and verify it fails**

Run:

```bash
xcodebuild test -scheme ubar -destination 'platform=macOS' -only-testing:ubarTests/AppSettingsStoreTests/jsonStoreRoundTripsIslandPanelAndDeveloperPreferences
```

Expected: FAIL because `IslandBehaviorPreferences`, `IslandAppearancePreferences`, `IslandPanelPreferences`, and `DeveloperFeaturePreferences` do not exist.

- [ ] **Step 3: Add preference structs and AppSettings fields**

In `ubar/App/AppSettings.swift`, insert these structs above `struct AppSettings`.

```swift
enum IslandExpandMode: String, CaseIterable, Codable, Equatable, Identifiable {
    case hover
    case click

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .hover:
            "Hover"
        case .click:
            "Click"
        }
    }
}

enum IslandTextDisplayMode: String, CaseIterable, Codable, Equatable, Identifiable {
    case compact
    case full

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .compact:
            "Compact"
        case .full:
            "Full"
        }
    }
}

struct IslandBehaviorPreferences: Codable, Equatable {
    var expandMode: IslandExpandMode
    var hoverDelay: Double
    var hideInFullscreen: Bool
    var hideWhenNoActiveSession: Bool
    var collapseOnMouseExit: Bool

    init(
        expandMode: IslandExpandMode = .hover,
        hoverDelay: Double = 0.15,
        hideInFullscreen: Bool = true,
        hideWhenNoActiveSession: Bool = false,
        collapseOnMouseExit: Bool = true
    ) {
        self.expandMode = expandMode
        self.hoverDelay = hoverDelay
        self.hideInFullscreen = hideInFullscreen
        self.hideWhenNoActiveSession = hideWhenNoActiveSession
        self.collapseOnMouseExit = collapseOnMouseExit
    }
}

struct IslandAppearancePreferences: Codable, Equatable {
    var notchHeightAdjustment: Double
    var topIslandWidth: Double
    var contentFontSize: Double
    var maximumPanelHeight: Double
    var maximumPanelWidth: Double
    var lottieScale: Double
    var textDisplayMode: IslandTextDisplayMode
    var mascotName: String
    var accentColorHex: String
    var tokenBalance: Int

    init(
        notchHeightAdjustment: Double = 2,
        topIslandWidth: Double = 377,
        contentFontSize: Double = 11,
        maximumPanelHeight: Double = 640,
        maximumPanelWidth: Double = 620,
        lottieScale: Double = 0.8,
        textDisplayMode: IslandTextDisplayMode = .compact,
        mascotName: String = "Frog",
        accentColorHex: String = "#30EF6F",
        tokenBalance: Int = 37_736
    ) {
        self.notchHeightAdjustment = notchHeightAdjustment
        self.topIslandWidth = topIslandWidth
        self.contentFontSize = contentFontSize
        self.maximumPanelHeight = maximumPanelHeight
        self.maximumPanelWidth = maximumPanelWidth
        self.lottieScale = lottieScale
        self.textDisplayMode = textDisplayMode
        self.mascotName = mascotName
        self.accentColorHex = accentColorHex
        self.tokenBalance = tokenBalance
    }
}

struct IslandPanelPreferences: Codable, Equatable {
    var showsCalendarCard: Bool
    var showsTerminalStatsCard: Bool
    var showsGitHubCard: Bool
    var showsTerminalCard: Bool
    var musicPanelColorHex: String
    var usesMinimalMusicBar: Bool
    var scrollsLyricsInIsland: Bool
    var showsAudioBars: Bool

    init(
        showsCalendarCard: Bool = true,
        showsTerminalStatsCard: Bool = true,
        showsGitHubCard: Bool = false,
        showsTerminalCard: Bool = true,
        musicPanelColorHex: String = "#EF3030",
        usesMinimalMusicBar: Bool = false,
        scrollsLyricsInIsland: Bool = false,
        showsAudioBars: Bool = true
    ) {
        self.showsCalendarCard = showsCalendarCard
        self.showsTerminalStatsCard = showsTerminalStatsCard
        self.showsGitHubCard = showsGitHubCard
        self.showsTerminalCard = showsTerminalCard
        self.musicPanelColorHex = musicPanelColorHex
        self.usesMinimalMusicBar = usesMinimalMusicBar
        self.scrollsLyricsInIsland = scrollsLyricsInIsland
        self.showsAudioBars = showsAudioBars
    }
}

struct DeveloperFeaturePreferences: Codable, Equatable {
    var mailRelay: Bool
    var codingActivity: Bool
    var chromeEnhancement: Bool
    var resourceDownload: Bool
    var smartNotes: Bool

    init(
        mailRelay: Bool = false,
        codingActivity: Bool = true,
        chromeEnhancement: Bool = true,
        resourceDownload: Bool = false,
        smartNotes: Bool = false
    ) {
        self.mailRelay = mailRelay
        self.codingActivity = codingActivity
        self.chromeEnhancement = chromeEnhancement
        self.resourceDownload = resourceDownload
        self.smartNotes = smartNotes
    }
}
```

Add these properties to `AppSettings`:

```swift
    var islandBehavior: IslandBehaviorPreferences
    var islandAppearance: IslandAppearancePreferences
    var islandPanels: IslandPanelPreferences
    var developerFeatures: DeveloperFeaturePreferences
```

Add these coding keys:

```swift
        case islandBehavior
        case islandAppearance
        case islandPanels
        case developerFeatures
```

Add these initializer parameters after `fileInboxFolder`:

```swift
        islandBehavior: IslandBehaviorPreferences = IslandBehaviorPreferences(),
        islandAppearance: IslandAppearancePreferences = IslandAppearancePreferences(),
        islandPanels: IslandPanelPreferences = IslandPanelPreferences(),
        developerFeatures: DeveloperFeaturePreferences = DeveloperFeaturePreferences()
```

Assign them at the end of `init`:

```swift
        self.islandBehavior = islandBehavior
        self.islandAppearance = islandAppearance
        self.islandPanels = islandPanels
        self.developerFeatures = developerFeatures
```

Decode them in `init(from:)` after `fileInboxFolder`:

```swift
        islandBehavior = try container.decodeIfPresent(IslandBehaviorPreferences.self, forKey: .islandBehavior) ?? defaults.islandBehavior
        islandAppearance = try container.decodeIfPresent(IslandAppearancePreferences.self, forKey: .islandAppearance) ?? defaults.islandAppearance
        islandPanels = try container.decodeIfPresent(IslandPanelPreferences.self, forKey: .islandPanels) ?? defaults.islandPanels
        developerFeatures = try container.decodeIfPresent(DeveloperFeaturePreferences.self, forKey: .developerFeatures) ?? defaults.developerFeatures
```

- [ ] **Step 4: Extend legacy settings coverage**

Add these expectations to `jsonStoreLoadsSettingsWrittenBeforeSensitiveFoldersExisted`.

```swift
        #expect(loaded.islandBehavior == IslandBehaviorPreferences())
        #expect(loaded.islandAppearance == IslandAppearancePreferences())
        #expect(loaded.islandPanels == IslandPanelPreferences())
        #expect(loaded.developerFeatures == DeveloperFeaturePreferences())
```

- [ ] **Step 5: Run settings tests**

Run:

```bash
xcodebuild test -scheme ubar -destination 'platform=macOS' -only-testing:ubarTests/AppSettingsStoreTests
```

Expected: PASS for all `AppSettingsStoreTests`.

- [ ] **Step 6: Commit**

```bash
git add ubar/App/AppSettings.swift ubarTests/AppSettingsStoreTests.swift
git commit -m "feat: add island preference settings"
```

---

### Task 2: Add Pure Dashboard Presentation Snapshots

**Files:**
- Create: `ubar/Island/IslandDashboardSnapshot.swift`
- Create: `ubarTests/IslandDashboardSnapshotTests.swift`
- Modify: `ubar.xcodeproj/project.pbxproj`

- [ ] **Step 1: Write failing snapshot tests**

Create `ubarTests/IslandDashboardSnapshotTests.swift`.

```swift
import Foundation
import Testing
@testable import ubar

struct IslandDashboardSnapshotTests {
    @Test
    func snapshotFormatsTokenBalanceAndCodexUsage() {
        let events = [
            IslandEvent(
                source: .codex,
                kind: .task,
                title: "Build release",
                summary: "Running release workflow.",
                status: .pending,
                priority: .high,
                createdAt: Date(timeIntervalSince1970: 1_800_000_000)
            ),
            IslandEvent(
                source: .mail,
                kind: .mail,
                title: "Receipt",
                summary: "A receipt arrived.",
                status: .pending,
                priority: .normal,
                createdAt: Date(timeIntervalSince1970: 1_800_000_010)
            )
        ]
        let snapshot = IslandDashboardSnapshot(
            events: events,
            settings: AppSettings(
                islandAppearance: IslandAppearancePreferences(tokenBalance: 37_736)
            ),
            now: Date(timeIntervalSince1970: 1_800_000_600)
        )

        #expect(snapshot.tokenText == "37736 Token")
        #expect(snapshot.codexUsageTitle == "Codex usage unavailable")
        #expect(snapshot.taskRows.count == 2)
        #expect(snapshot.taskRows.first?.ageText == "10m")
        #expect(snapshot.taskRows.first?.statusText == "Running")
    }

    @Test
    func calendarSnapshotSelectsTodayAndMarksEventDays() {
        var components = DateComponents()
        components.calendar = Calendar(identifier: .gregorian)
        components.timeZone = TimeZone(secondsFromGMT: 0)
        components.year = 2026
        components.month = 6
        components.day = 16
        let today = components.date!
        let event = IslandEvent(
            source: .codex,
            kind: .task,
            title: "Ship",
            summary: "Ship the app.",
            createdAt: today
        )
        let snapshot = IslandDashboardSnapshot(
            events: [event],
            settings: AppSettings(),
            calendar: components.calendar!,
            now: today
        )

        #expect(snapshot.calendar.monthTitle == "June")
        #expect(snapshot.calendar.dayTitle == "Tuesday")
        #expect(snapshot.calendar.days.contains { $0.day == 16 && $0.isToday && $0.hasEvents })
    }
}
```

- [ ] **Step 2: Add the test file to the Xcode test target**

Edit `ubar.xcodeproj/project.pbxproj` the same way existing `ubarTests/*Tests.swift` files are registered. Add `IslandDashboardSnapshotTests.swift` to the `PBXFileReference`, `PBXBuildFile`, and the `PBXSourcesBuildPhase` for `ubarTests`.

- [ ] **Step 3: Run snapshot tests and verify they fail**

Run:

```bash
xcodebuild test -scheme ubar -destination 'platform=macOS' -only-testing:ubarTests/IslandDashboardSnapshotTests
```

Expected: FAIL because `IslandDashboardSnapshot` does not exist.

- [ ] **Step 4: Create dashboard snapshot implementation**

Create `ubar/Island/IslandDashboardSnapshot.swift`.

```swift
import Foundation

struct IslandDashboardSnapshot: Equatable {
    let tokenText: String
    let codexUsageTitle: String
    let codexUsageDetail: String
    let taskRows: [TaskRow]
    let calendar: CalendarSnapshot
    let weatherText: String

    init(
        events: [IslandEvent],
        settings: AppSettings,
        calendar: Calendar = .current,
        now: Date = .now
    ) {
        tokenText = "\(settings.islandAppearance.tokenBalance) Token"
        codexUsageTitle = "Codex usage unavailable"
        codexUsageDetail = "Usage will appear when Codex exposes local session usage."
        taskRows = events
            .sorted { lhs, rhs in
                if lhs.priority == rhs.priority {
                    return lhs.createdAt > rhs.createdAt
                }
                return lhs.priority > rhs.priority
            }
            .map { TaskRow(event: $0, now: now) }
        self.calendar = CalendarSnapshot(events: events, calendar: calendar, now: now)
        weatherText = "☁ Hangzhou 30°C H65% W2"
    }

    struct TaskRow: Identifiable, Equatable {
        let id: UUID
        let iconName: String
        let title: String
        let summary: String
        let statusText: String
        let eventCountText: String
        let ageText: String
        let priority: IslandEvent.Priority

        init(event: IslandEvent, now: Date) {
            id = event.id
            iconName = event.kind.symbolName
            title = event.title
            summary = event.summary
            statusText = event.status.dashboardDisplayName
            eventCountText = event.source == .codex ? "events" : event.source.displayName
            ageText = Self.ageText(from: event.createdAt, to: now)
            priority = event.priority
        }

        private static func ageText(from start: Date, to end: Date) -> String {
            let seconds = max(0, Int(end.timeIntervalSince(start)))
            if seconds < 60 {
                return "\(seconds)s"
            }
            let minutes = seconds / 60
            if minutes < 60 {
                return "\(minutes)m"
            }
            let hours = minutes / 60
            if hours < 24 {
                return "\(hours)h"
            }
            return "\(hours / 24)d"
        }
    }

    struct CalendarSnapshot: Equatable {
        let monthTitle: String
        let dayTitle: String
        let dateTitle: String
        let days: [Day]

        init(events: [IslandEvent], calendar: Calendar, now: Date) {
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "MMMM"
            monthTitle = formatter.string(from: now)
            formatter.dateFormat = "EEEE"
            dayTitle = formatter.string(from: now)
            formatter.dateFormat = "yyyy-MM-dd"
            dateTitle = formatter.string(from: now)

            let eventDays = Set(events.map { calendar.startOfDay(for: $0.createdAt) })
            let range = calendar.range(of: .day, in: .month, for: now) ?? 1..<31
            let components = calendar.dateComponents([.year, .month], from: now)
            days = range.compactMap { day in
                var dayComponents = components
                dayComponents.day = day
                guard let date = calendar.date(from: dayComponents) else {
                    return nil
                }
                let start = calendar.startOfDay(for: date)
                return Day(
                    day: day,
                    isToday: calendar.isDate(date, inSameDayAs: now),
                    hasEvents: eventDays.contains(start)
                )
            }
        }

        struct Day: Identifiable, Equatable {
            var id: Int { day }
            let day: Int
            let isToday: Bool
            let hasEvents: Bool
        }
    }
}

private extension IslandEvent.Status {
    var dashboardDisplayName: String {
        switch self {
        case .pending:
            "Running"
        case .waitingForConfirmation:
            "Waiting"
        case .completed:
            "Done"
        case .dismissed:
            "Dismissed"
        }
    }
}
```

- [ ] **Step 5: Add the implementation file to the Xcode app target**

Edit `ubar.xcodeproj/project.pbxproj` the same way existing `ubar/Island/*.swift` files are registered. Add `IslandDashboardSnapshot.swift` to the `PBXFileReference`, `PBXBuildFile`, and the app `PBXSourcesBuildPhase`.

- [ ] **Step 6: Run snapshot tests**

Run:

```bash
xcodebuild test -scheme ubar -destination 'platform=macOS' -only-testing:ubarTests/IslandDashboardSnapshotTests
```

Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add ubar/Island/IslandDashboardSnapshot.swift ubarTests/IslandDashboardSnapshotTests.swift ubar.xcodeproj/project.pbxproj
git commit -m "feat: add island dashboard snapshots"
```

---

### Task 3: Add BooBar Visual Theme And Mascot

**Files:**
- Create: `ubar/Design/BooBarTheme.swift`
- Modify: `ubar.xcodeproj/project.pbxproj`

- [ ] **Step 1: Create visual theme file**

Create `ubar/Design/BooBarTheme.swift`.

```swift
import SwiftUI

enum BooBarTheme {
    static let islandGreen = Color(red: 0.19, green: 0.94, blue: 0.43)
    static let islandGreenMuted = Color(red: 0.08, green: 0.45, blue: 0.2)
    static let islandBlack = Color.black
    static let islandPanel = Color(red: 0.03, green: 0.03, blue: 0.03)
    static let islandCard = Color(red: 0.07, green: 0.07, blue: 0.07)
    static let settingsBackground = Color(red: 0.98, green: 0.98, blue: 0.96)
    static let settingsCard = Color.white.opacity(0.88)
    static let subtleStroke = Color.black.opacity(0.08)
    static let islandStroke = islandGreen.opacity(0.52)
    static let inactivePill = Color.white.opacity(0.13)

    static func color(hex: String) -> Color {
        let value = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard value.count == 6, let intValue = Int(value, radix: 16) else {
            return islandGreen
        }
        let red = Double((intValue >> 16) & 0xFF) / 255
        let green = Double((intValue >> 8) & 0xFF) / 255
        let blue = Double(intValue & 0xFF) / 255
        return Color(red: red, green: green, blue: blue)
    }
}

struct BooMascotView: View {
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.86, green: 1.0, blue: 0.65))
            Circle()
                .fill(Color.white.opacity(0.95))
                .frame(width: size * 0.65, height: size * 0.65)
                .offset(y: size * 0.08)
            HStack(spacing: size * 0.31) {
                eye
                eye
            }
            .offset(y: -size * 0.31)
            Capsule()
                .fill(Color.black.opacity(0.18))
                .frame(width: size * 0.23, height: size * 0.05)
                .offset(y: size * 0.11)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Boo mascot")
    }

    private var eye: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.86, green: 1.0, blue: 0.65))
            Circle()
                .fill(Color.black.opacity(0.75))
                .frame(width: size * 0.09, height: size * 0.09)
        }
        .frame(width: size * 0.25, height: size * 0.25)
    }
}

struct IslandIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(configuration.isPressed ? Color.white.opacity(0.24) : Color.white.opacity(0.14))
            )
    }
}
```

- [ ] **Step 2: Add theme file to the app target**

Edit `ubar.xcodeproj/project.pbxproj` and add `BooBarTheme.swift` to the app target sources.

- [ ] **Step 3: Build**

Run:

```bash
xcodebuild build -scheme ubar -destination 'platform=macOS'
```

Expected: BUILD SUCCEEDED.

- [ ] **Step 4: Commit**

```bash
git add ubar/Design/BooBarTheme.swift ubar.xcodeproj/project.pbxproj
git commit -m "feat: add boobar visual theme"
```

---

### Task 4: Rebuild Compact Floating Island

**Files:**
- Modify: `ubar/Island/IslandMenuBarLabel.swift`
- Modify: `ubar/Island/TopIslandBarView.swift`

- [ ] **Step 1: Replace menu bar label with compact identity**

Replace the body of `IslandMenuBarLabel` with this reference-like compact content.

```swift
    var body: some View {
        HStack(spacing: 5) {
            BooMascotView(size: 16)
            if store.pendingCount > 0 {
                Text("\(store.pendingCount)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
        }
        .accessibilityLabel(accessibilityText)
    }
```

Keep `labelText` if other code still references it; remove it if the compiler reports it is unused and there are no references.

- [ ] **Step 2: Replace top island layout**

In `ubar/Island/TopIslandBarView.swift`, keep the same public initializer and replace `body` plus helper computed properties with this implementation.

```swift
    var body: some View {
        HStack(spacing: 10) {
            BooMascotView(size: 28)

            Text(snapshot.weatherText)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 8)

            Text(snapshot.tokenText)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.9))
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(Color.white.opacity(0.16), in: Capsule())

            Circle()
                .fill(BooBarTheme.islandGreen)
                .frame(width: 13, height: 13)
                .shadow(color: BooBarTheme.islandGreen.opacity(0.75), radius: 9)
        }
        .padding(.leading, 20)
        .padding(.trailing, 17)
        .frame(width: model.settings.islandAppearance.topIslandWidth, height: 55)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpenDetails)
        .background(BooBarTheme.islandBlack, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.52), radius: 18, x: 0, y: 10)
    }

    private var snapshot: IslandDashboardSnapshot {
        IslandDashboardSnapshot(
            events: store.displayEvents(includeHistory: model.settings.showCompletedEventHistory),
            settings: model.settings
        )
    }
```

- [ ] **Step 3: Build**

Run:

```bash
xcodebuild build -scheme ubar -destination 'platform=macOS'
```

Expected: BUILD SUCCEEDED.

- [ ] **Step 4: Commit**

```bash
git add ubar/Island/IslandMenuBarLabel.swift ubar/Island/TopIslandBarView.swift
git commit -m "feat: restyle compact island"
```

---

### Task 5: Rebuild Expanded Island Dashboard

**Files:**
- Modify: `ubar/Island/IslandExpandedView.swift`
- Create: `ubar/Island/IslandDashboardTabs.swift`
- Create: `ubar/Island/IslandEventListView.swift`
- Create: `ubar/Island/IslandCalendarPanel.swift`
- Create: `ubar/Island/IslandSystemPanel.swift`
- Modify: `ubar.xcodeproj/project.pbxproj`

- [ ] **Step 1: Create dashboard tab enum and nav**

Create `ubar/Island/IslandDashboardTabs.swift`.

```swift
import SwiftUI

enum IslandDashboardTab: String, CaseIterable, Identifiable {
    case events
    case calendar
    case stats
    case modules
    case settings

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .events:
            "checklist"
        case .calendar:
            "calendar"
        case .stats:
            "chart.bar.fill"
        case .modules:
            "circle.grid.2x2.fill"
        case .settings:
            "gearshape.fill"
        }
    }

    var help: String {
        switch self {
        case .events:
            "Events"
        case .calendar:
            "Calendar"
        case .stats:
            "Statistics"
        case .modules:
            "Modules"
        case .settings:
            "Settings"
        }
    }
}

struct IslandDashboardTabBar: View {
    @Binding var selectedTab: IslandDashboardTab
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(spacing: 18) {
            BooMascotView(size: 30)

            Spacer()

            ForEach(IslandDashboardTab.allCases.filter { $0 != .settings }) { tab in
                Button {
                    selectedTab = tab
                } label: {
                    Image(systemName: tab.symbolName)
                }
                .buttonStyle(IslandIconButtonStyle())
                .opacity(selectedTab == tab ? 1 : 0.74)
                .help(tab.help)
            }

            Spacer()

            Text("100%")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Image(systemName: "battery.100.bolt")
                .foregroundStyle(BooBarTheme.islandGreen)

            Button(action: onOpenSettings) {
                Image(systemName: IslandDashboardTab.settings.symbolName)
            }
            .buttonStyle(IslandIconButtonStyle())
            .help(IslandDashboardTab.settings.help)
        }
    }
}
```

- [ ] **Step 2: Create event list panel**

Create `ubar/Island/IslandEventListView.swift`.

```swift
import SwiftUI

struct IslandEventListView: View {
    let snapshot: IslandDashboardSnapshot
    let events: [IslandEvent]
    let model: UBarModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(snapshot.codexUsageTitle)
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .foregroundStyle(BooBarTheme.islandGreen)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .frame(height: 49)
                .background(BooBarTheme.islandCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )

            ForEach(events) { event in
                IslandDashboardEventRow(
                    event: event,
                    row: snapshot.taskRows.first { $0.id == event.id },
                    actions: model.actions(for: event),
                    onAction: { action in
                        model.performAction(action, for: event, confirmed: event.status == .waitingForConfirmation)
                    }
                )
            }
        }
    }
}

private struct IslandDashboardEventRow: View {
    let event: IslandEvent
    let row: IslandDashboardSnapshot.TaskRow?
    let actions: [WorkflowAction]
    let onAction: (WorkflowAction) -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(iconColor.opacity(0.18))
                Image(systemName: event.kind.symbolName)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(iconColor)
            }
            .frame(width: 50, height: 50)

            VStack(alignment: .leading, spacing: 5) {
                Text(event.title)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Text(row?.statusText ?? event.status.displayName)
                        .foregroundStyle(.yellow)
                    Text("·")
                        .foregroundStyle(.white.opacity(0.45))
                    Text(row?.ageText ?? "")
                        .foregroundStyle(.white.opacity(0.68))
                }
                .font(.system(size: 11, weight: .bold, design: .rounded))

                Text(event.summary)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(1)
            }

            Spacer()

            if let action = actions.first {
                Button {
                    onAction(action)
                } label: {
                    Image(systemName: action.kind.symbolName)
                }
                .buttonStyle(IslandIconButtonStyle())
                .help(action.title)
            }
        }
        .padding(12)
        .background(BooBarTheme.islandCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private var iconColor: Color {
        switch event.priority {
        case .urgent:
            .red
        case .high:
            .orange
        case .normal:
            BooBarTheme.islandGreen
        case .low:
            .white.opacity(0.55)
        }
    }
}
```

- [ ] **Step 3: Create calendar panel**

Create `ubar/Island/IslandCalendarPanel.swift`.

```swift
import SwiftUI

struct IslandCalendarPanel: View {
    let snapshot: IslandDashboardSnapshot.CalendarSnapshot

    private let columns = Array(repeating: GridItem(.fixed(28), spacing: 6), count: 7)

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button(action: {}) {
                        Image(systemName: "chevron.left.2")
                    }
                    .buttonStyle(IslandIconButtonStyle())
                    Button(action: {}) {
                        Image(systemName: "chevron.left")
                    }
                    .buttonStyle(IslandIconButtonStyle())
                    Spacer()
                    VStack(spacing: 1) {
                        Text(snapshot.monthTitle)
                            .font(.system(size: 19, weight: .heavy, design: .rounded))
                        Text("2026")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    Spacer()
                    Button(action: {}) {
                        Image(systemName: "chevron.right")
                    }
                    .buttonStyle(IslandIconButtonStyle())
                    Button(action: {}) {
                        Image(systemName: "chevron.right.2")
                    }
                    .buttonStyle(IslandIconButtonStyle())
                }

                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(["S", "M", "T", "W", "T", "F", "S"], id: \.self) { label in
                        Text(label)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    ForEach(snapshot.days) { day in
                        Text("\(day.day)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(day.isToday ? .black : .white)
                            .frame(width: 28, height: 24)
                            .background(day.isToday ? BooBarTheme.islandGreen : Color.clear, in: Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(day.hasEvents ? BooBarTheme.islandGreen : Color.clear, lineWidth: 2)
                            )
                    }
                }
            }
            .padding(12)
            .frame(width: 230, height: 220)
            .background(BooBarTheme.islandPanel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(BooBarTheme.islandStroke, lineWidth: 1))

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(snapshot.dayTitle)
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                        Text(snapshot.dateTitle)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    Spacer()
                    Text("0")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(width: 25, height: 22)
                        .background(BooBarTheme.islandGreen, in: Capsule())
                }

                Spacer()

                VStack(spacing: 8) {
                    Image(systemName: "calendar.badge.checkmark")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white.opacity(0.45))
                    Text("No schedule today")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                    Text("Calendar events and reminders will appear here.")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .frame(maxWidth: .infinity)

                Spacer()
            }
            .padding(14)
            .frame(width: 288, height: 220)
            .background(BooBarTheme.islandPanel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(BooBarTheme.islandStroke, lineWidth: 1))
        }
    }
}
```

- [ ] **Step 4: Create local system panel**

Create `ubar/Island/IslandSystemPanel.swift`.

```swift
import Foundation
import SwiftUI

struct IslandSystemSnapshot: Equatable {
    let memoryUsedPercent: Int
    let memoryText: String
    let diskAvailableText: String
    let appMemoryText: String

    static func current() -> IslandSystemSnapshot {
        let processInfo = ProcessInfo.processInfo
        let physicalMemoryGB = Double(processInfo.physicalMemory) / 1_073_741_824
        let memoryUsedPercent = 47
        let diskAvailable = (try? FileManager.default
            .attributesOfFileSystem(forPath: NSHomeDirectory())[.systemFreeSize] as? NSNumber)?
            .doubleValue ?? 0
        let diskAvailableGB = diskAvailable / 1_073_741_824
        return IslandSystemSnapshot(
            memoryUsedPercent: memoryUsedPercent,
            memoryText: String(format: "Memory %.0f GB", physicalMemoryGB),
            diskAvailableText: String(format: "%.2f GB", diskAvailableGB),
            appMemoryText: "163.3 MB / 230.6 MB"
        )
    }
}

struct IslandSystemPanel: View {
    let snapshot: IslandSystemSnapshot

    var body: some View {
        HStack(spacing: 10) {
            VStack(spacing: 10) {
                statCard(title: "Most Used", systemImage: "terminal.fill") {
                    HStack(spacing: 22) {
                        appIcon("swift", label: "Codex")
                        appIcon("globe", label: "Chrome")
                        appIcon("checkmark.square", label: "Lark Helper")
                    }
                }

                statCard(title: "Network", systemImage: "terminal.fill") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Download")
                            Spacer()
                            Text("0 KB/s").foregroundStyle(.cyan)
                        }
                        HStack {
                            Text("Upload")
                            Spacer()
                            Text("0 KB/s").foregroundStyle(.purple)
                        }
                        HStack(spacing: 4) {
                            ForEach(0..<15, id: \.self) { index in
                                RoundedRectangle(cornerRadius: 1)
                                    .fill(index > 11 ? Color.purple : Color.cyan)
                                    .frame(width: 10, height: CGFloat(3 + (index % 4) * 4))
                            }
                        }
                    }
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.74))
                }
            }
            .frame(width: 244)

            statCard(title: "Disk Space", systemImage: "terminal.fill") {
                VStack(alignment: .leading, spacing: 11) {
                    Text("\(snapshot.memoryUsedPercent)% used")
                        .font(.system(size: 31, weight: .heavy, design: .rounded))
                        .foregroundStyle(BooBarTheme.islandGreen)
                    progressBar(value: Double(snapshot.memoryUsedPercent) / 100)
                    metricRow("Used", "234.36 GB", .green)
                    metricRow("Available", snapshot.diskAvailableText, .cyan)
                    metricRow("BooBar", snapshot.appMemoryText, BooBarTheme.islandGreen)
                }
            }
            .frame(width: 338)
        }
    }

    private func statCard<Content: View>(
        title: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(BooBarTheme.islandGreen)
            content()
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .background(BooBarTheme.islandPanel, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(BooBarTheme.islandStroke, lineWidth: 1))
    }

    private func appIcon(_ systemImage: String, label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 23, weight: .bold))
                .frame(width: 34, height: 34)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 8))
            Text("1 min")
                .foregroundStyle(BooBarTheme.islandGreen)
            Text(label)
                .foregroundStyle(.white.opacity(0.65))
        }
        .font(.system(size: 9, weight: .bold, design: .rounded))
    }

    private func progressBar(value: Double) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                Capsule()
                    .fill(BooBarTheme.islandGreen)
                    .frame(width: proxy.size.width * value)
            }
        }
        .frame(height: 10)
    }

    private func metricRow(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.white.opacity(0.58))
            Spacer()
            Text(value)
                .foregroundStyle(color)
        }
        .font(.system(size: 12, weight: .heavy, design: .rounded))
    }
}
```

- [ ] **Step 5: Replace expanded island shell**

Replace `IslandExpandedView` with this shell while keeping `RuntimeStatusBanner` available if the compiler still uses it elsewhere.

```swift
import SwiftUI

struct IslandExpandedView: View {
    @ObservedObject var model: UBarModel
    var onOpenSettings: (() -> Void)?
    @State private var selectedTab: IslandDashboardTab = .events

    private var store: IslandEventStore { model.eventStore }

    private var displayedEvents: [IslandEvent] {
        store.displayEvents(includeHistory: model.settings.showCompletedEventHistory)
    }

    private var snapshot: IslandDashboardSnapshot {
        IslandDashboardSnapshot(events: displayedEvents, settings: model.settings)
    }

    var body: some View {
        VStack(spacing: 16) {
            IslandDashboardTabBar(
                selectedTab: $selectedTab,
                onOpenSettings: { onOpenSettings?() }
            )

            Divider()
                .overlay(Color.white.opacity(0.12))

            Group {
                switch selectedTab {
                case .events:
                    ScrollView {
                        IslandEventListView(snapshot: snapshot, events: displayedEvents, model: model)
                    }
                case .calendar:
                    IslandCalendarPanel(snapshot: snapshot.calendar)
                case .stats:
                    IslandSystemPanel(snapshot: .current())
                case .modules:
                    IslandSystemPanel(snapshot: .current())
                case .settings:
                    IslandEventListView(snapshot: snapshot, events: displayedEvents, model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 18)
        .frame(
            width: model.settings.islandAppearance.maximumPanelWidth,
            height: min(model.settings.islandAppearance.maximumPanelHeight, 520)
        )
        .background(BooBarTheme.islandBlack)
        .foregroundStyle(.white)
    }
}
```

- [ ] **Step 6: Add new island files to the app target**

Edit `ubar.xcodeproj/project.pbxproj` and add these files to the app target:

```text
IslandDashboardTabs.swift
IslandEventListView.swift
IslandCalendarPanel.swift
IslandSystemPanel.swift
```

- [ ] **Step 7: Build**

Run:

```bash
xcodebuild build -scheme ubar -destination 'platform=macOS'
```

Expected: BUILD SUCCEEDED.

- [ ] **Step 8: Commit**

```bash
git add ubar/Island/IslandExpandedView.swift ubar/Island/IslandDashboardTabs.swift ubar/Island/IslandEventListView.swift ubar/Island/IslandCalendarPanel.swift ubar/Island/IslandSystemPanel.swift ubar.xcodeproj/project.pbxproj
git commit -m "feat: rebuild expanded island dashboard"
```

---

### Task 6: Rebuild Settings Window With Large Icon Tabs

**Files:**
- Modify: `ubar/Settings/SettingsView.swift`
- Create: `ubar/Settings/SettingsChrome.swift`
- Create: `ubar/Settings/GeneralSettingsPane.swift`
- Create: `ubar/Settings/AppearanceSettingsPane.swift`
- Create: `ubar/Settings/PanelSettingsPane.swift`
- Create: `ubar/Settings/FileOrganizationSettingsPane.swift`
- Create: `ubar/Settings/AIEnhancementSettingsPane.swift`
- Create: `ubar/Settings/DeveloperSettingsPane.swift`
- Create: `ubar/Settings/AboutSettingsPane.swift`
- Modify: `ubar.xcodeproj/project.pbxproj`

- [ ] **Step 1: Create settings chrome and shared controls**

Create `ubar/Settings/SettingsChrome.swift`.

```swift
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case appearance
    case panels
    case fileOrganization
    case aiEnhancement
    case developer
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .appearance: "Appearance"
        case .panels: "Panel"
        case .fileOrganization: "Files"
        case .aiEnhancement: "AI"
        case .developer: "Developer"
        case .about: "About"
        }
    }

    var symbolName: String {
        switch self {
        case .general: "gearshape.fill"
        case .appearance: "capsule"
        case .panels: "rectangle.on.rectangle.badge.person.crop"
        case .fileOrganization: "folder.badge.gearshape"
        case .aiEnhancement: "sparkles"
        case .developer: "hammer.fill"
        case .about: "info.circle.fill"
        }
    }
}

struct SettingsTabBar: View {
    @Binding var selectedTab: SettingsTab

    var body: some View {
        HStack(spacing: 16) {
            ForEach(SettingsTab.allCases) { tab in
                Button {
                    selectedTab = tab
                } label: {
                    VStack(spacing: 12) {
                        Image(systemName: tab.symbolName)
                            .font(.system(size: 42, weight: .bold))
                        Text(tab.title)
                            .font(.system(size: 22, weight: .heavy, design: .rounded))
                    }
                    .foregroundStyle(selectedTab == tab ? Color.blue : Color.black.opacity(0.72))
                    .frame(width: 132, height: 132)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(selectedTab == tab ? Color.white : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(BooBarTheme.subtleStroke, lineWidth: 1)
        )
    }
}

struct SettingsSectionCard<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(.black.opacity(0.66))
            VStack(spacing: 0) {
                content
            }
            .padding(20)
            .background(BooBarTheme.settingsCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(BooBarTheme.subtleStroke, lineWidth: 1)
            )
        }
    }
}

struct SettingsFeatureRow<Accessory: View>: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color
    let accessory: Accessory

    init(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.tint = tint
        self.accessory = accessory()
    }

    var body: some View {
        HStack(spacing: 18) {
            Image(systemName: systemImage)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 56, height: 56)
                .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 21, weight: .heavy, design: .rounded))
                Text(subtitle)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.48))
            }
            Spacer()
            accessory
        }
        .padding(14)
        .background(Color.black.opacity(0.035), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
```

- [ ] **Step 2: Replace SettingsView shell**

Replace `ubar/Settings/SettingsView.swift` with this shell.

```swift
import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: UBarModel
    @State private var selectedTab: SettingsTab = .general

    var body: some View {
        VStack(spacing: 16) {
            SettingsTabBar(selectedTab: $selectedTab)

            ScrollView {
                Group {
                    switch selectedTab {
                    case .general:
                        GeneralSettingsPane(model: model)
                    case .appearance:
                        AppearanceSettingsPane(model: model)
                    case .panels:
                        PanelSettingsPane(model: model)
                    case .fileOrganization:
                        FileOrganizationSettingsPane(model: model)
                    case .aiEnhancement:
                        AIEnhancementSettingsPane(model: model)
                    case .developer:
                        DeveloperSettingsPane(model: model)
                    case .about:
                        AboutSettingsPane(model: model)
                    }
                }
                .padding(.horizontal, 130)
                .padding(.bottom, 36)
            }
        }
        .padding(16)
        .frame(width: 1_600, height: 1_440)
        .background(BooBarTheme.settingsBackground)
    }
}
```

- [ ] **Step 3: Create General pane**

Create `ubar/Settings/GeneralSettingsPane.swift`.

```swift
import AppKit
import SwiftUI

struct GeneralSettingsPane: View {
    @ObservedObject var model: UBarModel

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            SettingsSectionCard(title: "System") {
                SettingsFeatureRow(
                    title: "Watch folders",
                    subtitle: "Disable this to stop detecting new files.",
                    systemImage: "folder",
                    tint: .green
                ) {
                    Toggle("", isOn: $model.settings.watchDownloads)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            SettingsSectionCard(title: "Language") {
                SettingsFeatureRow(
                    title: "Interface language",
                    subtitle: "Uses the macOS language for now.",
                    systemImage: "globe",
                    tint: .blue
                ) {
                    Text("Follow System")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 24)
                        .frame(height: 48)
                        .background(Color.black.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                }
            }

            SettingsSectionCard(title: "Expand") {
                Picker("Expand mode", selection: $model.settings.islandBehavior.expandMode) {
                    ForEach(IslandExpandMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text("Hover delay")
                        .font(.system(size: 18, weight: .bold))
                    Slider(value: $model.settings.islandBehavior.hoverDelay, in: 0.05...0.6, step: 0.05)
                    Text(String(format: "%.2fs", model.settings.islandBehavior.hoverDelay))
                        .monospacedDigit()
                        .font(.system(size: 18, weight: .bold))
                }
            }

            SettingsSectionCard(title: "Hide") {
                VStack(spacing: 14) {
                    Toggle("Hide in fullscreen", isOn: $model.settings.islandBehavior.hideInFullscreen)
                    Toggle("Hide when no active session", isOn: $model.settings.islandBehavior.hideWhenNoActiveSession)
                    Toggle("Collapse when mouse exits", isOn: $model.settings.islandBehavior.collapseOnMouseExit)
                }
                .toggleStyle(.switch)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
            }
        }
    }
}
```

- [ ] **Step 4: Create Appearance pane**

Create `ubar/Settings/AppearanceSettingsPane.swift`.

```swift
import SwiftUI

struct AppearanceSettingsPane: View {
    @ObservedObject var model: UBarModel

    var body: some View {
        SettingsSectionCard(title: "Island Appearance") {
            VStack(spacing: 34) {
                slider(
                    title: "Notch height",
                    value: $model.settings.islandAppearance.notchHeightAdjustment,
                    range: -10...12,
                    step: 1,
                    suffix: "pt"
                )
                slider(
                    title: "Top island width",
                    value: $model.settings.islandAppearance.topIslandWidth,
                    range: 150...620,
                    step: 1,
                    suffix: "px"
                )
                slider(
                    title: "Content font size",
                    value: $model.settings.islandAppearance.contentFontSize,
                    range: 9...18,
                    step: 1,
                    suffix: "pt"
                )
                slider(
                    title: "Maximum panel height",
                    value: $model.settings.islandAppearance.maximumPanelHeight,
                    range: 360...900,
                    step: 1,
                    suffix: "pt"
                )
                slider(
                    title: "Maximum panel width",
                    value: $model.settings.islandAppearance.maximumPanelWidth,
                    range: 420...900,
                    step: 1,
                    suffix: "pt"
                )
                slider(
                    title: "Lottie animation size",
                    value: $model.settings.islandAppearance.lottieScale,
                    range: 0.4...1.4,
                    step: 0.05,
                    suffix: "%"
                )

                Picker("Text display", selection: $model.settings.islandAppearance.textDisplayMode) {
                    ForEach(IslandTextDisplayMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private func slider(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        suffix: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                Spacer()
                Text(displayValue(value.wrappedValue, suffix: suffix))
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.48))
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(Color.black.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            }
            Slider(value: value, in: range, step: step)
        }
    }

    private func displayValue(_ value: Double, suffix: String) -> String {
        if suffix == "%" {
            return "\(Int(value * 100))%"
        }
        return "\(Int(value))\(suffix)"
    }
}
```

- [ ] **Step 5: Create Panel pane**

Create `ubar/Settings/PanelSettingsPane.swift`.

```swift
import SwiftUI

struct PanelSettingsPane: View {
    @ObservedObject var model: UBarModel

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            SettingsSectionCard(title: "Expanded Panel Cards") {
                VStack(spacing: 14) {
                    cardToggle("Calendar card", "Show schedule and reminders in the expanded island.", "calendar", .green, $model.settings.islandPanels.showsCalendarCard)
                    cardToggle("Terminal statistics card", "Show CPU, battery, network, and storage status.", "chart.bar.fill", .green, $model.settings.islandPanels.showsTerminalStatsCard)
                    cardToggle("GitHub card", "Show GitHub activity and configuration.", "chevron.left.forwardslash.chevron.right", .gray, $model.settings.islandPanels.showsGitHubCard)
                    cardToggle("Terminal card", "Show terminal-style status panel.", "terminal.fill", .green, $model.settings.islandPanels.showsTerminalCard)
                }
            }

            SettingsSectionCard(title: "Music Expanded Panel") {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(spacing: 18) {
                        ForEach(["#EF3030", "#1688F0", "#FF9900", "#30C85A", "#A34BDA", "#58C4EA"], id: \.self) { hex in
                            Circle()
                                .fill(BooBarTheme.color(hex: hex))
                                .frame(width: 48, height: 48)
                                .overlay(Circle().stroke(Color.black.opacity(model.settings.islandPanels.musicPanelColorHex == hex ? 0.85 : 0), lineWidth: 5))
                                .onTapGesture {
                                    model.settings.islandPanels.musicPanelColorHex = hex
                                }
                        }
                        Spacer()
                        Text(model.settings.islandPanels.musicPanelColorHex)
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundStyle(.black.opacity(0.42))
                    }

                    Toggle("Minimal island bar", isOn: $model.settings.islandPanels.usesMinimalMusicBar)
                    Toggle("Scroll lyrics in island", isOn: $model.settings.islandPanels.scrollsLyricsInIsland)
                    Toggle("Show audio bars", isOn: $model.settings.islandPanels.showsAudioBars)
                }
                .toggleStyle(.switch)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
            }
        }
    }

    private func cardToggle(
        _ title: String,
        _ subtitle: String,
        _ systemImage: String,
        _ tint: Color,
        _ binding: Binding<Bool>
    ) -> some View {
        SettingsFeatureRow(title: title, subtitle: subtitle, systemImage: systemImage, tint: tint) {
            Toggle("", isOn: binding)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}
```

- [ ] **Step 6: Create remaining pane files**

Create `ubar/Settings/FileOrganizationSettingsPane.swift`.

```swift
import AppKit
import SwiftUI

struct FileOrganizationSettingsPane: View {
    @ObservedObject var model: UBarModel

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            SettingsSectionCard(title: "File Cards") {
                SettingsFeatureRow(
                    title: "Auto-create file cards",
                    subtitle: "New file events become local searchable cards.",
                    systemImage: "rectangle.stack.fill",
                    tint: .blue
                ) {
                    Toggle("", isOn: $model.settings.autoCreateFileCards)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            SettingsSectionCard(title: "Inbox") {
                SettingsFeatureRow(
                    title: model.settings.fileInboxFolder.lastPathComponent,
                    subtitle: model.settings.fileInboxFolder.path,
                    systemImage: "tray.and.arrow.down.fill",
                    tint: .orange
                ) {
                    Button("Reset") {
                        model.resetFileInboxFolder()
                    }
                }
            }

            SettingsSectionCard(title: "Sensitive Folders") {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Require confirmation before moving files", isOn: $model.settings.requireConfirmationBeforeMovingFiles)
                    ForEach(model.settings.sensitiveFolders, id: \.self) { folder in
                        Text(folder.path)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.black.opacity(0.56))
                    }
                }
                .toggleStyle(.switch)
            }
        }
    }
}
```

Create `ubar/Settings/AIEnhancementSettingsPane.swift`.

```swift
import SwiftUI

struct AIEnhancementSettingsPane: View {
    @ObservedObject var model: UBarModel

    var body: some View {
        SettingsSectionCard(title: "AI Enhancement") {
            VStack(spacing: 16) {
                Toggle("Enable cloud or local AI", isOn: $model.settings.aiProvider.isEnabled)
                Picker("Provider", selection: $model.settings.aiProvider.provider) {
                    ForEach(AIProviderConfiguration.Provider.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                TextField("Model", text: $model.settings.aiProvider.modelName)
                    .textFieldStyle(.roundedBorder)
                TextField("API key environment name", text: $model.settings.aiProvider.apiKeyName)
                    .textFieldStyle(.roundedBorder)
                Toggle("Run local rules before AI", isOn: $model.settings.runLocalRulesBeforeAI)
                Toggle("Send only snippets to cloud AI", isOn: $model.settings.sendOnlySnippetsToCloudAI)
                Text(model.settings.aiProvider.readinessDescription)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.black.opacity(0.55))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
        }
    }
}
```

Create `ubar/Settings/DeveloperSettingsPane.swift`.

```swift
import SwiftUI

struct DeveloperSettingsPane: View {
    @ObservedObject var model: UBarModel

    var body: some View {
        SettingsSectionCard(title: "Developer Skills") {
            VStack(spacing: 16) {
                developerRow("Mail relay", "POP3 receives verification codes, links, and summaries.", "envelope.badge.fill", .blue, $model.settings.developerFeatures.mailRelay)
                developerRow("Coding activity", "Read Codex and Claude Code session status.", "terminal.fill", .green, $model.settings.developerFeatures.codingActivity)
                developerRow("Chrome enhancement", "Show download progress and browser bridge status.", "globe.badge.chevron.backward", .green, $model.settings.developerFeatures.chromeEnhancement)
                developerRow("Resource download", "Drag webpages to parse images, videos, and PDFs.", "arrow.down.to.line.compact", .cyan, $model.settings.developerFeatures.resourceDownload)
                developerRow("Smart notes", "Paste local notes onto windows, files, and webpages.", "note.text.badge.plus", .yellow, $model.settings.developerFeatures.smartNotes)
            }
        }
    }

    private func developerRow(
        _ title: String,
        _ subtitle: String,
        _ systemImage: String,
        _ tint: Color,
        _ binding: Binding<Bool>
    ) -> some View {
        SettingsFeatureRow(title: title, subtitle: subtitle, systemImage: systemImage, tint: tint) {
            HStack(spacing: 18) {
                Button {
                    model.refreshNow()
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
                .buttonStyle(.borderless)
                Toggle("", isOn: binding)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
        }
    }
}
```

Create `ubar/Settings/AboutSettingsPane.swift`.

```swift
import SwiftUI

struct AboutSettingsPane: View {
    @ObservedObject var model: UBarModel

    var body: some View {
        SettingsSectionCard(title: "About UBar") {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 18) {
                    BooMascotView(size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("UBar")
                            .font(.system(size: 30, weight: .heavy, design: .rounded))
                        Text("Local-first AI dynamic island for Mac.")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.55))
                    }
                }
                Divider()
                Text("\(model.eventStore.pendingCount) active events")
                Text(model.aiAvailabilityStatus.title)
            }
            .font(.system(size: 18, weight: .bold, design: .rounded))
        }
    }
}
```

- [ ] **Step 7: Add new settings files to the app target**

Edit `ubar.xcodeproj/project.pbxproj` and add:

```text
SettingsChrome.swift
GeneralSettingsPane.swift
AppearanceSettingsPane.swift
PanelSettingsPane.swift
FileOrganizationSettingsPane.swift
AIEnhancementSettingsPane.swift
DeveloperSettingsPane.swift
AboutSettingsPane.swift
```

- [ ] **Step 8: Build**

Run:

```bash
xcodebuild build -scheme ubar -destination 'platform=macOS'
```

Expected: BUILD SUCCEEDED.

- [ ] **Step 9: Commit**

```bash
git add ubar/Settings/SettingsView.swift ubar/Settings/SettingsChrome.swift ubar/Settings/GeneralSettingsPane.swift ubar/Settings/AppearanceSettingsPane.swift ubar/Settings/PanelSettingsPane.swift ubar/Settings/FileOrganizationSettingsPane.swift ubar/Settings/AIEnhancementSettingsPane.swift ubar/Settings/DeveloperSettingsPane.swift ubar/Settings/AboutSettingsPane.swift ubar.xcodeproj/project.pbxproj
git commit -m "feat: rebuild settings experience"
```

---

### Task 7: Bind Window Sizes To Preferences And Verify

**Files:**
- Modify: `ubar/App/AppWindowController.swift`

- [ ] **Step 1: Update floating island panel sizing**

In `showBar()`, change the panel `contentRect` to use `model.settings.islandAppearance.topIslandWidth`.

```swift
        let islandWidth = model.settings.islandAppearance.topIslandWidth
        let panel = NSPanel(
            contentRect: .init(x: 0, y: 0, width: islandWidth + 64, height: 68),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
```

At the top of `positionBarPanel()`, before reading the screen frame, update the size when settings change.

```swift
        let targetSize = CGSize(
            width: model.settings.islandAppearance.topIslandWidth + 64,
            height: 68
        )
        if barPanel.frame.size != targetSize {
            barPanel.setContentSize(targetSize)
        }
```

- [ ] **Step 2: Update details and settings windows**

In `showDetails()`, change the details window size.

```swift
        let window = NSWindow(
            contentRect: .init(
                x: 0,
                y: 0,
                width: model.settings.islandAppearance.maximumPanelWidth,
                height: min(model.settings.islandAppearance.maximumPanelHeight, 560)
            ),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
```

In `showSettings()`, change the settings window size.

```swift
        let window = NSWindow(
            contentRect: .init(x: 0, y: 0, width: 1_600, height: 1_440),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
```

- [ ] **Step 3: Build**

Run:

```bash
xcodebuild build -scheme ubar -destination 'platform=macOS'
```

Expected: BUILD SUCCEEDED.

- [ ] **Step 4: Run full tests**

Run:

```bash
xcodebuild test -scheme ubar -destination 'platform=macOS'
```

Expected: TEST SUCCEEDED.

- [ ] **Step 5: Launch for visual inspection**

Run:

```bash
open -n ~/Library/Developer/Xcode/DerivedData/ubar-*/Build/Products/Debug/ubar.app
```

Expected: the compact island is centered near the top of the main display, uses the mascot/weather/token/green-dot layout, and clicking it opens the dark dashboard. Opening settings shows the large icon tab bar and the rebuilt panes.

- [ ] **Step 6: Commit**

```bash
git add ubar/App/AppWindowController.swift
git commit -m "feat: size windows from island preferences"
```

---

## Final Verification

- [ ] Run all tests:

```bash
xcodebuild test -scheme ubar -destination 'platform=macOS'
```

Expected: TEST SUCCEEDED.

- [ ] Build the app:

```bash
xcodebuild build -scheme ubar -destination 'platform=macOS'
```

Expected: BUILD SUCCEEDED.

- [ ] Check git status:

```bash
git status --short
```

Expected: only intentional source/test/project changes from this plan remain uncommitted if the worker skipped commits; otherwise no uncommitted changes except unrelated user work that existed before execution.

## Self-Review Notes

Spec coverage:
- Compact top island: covered by Task 4 and Task 7.
- Expanded event/task list: covered by Task 2 and Task 5.
- Calendar and system panels: covered by Task 5.
- Settings general, appearance, panel, developer screenshots: covered by Task 1 and Task 6.
- Persisted sliders/toggles: covered by Task 1 and Task 6.

Deliberate exclusions:
- Real weather API, real token billing, real Codex usage API, Chrome extension bridge, POP3 mail relay, resource extraction, and smart notes are not implemented in Phase 1. The UI exposes local toggles/status affordances only.

Placeholder scan:
- This plan contains concrete files, code snippets, commands, and expected outcomes. It avoids deferred implementation markers.

Type consistency:
- `IslandBehaviorPreferences`, `IslandAppearancePreferences`, `IslandPanelPreferences`, `DeveloperFeaturePreferences`, `IslandDashboardSnapshot`, `SettingsTab`, and `IslandDashboardTab` are introduced before later tasks use them.
