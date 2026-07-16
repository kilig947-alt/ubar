# BooBar Island Panels Phase 3 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace placeholder calendar and system panel values with tested local snapshots so UBar's expanded island moves closer to the BooBar reference panels.

**Architecture:** Add pure snapshot formatting for selected-day calendar rows, usage rows, network metrics, and storage metrics. Keep local metric collection behind an injectable reader, and keep SwiftUI views focused on rendering display-ready rows.

**Tech Stack:** Swift 5, SwiftUI, Foundation `FileManager`/`ProcessInfo`, Swift Testing, existing `IslandDashboardSnapshot`, `IslandCalendarPanel`, and `IslandSystemPanel`.

---

## Scope And Assumptions

This plan implements `docs/superpowers/specs/2026-06-17-boobar-island-panels-phase-3-design.md`.

It deliberately does not add real weather APIs, calendar-account integration, activity-monitor permissions, billing, account state, Chrome extensions, POP3, or token purchase. Weather remains a user-visible display string supplied by the snapshot. App usage is inferred from recent local island events.

The current worktree is broad and dirty from earlier phases. Do not revert unrelated changes or deleted starter files. Use unique DerivedData paths for all Xcode commands.

## File Structure

- Modify `ubar/Island/IslandDashboardSnapshot.swift`: add selected-day calendar rows, weather injection, and event-source usage snapshot data.
- Create `ubar/Island/IslandPanelMetricsSnapshot.swift`: raw local metrics, formatter helpers, default local reader, and system display snapshot.
- Modify `ubar/Island/IslandCalendarPanel.swift`: render selected-day event count and rows from the snapshot.
- Modify `ubar/Island/IslandSystemPanel.swift`: render usage, network, and storage rows from `IslandSystemSnapshot`.
- Modify `ubar/Island/IslandExpandedView.swift`: create one metrics-backed system snapshot and pass it into stats/modules panels.
- Modify `ubarTests/IslandDashboardSnapshotTests.swift`: add calendar, usage, network, and storage snapshot tests.

---

### Task 1: Calendar Selected-Day Snapshot

**Files:**
- Modify: `ubar/Island/IslandDashboardSnapshot.swift`
- Modify: `ubar/Island/IslandCalendarPanel.swift`
- Test: `ubarTests/IslandDashboardSnapshotTests.swift`

- [ ] **Step 1: Write the failing selected-day calendar tests**

Add these tests to `ubarTests/IslandDashboardSnapshotTests.swift` inside `struct IslandDashboardSnapshotTests`.

```swift
    @Test
    func calendarSnapshotSummarizesEventsForToday() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_781_568_000)
        let todayTask = IslandEvent(
            source: .codex,
            kind: .task,
            title: "Build release",
            summary: "Running release workflow.",
            status: .pending,
            priority: .high,
            createdAt: now.addingTimeInterval(-600)
        )
        let todayMail = IslandEvent(
            source: .mail,
            kind: .mail,
            title: "Verification code",
            summary: "Code: 123456",
            status: .waitingForConfirmation,
            priority: .normal,
            createdAt: now.addingTimeInterval(-120)
        )
        let yesterday = IslandEvent(
            source: .webMonitor,
            kind: .webChange,
            title: "Docs changed",
            summary: "Older event",
            createdAt: now.addingTimeInterval(-90_000)
        )

        let snapshot = IslandDashboardSnapshot(
            events: [yesterday, todayTask, todayMail],
            settings: AppSettings(),
            calendar: calendar,
            now: now,
            weatherText: "☀ Shenzhen 26°C H92% W13"
        )

        #expect(snapshot.weatherText == "☀ Shenzhen 26°C H92% W13")
        #expect(snapshot.calendar.selectedDayEventCount == 2)
        #expect(snapshot.calendar.selectedDayRows.map(\.title) == ["Verification code", "Build release"])
        #expect(snapshot.calendar.selectedDayRows.first?.statusText == "Waiting")
        #expect(snapshot.calendar.selectedDayRows.first?.ageText == "2m")
    }

    @Test
    func calendarSnapshotCapsSelectedDayRowsAtThree() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_781_568_000)
        let events = (0..<4).map { index in
            IslandEvent(
                source: .codex,
                kind: .task,
                title: "Task \(index)",
                summary: "Running.",
                createdAt: now.addingTimeInterval(TimeInterval(-index * 60))
            )
        }

        let snapshot = IslandDashboardSnapshot(
            events: events,
            settings: AppSettings(),
            calendar: calendar,
            now: now
        )

        #expect(snapshot.calendar.selectedDayEventCount == 4)
        #expect(snapshot.calendar.selectedDayRows.count == 3)
        #expect(snapshot.calendar.selectedDayRows.map(\.title) == ["Task 0", "Task 1", "Task 2"])
    }
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-island-panels-task-1-red -only-testing:ubarTests/IslandDashboardSnapshotTests/calendarSnapshotSummarizesEventsForToday -only-testing:ubarTests/IslandDashboardSnapshotTests/calendarSnapshotCapsSelectedDayRowsAtThree
```

