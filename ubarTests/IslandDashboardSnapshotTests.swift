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

    @Test
    func calendarSnapshotFormatsTitlesInInjectedTimeZone() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let now = Date(timeIntervalSince1970: 1_798_769_100)
        let snapshot = IslandDashboardSnapshot(
            events: [],
            settings: AppSettings(),
            calendar: calendar,
            now: now
        )

        #expect(snapshot.calendar.monthTitle == "December")
        #expect(snapshot.calendar.dayTitle == "Thursday")
        #expect(snapshot.calendar.yearTitle == "2026")
        #expect(snapshot.calendar.dateTitle == "2026-12-31")
    }

    @Test
    func calendarSnapshotFormatsYearFromInjectedDate() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        var components = DateComponents()
        components.calendar = calendar
        components.timeZone = calendar.timeZone
        components.year = 2027
        components.month = 1
        components.day = 2
        let now = components.date!
        let snapshot = IslandDashboardSnapshot(
            events: [],
            settings: AppSettings(),
            calendar: calendar,
            now: now
        )

        #expect(snapshot.calendar.yearTitle == "2027")
    }

    @Test
    func calendarSnapshotSummarizesEventsForToday() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_781_611_200)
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
    func calendarSnapshotDefaultsWeatherTextToReferenceHeader() {
        let snapshot = IslandDashboardSnapshot(
            events: [],
            settings: AppSettings()
        )

        #expect(snapshot.weatherText == "☁ Hangzhou 30°C H65% W2")
    }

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
    func shellSnapshotCompactsMultiWordWeatherLocations() {
        let snapshot = IslandShellSnapshot(
            events: [],
            settings: AppSettings(
                islandAppearance: IslandAppearancePreferences(textDisplayMode: .compact)
            ),
            weatherText: "☀ New York 26°C H92% W13"
        )

        #expect(snapshot.compactWeatherText == "☀ 26°C H92% W13")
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

    @Test
    func calendarSnapshotCapsSelectedDayRowsAtThree() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_781_611_200)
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

    @Test
    func calendarSnapshotPreservesInputOrderForSameTimestampSelectedRows() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_781_611_200)
        let createdAt = now.addingTimeInterval(-60)
        let first = IslandEvent(
            source: .codex,
            kind: .task,
            title: "First same-time task",
            summary: "Running.",
            createdAt: createdAt
        )
        let second = IslandEvent(
            source: .mail,
            kind: .mail,
            title: "Second same-time task",
            summary: "Waiting.",
            createdAt: createdAt
        )

        let snapshot = IslandDashboardSnapshot(
            events: [first, second],
            settings: AppSettings(),
            calendar: calendar,
            now: now
        )

        #expect(snapshot.calendar.selectedDayRows.map(\.id) == [first.id, second.id])
    }

    @Test
    func calendarPanelMonthGridFitsInsideLeftCard() {
        let actualGridWidth = IslandCalendarPanel.layout.dayCellWidth * 7
            + IslandCalendarPanel.layout.dayColumnSpacing * 6

        #expect(actualGridWidth == IslandCalendarPanel.layout.monthGridWidth)
        #expect(actualGridWidth <= IslandCalendarPanel.layout.leftCardContentWidth)
    }

    @Test
    func systemPanelLayoutFitsDefaultExpandedIslandContentWidth() {
        let availableContentWidth = IslandAppearancePreferences().maximumPanelWidth - 36

        #expect(IslandSystemPanel.layout.contentWidth <= availableContentWidth)
    }

    @Test
    func modulesPanelLayoutFitsDefaultExpandedIslandContentWidth() {
        let availableContentWidth = IslandAppearancePreferences().maximumPanelWidth - 36

        #expect(IslandModulesPanel.layout.contentWidth <= availableContentWidth)
        #expect(IslandModulesPanel.layout.cardWidth * 2 + IslandModulesPanel.layout.columnSpacing == IslandModulesPanel.layout.contentWidth)
    }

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

    @Test
    func shellActivityStripFitsMinimumExpandedIslandContentWidth() {
        let availableContentWidth = IslandAppearancePreferences(maximumPanelWidth: 460).maximumPanelWidth - 36

        #expect(IslandShellActivityStrip.layout.contentWidth(forAvailableWidth: availableContentWidth) <= availableContentWidth)
        #expect(
            IslandShellActivityStrip.layout.segmentWidth(forAvailableWidth: availableContentWidth) * 2
            + IslandShellActivityStrip.layout.segmentSpacing
            <= availableContentWidth
        )
    }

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
        #expect(snapshot.network.history == [0.1, 1.0, 0.0, 0.5] + Array(repeating: 0.0, count: 8))
    }

    @Test
    func systemSnapshotNormalizesNetworkHistoryToPanelSampleCount() {
        let metrics = IslandPanelMetricsSnapshot(
            storageTotalBytes: 100,
            storageAvailableBytes: 50,
            networkHistory: Array(repeating: 0.5, count: 20)
        )

        let snapshot = IslandSystemSnapshot(metrics: metrics, events: [])

        #expect(snapshot.network.history.count == IslandSystemSnapshot.networkHistorySampleCount)
        #expect(snapshot.network.history == Array(repeating: 0.5, count: 12))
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

    @Test
    func systemSnapshotOrdersUsageRowsDeterministicallyForFullTies() {
        let now = Date(timeIntervalSince1970: 1_781_568_000)
        let events = [
            IslandEvent(source: .webMonitor, kind: .webChange, title: "Web", summary: "", createdAt: now),
            IslandEvent(source: .downloadProgress, kind: .download, title: "Download", summary: "", createdAt: now),
            IslandEvent(source: .codex, kind: .task, title: "Codex", summary: "", createdAt: now)
        ]

        let snapshot = IslandSystemSnapshot(
            metrics: .empty(capturedAt: now),
            events: events,
            now: now
        )

        #expect(snapshot.usageRows.map(\.title) == ["Codex", "Downloads", "Web"])
    }

    @Test
    func systemSnapshotProvidesFallbackUsageRowsWhenNoEventsExist() {
        let snapshot = IslandSystemSnapshot(metrics: .empty(), events: [])

        #expect(snapshot.usageRows.map(\.title) == ["Codex", "Downloads", "Web"])
        #expect(snapshot.usageRows.allSatisfy { $0.detailText == "0 events" })
    }

    @Test
    func systemSnapshotClampsInvalidMetricValues() {
        let metrics = IslandPanelMetricsSnapshot(
            storageTotalBytes: -1,
            storageAvailableBytes: 50,
            downloadBytesPerSecond: -1,
            uploadBytesPerSecond: -2,
            networkHistory: [-1, 0.25, 2],
            appFootprintBytes: -3,
            appFootprintLimitBytes: -4
        )

        let snapshot = IslandSystemSnapshot(metrics: metrics, events: [])

        #expect(metrics.storageTotalBytes == 0)
        #expect(metrics.storageAvailableBytes == 0)
        #expect(metrics.downloadBytesPerSecond == 0)
        #expect(metrics.uploadBytesPerSecond == 0)
        #expect(metrics.networkHistory == [0.0, 0.25, 1.0])
        #expect(metrics.appFootprintBytes == 0)
        #expect(metrics.appFootprintLimitBytes == 0)
        #expect(snapshot.storage.usedPercentText == "0% used")
        #expect(snapshot.storage.appFootprintText == "0 MB / 0 MB")
    }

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

    @Test
    func taskRowsPreserveInputOrderForEqualPriorityAndTimestamp() {
        let createdAt = Date(timeIntervalSince1970: 1_800_000_000)
        let first = IslandEvent(
            source: .codex,
            kind: .task,
            title: "First",
            summary: "Started first.",
            priority: .normal,
            createdAt: createdAt
        )
        let second = IslandEvent(
            source: .mail,
            kind: .mail,
            title: "Second",
            summary: "Started second.",
            priority: .normal,
            createdAt: createdAt
        )

        let snapshot = IslandDashboardSnapshot(
            events: [first, second],
            settings: AppSettings(),
            now: createdAt
        )

        #expect(snapshot.taskRows.map(\.id) == [first.id, second.id])
    }

    @Test
    func dashboardTabsRespectPanelPreferences() {
        let settings = AppSettings(
            islandPanels: IslandPanelPreferences(
                showsCalendarCard: false,
                showsTerminalStatsCard: false,
                showsGitHubCard: true,
                showsTerminalCard: false
            )
        )

        #expect(IslandDashboardTab.visibleTabs(for: settings).map(\.self) == [.events, .modules])
    }

    @Test
    func modulesTabIsVisibleWhenModulePanelSettingsAreEnabled() {
        var settings = AppSettings()
        settings.islandPanels.showsGitHubCard = false
        settings.islandPanels.showsTerminalCard = false

        #expect(!IslandDashboardTab.visibleTabs(for: settings).contains(.modules))

        settings.islandPanels.showsTerminalCard = true
        #expect(IslandDashboardTab.visibleTabs(for: settings).contains(.modules))
    }

    @Test
    func dashboardTabsIncludeFileCardsWhenCardsExist() {
        let settings = AppSettings()

        #expect(IslandDashboardTab.visibleTabs(for: settings, fileCardCount: 2).contains(.fileCards))
        #expect(!IslandDashboardTab.visibleTabs(for: settings, fileCardCount: 0).contains(.fileCards))
    }

    @Test
    func smartNotesSnapshotFormatsRowsCountsTagsAndEmptyStates() {
        let now = Date(timeIntervalSince1970: 1_781_568_000)
        let notes = [
            SmartNote(
                title: "Clipboard JSON",
                body: "{\"ok\":true}",
                sourceKind: .clipboard,
                tags: ["clipboard", "json"],
                createdAt: now.addingTimeInterval(-120),
                updatedAt: now.addingTimeInterval(-60)
            ),
            SmartNote(
                title: "Invoice PDF",
                body: "Finance document",
                sourceKind: .file,
                sourceURL: URL(filePath: "/tmp/invoice.pdf"),
                tags: ["file", "finance", "pdf"],
                createdAt: now.addingTimeInterval(-240),
                updatedAt: now.addingTimeInterval(-240)
            )
        ]

        let snapshot = SmartNotesSnapshot(notes: notes, query: "", now: now)

        #expect(snapshot.titleText == "2 smart notes")
        #expect(snapshot.emptyMessage == nil)
        #expect(snapshot.rows.map(\.title) == ["Clipboard JSON", "Invoice PDF"])
        #expect(snapshot.rows.first?.sourceText == "Clipboard")
        #expect(snapshot.rows.first?.tagText == "clipboard · json")
        #expect(snapshot.rows.first?.ageText == "1m")

        let filtered = SmartNotesSnapshot(notes: notes, query: "finance", now: now)
        #expect(filtered.titleText == "1 matching note")
        #expect(filtered.rows.map(\.title) == ["Invoice PDF"])

        let empty = SmartNotesSnapshot(notes: [], query: "", now: now)
        #expect(empty.titleText == "No smart notes")
        #expect(empty.emptyMessage == "Smart notes appear after clipboard, file, or web signals.")

        let noMatches = SmartNotesSnapshot(notes: notes, query: "missing", now: now)
        #expect(noMatches.titleText == "No matches")
        #expect(noMatches.emptyMessage == "No notes match missing.")
    }

    @Test
    func smartNotesTabIsVisibleWhenEnabledOrNotesExist() {
        var settings = AppSettings()
        settings.developerFeatures.smartNotes = false

        #expect(!IslandDashboardTab.visibleTabs(for: settings, fileCardCount: 0, smartNoteCount: 0).contains(.smartNotes))
        #expect(IslandDashboardTab.visibleTabs(for: settings, fileCardCount: 0, smartNoteCount: 1).contains(.smartNotes))

        settings.developerFeatures.smartNotes = true
        #expect(IslandDashboardTab.visibleTabs(for: settings, fileCardCount: 0, smartNoteCount: 0).contains(.smartNotes))
    }

    @Test
    func smartNotesPanelLayoutFitsDefaultExpandedIslandContentWidth() {
        let availableContentWidth = IslandAppearancePreferences().maximumPanelWidth - 36

        #expect(SmartNotesDashboardView.layout.contentWidth <= availableContentWidth)
        #expect(SmartNotesDashboardView.layout.rowMinimumHeight >= 68)
    }

    @Test
    func fileCardSearchSnapshotFormatsRowsAndEmptyState() {
        let updatedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let card = FileCard(
            title: "Invoice June",
            summary: "Finance document",
            sourceURL: URL(filePath: "/Users/me/Downloads/invoice-june.pdf"),
            tags: ["finance", "pdf"],
            kind: .finance,
            fileSize: 144_000,
            originalFolderName: "Downloads",
            suggestedDestinationName: "Finance",
            updatedAt: updatedAt
        )

        let snapshot = FileCardSearchSnapshot(
            cards: [card],
            query: "bill",
            now: updatedAt.addingTimeInterval(120)
        )

        #expect(snapshot.title == "1 file card")
        #expect(snapshot.emptyMessage == nil)
        #expect(snapshot.rows.first?.kindText == "Finance")
        #expect(snapshot.rows.first?.sizeText == "144 KB")
        #expect(snapshot.rows.first?.locationText == "Downloads")
        #expect(snapshot.rows.first?.suggestionText == "Move to Finance")
        #expect(snapshot.rows.first?.ageText == "2m")

        let empty = FileCardSearchSnapshot(cards: [], query: "receipt", now: updatedAt)
        #expect(empty.title == "No file cards")
        #expect(empty.emptyMessage == "No saved cards match receipt.")
    }
}

private extension IslandModulesSnapshot {
    func card(_ id: IslandModulesSnapshot.ModuleID) -> IslandModulesSnapshot.ModuleCard? {
        cards.first { $0.id == id }
    }
}