Expected: FAIL because `IslandDashboardSnapshot` does not accept `weatherText`, and `CalendarSnapshot` does not expose `selectedDayEventCount` or `selectedDayRows`.

- [ ] **Step 3: Add selected-day row data to the snapshot**

In `ubar/Island/IslandDashboardSnapshot.swift`, change the initializer signature to include a weather string default:

```swift
    init(
        events: [IslandEvent],
        settings: AppSettings,
        calendar: Calendar = .current,
        now: Date = .now,
        weatherText: String = "☁ Hangzhou 30°C H65% W2"
    ) {
```

Then replace the current weather assignment with:

```swift
        self.weatherText = weatherText
```

Inside `CalendarSnapshot`, add:

```swift
        let selectedDayEventCount: Int
        let selectedDayRows: [SelectedDayRow]
```

At the end of `CalendarSnapshot.init`, after `days = ...`, add:

```swift
            let todayEvents = events
                .filter { calendar.isDate($0.createdAt, inSameDayAs: now) }
                .sorted { lhs, rhs in
                    if lhs.createdAt == rhs.createdAt {
                        return lhs.id.uuidString < rhs.id.uuidString
                    }
                    return lhs.createdAt > rhs.createdAt
                }
            selectedDayEventCount = todayEvents.count
            selectedDayRows = todayEvents.prefix(3).map { SelectedDayRow(event: $0, now: now) }
```

Still inside `CalendarSnapshot`, add this nested type below `Day`:

```swift
        struct SelectedDayRow: Identifiable, Equatable {
            let id: UUID
            let iconName: String
            let title: String
            let statusText: String
            let ageText: String

            init(event: IslandEvent, now: Date) {
                id = event.id
                iconName = event.kind.symbolName
                title = event.title
                statusText = event.status.dashboardDisplayName
                ageText = IslandDashboardSnapshot.relativeAgeText(from: event.createdAt, to: now)
            }
        }
```

Expose the age helper by moving the body of `TaskRow.ageText(from:to:)` into an internal static helper on `IslandDashboardSnapshot`:

```swift
    static func relativeAgeText(from start: Date, to end: Date) -> String {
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
```

Then update `TaskRow.init` to call:

```swift
            ageText = IslandDashboardSnapshot.relativeAgeText(from: event.createdAt, to: now)
```

- [ ] **Step 4: Render selected-day rows in the calendar panel**

In `ubar/Island/IslandCalendarPanel.swift`, replace the hard-coded count `Text("0")` with:

```swift
                    Text("\(snapshot.selectedDayEventCount)")
```

Replace the center empty-state `VStack(spacing: 8) { ... }` with:

```swift
                if snapshot.selectedDayRows.isEmpty {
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
                } else {
                    VStack(spacing: 8) {
                        ForEach(snapshot.selectedDayRows) { row in
                            HStack(spacing: 8) {
                                Image(systemName: row.iconName)
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundStyle(.black)
                                    .frame(width: 24, height: 24)
                                    .background(BooBarTheme.islandGreen, in: RoundedRectangle(cornerRadius: 6))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.title)
                                        .lineLimit(1)
                                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                                    Text("\(row.statusText) · \(row.ageText)")
                                        .lineLimit(1)
                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.58))
                                }

                                Spacer(minLength: 0)
                            }
                            .padding(8)
                            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
```

- [ ] **Step 5: Run task tests and verify pass**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-island-panels-task-1-green -only-testing:ubarTests/IslandDashboardSnapshotTests
```

Expected: PASS for `IslandDashboardSnapshotTests`.

---

### Task 2: Metrics Snapshot And System Display Model

**Files:**
- Create: `ubar/Island/IslandPanelMetricsSnapshot.swift`
- Modify: `ubarTests/IslandDashboardSnapshotTests.swift`

- [ ] **Step 1: Write failing system metrics tests**

Add these tests to `ubarTests/IslandDashboardSnapshotTests.swift`.

```swift
    @Test
    func systemSnapshotFormatsStorageAndNetworkMetrics() {
        let metrics = IslandPanelMetricsSnapshot(
            storageTotalBytes: 500_000_000_000,
            storageAvailableBytes: 125_000_000_000,
            downloadBytesPerSecond: 2_500_000,
            uploadBytesPerSecond: 512_000,
            networkHistory: [0.1, 1.3, -0.2, 0.5],
            appFootprintBytes: 42_000_000,
            appFootprintLimitBytes: 128_000_000
        )

        let snapshot = IslandSystemSnapshot(
            metrics: metrics,
            events: []
        )

        #expect(snapshot.storage.usedPercentText == "75% used")
        #expect(snapshot.storage.usedText == "375 GB")
        #expect(snapshot.storage.availableText == "125 GB")
        #expect(snapshot.storage.totalText == "500 GB")
        #expect(snapshot.storage.appFootprintText == "42 MB / 128 MB")
        #expect(snapshot.network.downloadText == "2.5 MB/s")
        #expect(snapshot.network.uploadText == "512 KB/s")
        #expect(snapshot.network.history == [0.1, 1.0, 0.0, 0.5])
    }

    @Test
    func systemSnapshotBuildsMostUsedRowsFromRecentEvents() {
        let now = Date(timeIntervalSince1970: 1_781_568_000)
        let events = [
            IslandEvent(source: .codex, kind: .task, title: "A", summary: "", createdAt: now.addingTimeInterval(-300)),
            IslandEvent(source: .mail, kind: .mail, title: "B", summary: "", createdAt: now.addingTimeInterval(-120)),
            IslandEvent(source: .codex, kind: .task, title: "C", summary: "", createdAt: now.addingTimeInterval(-60)),
            IslandEvent(source: .webMonitor, kind: .webChange, title: "D", summary: "", createdAt: now.addingTimeInterval(-30)),
            IslandEvent(source: .downloadProgress, kind: .download, title: "E", summary: "", createdAt: now.addingTimeInterval(-10))
        ]

        let snapshot = IslandSystemSnapshot(
            metrics: .empty(capturedAt: now),
            events: events,
            now: now
        )

        #expect(snapshot.usageRows.map(\.title) == ["Codex", "Downloads", "Web"])
        #expect(snapshot.usageRows.first?.detailText == "2 events")
        #expect(snapshot.usageRows.first?.ageText == "1m")
    }
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-island-panels-task-2-red -only-testing:ubarTests/IslandDashboardSnapshotTests/systemSnapshotFormatsStorageAndNetworkMetrics -only-testing:ubarTests/IslandDashboardSnapshotTests/systemSnapshotBuildsMostUsedRowsFromRecentEvents
```

Expected: FAIL because `IslandPanelMetricsSnapshot` and the new `IslandSystemSnapshot` initializer/properties do not exist.

- [ ] **Step 3: Add metrics and system display snapshot**

Create `ubar/Island/IslandPanelMetricsSnapshot.swift`.

```swift
import Foundation

struct IslandPanelMetricsSnapshot: Equatable {
    let storageTotalBytes: Int64
    let storageAvailableBytes: Int64
    let downloadBytesPerSecond: Int64
    let uploadBytesPerSecond: Int64
    let networkHistory: [Double]
    let appFootprintBytes: Int64
    let appFootprintLimitBytes: Int64
    let capturedAt: Date

    init(
        storageTotalBytes: Int64,
        storageAvailableBytes: Int64,
        downloadBytesPerSecond: Int64 = 0,
        uploadBytesPerSecond: Int64 = 0,
        networkHistory: [Double] = [],
        appFootprintBytes: Int64 = 0,
        appFootprintLimitBytes: Int64 = 0,
        capturedAt: Date = .now
    ) {
        self.storageTotalBytes = max(0, storageTotalBytes)
        self.storageAvailableBytes = max(0, min(storageAvailableBytes, storageTotalBytes))
        self.downloadBytesPerSecond = max(0, downloadBytesPerSecond)
        self.uploadBytesPerSecond = max(0, uploadBytesPerSecond)
        self.networkHistory = networkHistory.map { min(1, max(0, $0)) }
        self.appFootprintBytes = max(0, appFootprintBytes)
        self.appFootprintLimitBytes = max(0, appFootprintLimitBytes)
        self.capturedAt = capturedAt
    }

    static func empty(capturedAt: Date = .now) -> IslandPanelMetricsSnapshot {
        IslandPanelMetricsSnapshot(
            storageTotalBytes: 0,
            storageAvailableBytes: 0,
            capturedAt: capturedAt
        )
    }
}

protocol IslandPanelMetricsReading {
    func capture() -> IslandPanelMetricsSnapshot
}

struct LocalIslandPanelMetricsReader: IslandPanelMetricsReading {
    func capture() -> IslandPanelMetricsSnapshot {
        let homePath = NSHomeDirectory()
        let attributes = try? FileManager.default.attributesOfFileSystem(forPath: homePath)
        let total = (attributes?[.systemSize] as? NSNumber)?.int64Value ?? 0
        let available = (attributes?[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        let appFootprint = Int64(ProcessInfo.processInfo.physicalMemory / 1024 / 1024)

        return IslandPanelMetricsSnapshot(
            storageTotalBytes: total,
            storageAvailableBytes: available,
            downloadBytesPerSecond: 0,
            uploadBytesPerSecond: 0,
            networkHistory: Array(repeating: 0, count: 12),
            appFootprintBytes: appFootprint,
            appFootprintLimitBytes: max(appFootprint, 256 * 1_000_000)
        )
    }
}
```

Move `IslandSystemSnapshot` out of `ubar/Island/IslandSystemPanel.swift` into this new file and replace it with:

```swift
struct IslandSystemSnapshot: Equatable {
    let usageRows: [UsageRow]
    let network: Network
    let storage: Storage

    init(
        metrics: IslandPanelMetricsSnapshot,
        events: [IslandEvent],
        now: Date = .now
    ) {
        usageRows = Self.makeUsageRows(events: events, now: now)
        network = Network(
            downloadText: Self.speedText(metrics.downloadBytesPerSecond),
            uploadText: Self.speedText(metrics.uploadBytesPerSecond),
            history: metrics.networkHistory
        )
        storage = Storage(metrics: metrics)
    }

    static func current(events: [IslandEvent] = []) -> IslandSystemSnapshot {
        IslandSystemSnapshot(
            metrics: LocalIslandPanelMetricsReader().capture(),
            events: events
        )
    }

    struct UsageRow: Identifiable, Equatable {
        let id: IslandEvent.Source
        let title: String
        let systemImage: String
        let detailText: String
        let ageText: String
    }

    struct Network: Equatable {
        let downloadText: String
        let uploadText: String
        let history: [Double]
    }

    struct Storage: Equatable {
        let usedPercent: Int
        let usedPercentText: String
        let usedText: String
        let availableText: String
        let totalText: String
        let appFootprintText: String

        init(metrics: IslandPanelMetricsSnapshot) {
            let used = max(0, metrics.storageTotalBytes - metrics.storageAvailableBytes)
            if metrics.storageTotalBytes == 0 {
                usedPercent = 0
            } else {
                usedPercent = Int((Double(used) / Double(metrics.storageTotalBytes) * 100).rounded())
            }
            usedPercentText = "\(usedPercent)% used"
            usedText = IslandSystemSnapshot.byteText(used)
            availableText = IslandSystemSnapshot.byteText(metrics.storageAvailableBytes)
            totalText = IslandSystemSnapshot.byteText(metrics.storageTotalBytes)
            appFootprintText = "\(IslandSystemSnapshot.byteText(metrics.appFootprintBytes)) / \(IslandSystemSnapshot.byteText(metrics.appFootprintLimitBytes))"
        }
    }

    private static func makeUsageRows(events: [IslandEvent], now: Date) -> [UsageRow] {
        let grouped = Dictionary(grouping: events, by: \.source)
        return grouped.map { source, sourceEvents in
            let newest = sourceEvents.map(\.createdAt).max() ?? now
            return UsageRow(
                id: source,
                title: source.systemPanelName,
                systemImage: source.systemPanelIconName,
                detailText: "\(sourceEvents.count) \(sourceEvents.count == 1 ? "event" : "events")",
                ageText: IslandDashboardSnapshot.relativeAgeText(from: newest, to: now)
            )
        }
        .sorted { lhs, rhs in
            let lhsCount = grouped[lhs.id]?.count ?? 0
            let rhsCount = grouped[rhs.id]?.count ?? 0
            if lhsCount == rhsCount {
                let lhsNewest = grouped[lhs.id]?.map(\.createdAt).max() ?? .distantPast
                let rhsNewest = grouped[rhs.id]?.map(\.createdAt).max() ?? .distantPast
                return lhsNewest > rhsNewest
            }
            return lhsCount > rhsCount
        }
        .prefix(3)
        .map(\.self)
    }

    private static func speedText(_ bytesPerSecond: Int64) -> String {
        if bytesPerSecond >= 1_000_000 {
            return String(format: "%.1f MB/s", Double(bytesPerSecond) / 1_000_000)
        }
        return "\(bytesPerSecond / 1_000) KB/s"
    }

    private static func byteText(_ bytes: Int64) -> String {
        if bytes >= 1_000_000_000 {
            return "\(bytes / 1_000_000_000) GB"
        }
        return "\(bytes / 1_000_000) MB"
    }
}

private extension IslandEvent.Source {
    var systemPanelName: String {
        switch self {
        case .fileWatcher:
            "Files"
        case .downloadProgress:
            "Downloads"
        case .clipboard:
            "Clipboard"
        case .codex:
            "Codex"
        case .github:
            "GitHub"
        case .mail:
            "Mail"
        case .webMonitor:
            "Web"
        }
    }

    var systemPanelIconName: String {
        switch self {
        case .fileWatcher:
            "folder"
        case .downloadProgress:
            "arrow.down.circle"
        case .clipboard:
            "doc.on.clipboard"
        case .codex:
            "terminal.fill"
        case .github:
            "chevron.left.forwardslash.chevron.right"
        case .mail:
            "envelope"
        case .webMonitor:
            "globe"
        }
    }
}
```

- [ ] **Step 4: Run task tests and verify pass**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-island-panels-task-2-green -only-testing:ubarTests/IslandDashboardSnapshotTests
```

Expected: PASS for `IslandDashboardSnapshotTests`.

---

### Task 3: Render Dynamic System Panel

**Files:**
- Modify: `ubar/Island/IslandSystemPanel.swift`
- Modify: `ubar/Island/IslandExpandedView.swift`
- Test: `ubarTests/IslandDashboardSnapshotTests.swift`

- [ ] **Step 1: Write failing layout/empty-state test**

Add this test to `ubarTests/IslandDashboardSnapshotTests.swift`.

```swift
    @Test
    func systemSnapshotProvidesFallbackUsageRowsWhenNoEventsExist() {
        let snapshot = IslandSystemSnapshot(metrics: .empty(), events: [])

        #expect(snapshot.usageRows.map(\.title) == ["Codex", "Downloads", "Web"])
        #expect(snapshot.usageRows.allSatisfy { $0.detailText == "0 events" })
    }
```

- [ ] **Step 2: Run test and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-island-panels-task-3-red -only-testing:ubarTests/IslandDashboardSnapshotTests/systemSnapshotProvidesFallbackUsageRowsWhenNoEventsExist
```

Expected: FAIL because empty usage rows are not provided yet.

- [ ] **Step 3: Add fallback usage rows**

In `IslandSystemSnapshot.makeUsageRows`, before returning grouped rows, add:

```swift
        guard !events.isEmpty else {
            return [IslandEvent.Source.codex, .downloadProgress, .webMonitor].map { source in
                UsageRow(
                    id: source,
                    title: source.systemPanelName,
                    systemImage: source.systemPanelIconName,
                    detailText: "0 events",
                    ageText: "0s"
                )
            }
        }
```

- [ ] **Step 4: Render usage, network, and storage snapshot values**

In `ubar/Island/IslandSystemPanel.swift`, remove the old `IslandSystemSnapshot` definition from the top of the file.

Replace the hard-coded Most Used app row:

```swift
                    HStack(spacing: 22) {
                        appIcon("swift", label: "Codex")
                        appIcon("globe", label: "Chrome")
                        appIcon("checkmark.square", label: "Lark Helper")
                    }
```

with:

```swift
                    HStack(spacing: 16) {
                        ForEach(snapshot.usageRows) { row in
                            appIcon(row.systemImage, label: row.title, detail: row.detailText)
                        }
                    }
```

Replace the network text values:

```swift
                            Text("0 KB/s").foregroundStyle(.cyan)
```

with:

```swift
                            Text(snapshot.network.downloadText).foregroundStyle(.cyan)
```

and:

```swift
                            Text("0 KB/s").foregroundStyle(.purple)
```

with:

```swift
                            Text(snapshot.network.uploadText).foregroundStyle(.purple)
```

Replace the network bars:

```swift
                            ForEach(0..<15, id: \.self) { index in
                                RoundedRectangle(cornerRadius: 1)
                                    .fill(index > 11 ? Color.purple : Color.cyan)
                                    .frame(width: 10, height: CGFloat(3 + (index % 4) * 4))
                            }
```

with:

```swift
                            ForEach(Array(snapshot.network.history.enumerated()), id: \.offset) { index, value in
                                RoundedRectangle(cornerRadius: 1)
                                    .fill(index.isMultiple(of: 2) ? Color.cyan : Color.purple)
                                    .frame(width: 10, height: CGFloat(3 + Int(value * 18)))
                            }
```

Replace storage values:

```swift
                    Text("\(snapshot.memoryUsedPercent)% used")
```

with:

```swift
                    Text(snapshot.storage.usedPercentText)
```

Replace:

```swift
                    progressBar(value: Double(snapshot.memoryUsedPercent) / 100)
                    metricRow("Used", "234.36 GB", .green)
                    metricRow("Available", snapshot.diskAvailableText, .cyan)
                    metricRow("BooBar", snapshot.appMemoryText, BooBarTheme.islandGreen)
```

with:

```swift
                    progressBar(value: Double(snapshot.storage.usedPercent) / 100)
                    metricRow("Used", snapshot.storage.usedText, .green)
                    metricRow("Available", snapshot.storage.availableText, .cyan)
                    metricRow("Total", snapshot.storage.totalText, .white.opacity(0.78))
                    metricRow("UBar", snapshot.storage.appFootprintText, BooBarTheme.islandGreen)
```

Update `appIcon` signature:

```swift
    private func appIcon(_ systemImage: String, label: String, detail: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 23, weight: .bold))
                .frame(width: 34, height: 34)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 8))
            Text(detail)
                .foregroundStyle(BooBarTheme.islandGreen)
            Text(label)
                .foregroundStyle(.white.opacity(0.65))
        }
        .frame(width: 58)
        .font(.system(size: 9, weight: .bold, design: .rounded))
    }
```

- [ ] **Step 5: Pass system snapshot from expanded view**

In `ubar/Island/IslandExpandedView.swift`, add:

```swift
    private var systemSnapshot: IslandSystemSnapshot {
        IslandSystemSnapshot.current(events: displayedEvents)
    }
```

Replace both `IslandSystemPanel(snapshot: .current())` calls with:

```swift
                    IslandSystemPanel(snapshot: systemSnapshot)
```

- [ ] **Step 6: Run task tests and build**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-island-panels-task-3-green -only-testing:ubarTests/IslandDashboardSnapshotTests
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-island-panels-task-3-build CODE_SIGNING_ALLOWED=NO
```

Expected: test and build both succeed.

---

### Task 4: Final Verification

**Files:**
- Verify: all files changed in this plan.

- [ ] **Step 1: Run full non-UI test suite**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-island-panels-phase-3-tests -skip-testing:ubarUITests
```

Expected: `** TEST SUCCEEDED **`.

- [ ] **Step 2: Run build verification**

Run:

```bash
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-island-panels-phase-3-build CODE_SIGNING_ALLOWED=NO
```

Expected: `** BUILD SUCCEEDED **`.

- [ ] **Step 3: Final review**

Dispatch a final code reviewer with:

```text
Review the BooBar Island Panels Phase 3 implementation against docs/superpowers/specs/2026-06-17-boobar-island-panels-phase-3-design.md and docs/superpowers/plans/2026-06-17-boobar-island-panels-phase-3.md. Focus on calendar selected-day rows, dynamic weather text, system usage rows, network/storage metrics, production defaults, and test coverage. Report Critical/Important/Minor issues with file paths and line numbers. Do not modify files.
```

Expected: PASS or only non-blocking Minor findings.

## Self-Review

Spec coverage:
- Calendar selected-day count and rows: Task 1.
- Weather text moved to snapshot input: Task 1.
- Metrics reader and display formatting: Task 2.
- Dynamic system panel rendering: Task 3.
- Full verification and review: Task 4.

Placeholder scan:
- No TBD/TODO/implement-later placeholders are present.

Type consistency:
- `IslandPanelMetricsSnapshot`, `IslandPanelMetricsReading`, `LocalIslandPanelMetricsReader`, and `IslandSystemSnapshot` are introduced before later tasks use them.
- `IslandDashboardSnapshot.relativeAgeText(from:to:)` is introduced before calendar/system rows call it.
