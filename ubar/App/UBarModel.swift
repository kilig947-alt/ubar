//
//  UBarModel.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Combine
import Foundation

final class UBarModel: ObservableObject {
    @Published var settings: AppSettings {
        didSet {
            persistSettings()
        }
    }
    @Published private(set) var runtimeStatus: RuntimeStatus?
    @Published private(set) var sourceStatuses: [IslandEvent.Source: SourceRuntimeStatus] = [:]
    @Published private(set) var fileCards: [FileCard] = []
    @Published private(set) var smartNotes: [SmartNote] = []
    let eventStore: IslandEventStore

    private let settingsStore: AppSettingsStoring?
    private let eventHistoryStore: IslandEventHistoryStoring?
    private let fileCardStore: FileCardStoring?
    private let smartNoteStore: SmartNoteStoring?
    private let actionRunner: WorkflowActionRunning
    private let aiClient: AIClienting
    private let loginItemController: LoginItemControlling
    private var registry: SourceRegistry
    private var refreshTimer: Timer?
    private var lastAppliedStartAtLogin: Bool
    private var cancellables: Set<AnyCancellable> = []

    init(
        settings: AppSettings = AppSettings(),
        settingsStore: AppSettingsStoring? = JSONAppSettingsStore(),
        eventHistoryStore: IslandEventHistoryStoring? = JSONIslandEventHistoryStore(),
        fileCardStore: FileCardStoring? = JSONFileCardStore(),
        smartNoteStore: SmartNoteStoring? = JSONSmartNoteStore(),
        registry: SourceRegistry? = nil,
        store: IslandEventStore = IslandEventStore(),
        actionRunner: WorkflowActionRunning = SystemWorkflowActionRunner(),
        aiClient: AIClienting = ConfiguredAIClient(),
        loginItemController: LoginItemControlling = AppServiceLoginItemController()
    ) {
        var bootStatus: RuntimeStatus?
        let loadedSettings: AppSettings
        do {
            loadedSettings = try settingsStore?.load() ?? settings
        } catch {
            loadedSettings = settings
            bootStatus = .warning("Settings unavailable", message: error.localizedDescription)
        }

        let loadedEvents: [IslandEvent]
        do {
            loadedEvents = try eventHistoryStore?.load() ?? []
        } catch {
            loadedEvents = []
            bootStatus = .warning("Event history unavailable", message: error.localizedDescription)
        }

        let loadedCards: [FileCard]
        do {
            loadedCards = try fileCardStore?.load() ?? []
        } catch {
            loadedCards = []
            bootStatus = .warning("File cards unavailable", message: error.localizedDescription)
        }

        let loadedNotes: [SmartNote]
        do {
            loadedNotes = try smartNoteStore?.load() ?? []
        } catch {
            loadedNotes = []
            bootStatus = .warning("Smart notes unavailable", message: error.localizedDescription)
        }

        self.settingsStore = settingsStore
        self.eventHistoryStore = eventHistoryStore
        self.fileCardStore = fileCardStore
        self.smartNoteStore = smartNoteStore
        self.settings = loadedSettings
        self.runtimeStatus = bootStatus
        self.fileCards = loadedCards.sortedByRecentUpdate()
        self.smartNotes = loadedNotes.sortedBySmartNoteRecency()
        self.eventStore = store
        if !loadedEvents.isEmpty {
            self.eventStore.replaceAll(with: loadedEvents)
        }
        self.actionRunner = actionRunner
        self.aiClient = aiClient
        self.loginItemController = loginItemController
        self.lastAppliedStartAtLogin = loadedSettings.startAtLogin
        self.registry = registry ?? SourceRegistry(
            fileWatcher: FileWatcherSource(folders: loadedSettings.watchedFolders),
            downloadProgress: DownloadProgressSource(folders: loadedSettings.watchedFolders),
            clipboard: ClipboardSource(reader: PasteboardClipboardReader()),
            codex: CodexTaskSource(),
            github: GitHubSource(repositories: loadedSettings.githubRepositories, tokenName: loadedSettings.githubTokenName),
            mail: MailSource(feedURL: loadedSettings.mailFeedURL),
            webMonitor: WebMonitorSource(pages: loadedSettings.monitoredPages)
        )
        self.sourceStatuses = Self.initialSourceStatuses(for: loadedSettings)
        observeEventHistory()
    }

    @discardableResult
    func refresh() throws -> Int {
        let report = registry.scanEnabledSources(settings: settings)
        sourceStatuses.merge(report.statuses) { _, new in new }

        for event in report.events {
            eventStore.add(event)
            autoCreateFileCardIfNeeded(for: event)
            autoCreateSmartNoteIfNeeded(for: event)
        }

        if report.enabledCount > 0, report.failureCount == report.enabledCount {
            throw SourceScanError(messages: report.failureMessages)
        }

        if report.failureCount > 0 {
            runtimeStatus = .warning("Some sources failed", message: report.failureMessages.joined(separator: "\n"))
        }

        return report.events.count
    }

    func refreshNow(reportSuccess: Bool = true) {
        do {
            let scannedCount = try refresh()
            if reportSuccess, runtimeStatus?.level != .warning {
                runtimeStatus = .info("Sources refreshed", message: "\(scannedCount) source events scanned.")
            } else if runtimeStatus?.title == "Refresh failed" {
                runtimeStatus = nil
            }
        } catch {
            runtimeStatus = .error("Refresh failed", message: error.localizedDescription)
        }
    }

    func startRefreshing(every interval: TimeInterval = 5) {
        guard refreshTimer == nil else {
            return
        }

        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.refreshNow(reportSuccess: false)
        }
        refreshTimer?.tolerance = interval * 0.2
    }

    func stopRefreshing() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func actions(for event: IslandEvent) -> [WorkflowAction] {
        WorkflowActionPlanner(
            policy: WorkflowSafetyPolicy(
                sensitiveFolders: settings.sensitiveFolders,
                requireConfirmationBeforeMovingFiles: settings.requireConfirmationBeforeMovingFiles
            ),
            fileInboxURL: settings.fileInboxFolder,
            isFileCardSaved: event.resourceURL.map(hasFileCard(for:)) ?? false
        )
        .actions(for: event)
    }

    func actions(for card: FileCard) -> [WorkflowAction] {
        WorkflowActionPlanner(
            policy: WorkflowSafetyPolicy(
                sensitiveFolders: settings.sensitiveFolders,
                requireConfirmationBeforeMovingFiles: settings.requireConfirmationBeforeMovingFiles
            ),
            fileInboxURL: settings.fileInboxFolder
        )
        .actions(for: card)
    }

    func perform(_ action: WorkflowAction, for event: IslandEvent, confirmed: Bool = false) throws {
        guard !action.requiresConfirmation || confirmed else {
            eventStore.waitForConfirmation(event)
            runtimeStatus = .warning("Confirmation required", message: "\(action.title) needs another click before running.")
            return
        }

        if action.kind == .saveFileCard {
            try saveFileCard(for: event)
        } else if action.kind == .summarizeWithAI {
            try summarizeWithAI(event)
            eventStore.complete(event)
            return
        } else {
            try actionRunner.run(action, for: event)
        }
        eventStore.complete(event)
        runtimeStatus = .info("Action complete", message: action.title)
    }

    func performAction(_ action: WorkflowAction, for event: IslandEvent, confirmed: Bool = false) {
        do {
            try perform(action, for: event, confirmed: confirmed)
        } catch {
            runtimeStatus = .error("Action failed", message: error.localizedDescription)
        }
    }

    func perform(_ action: WorkflowAction, for card: FileCard, confirmed: Bool = false) throws {
        guard !action.requiresConfirmation || confirmed else {
            runtimeStatus = .warning("Confirmation required", message: "\(action.title) needs another click before running.")
            return
        }

        if action.kind == .removeFileCard {
            removeFileCard(card)
            return
        }

        let movedURL = try actionRunner.run(action, for: card)
        if let movedURL, action.kind == .moveFileCardToInbox {
            try updateFileCard(card, movedTo: movedURL)
        }
        runtimeStatus = .info("Action complete", message: action.title)
    }

    func performAction(_ action: WorkflowAction, for card: FileCard, confirmed: Bool = false) {
        do {
            try perform(action, for: card, confirmed: confirmed)
        } catch {
            runtimeStatus = .error("Action failed", message: error.localizedDescription)
        }
    }

    func clearRuntimeStatus() {
        runtimeStatus = nil
    }

    func clearResolvedHistory() {
        eventStore.clearResolved()
        runtimeStatus = .info("History cleared", message: "Completed and dismissed events were removed.")
    }

    func clearAllEvents() {
        eventStore.clearAll()
        runtimeStatus = .info("Events cleared", message: "All event history was removed.")
    }

    var aiAvailabilityStatus: RuntimeStatus {
        settings.aiProvider.isReady
            ? .info("AI ready", message: settings.aiProvider.readinessDescription)
            : .warning("AI unavailable", message: settings.aiProvider.readinessDescription)
    }

    func searchFileCards(query: String) -> [FileCard] {
        fileCards.searched(by: query)
    }

    func searchSmartNotes(query: String) -> [SmartNote] {
        smartNotes.searchedSmartNotes(by: query)
    }

    var fileCardStatusTitle: String {
        switch fileCards.count {
        case 0:
            "No indexed files"
        case 1:
            "1 indexed file"
        default:
            "\(fileCards.count) indexed files"
        }
    }

    var fileCardStatusDetail: String {
        guard let newest = fileCards.first else {
            return "Cards appear after watched folders detect files."
        }
        return "Newest: \(newest.title)"
    }

    func hasFileCard(for url: URL) -> Bool {
        let standardized = url.standardizedFileURL
        return fileCards.contains { $0.sourceURL.standardizedFileURL == standardized }
    }

    func saveFileCard(for event: IslandEvent) throws {
        guard event.kind == .file, let sourceURL = event.resourceURL else {
            throw FileCardError.unsupportedEvent
        }

        let standardizedURL = sourceURL.standardizedFileURL
        let fileSize = (try? sourceURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize
        let classification = FileCardClassifier().classify(
            sourceURL: standardizedURL,
            title: event.title,
            summary: event.summary,
            fileSize: fileSize
        )
        if let index = fileCards.firstIndex(where: { $0.sourceURL.standardizedFileURL == standardizedURL }) {
            fileCards[index].title = event.title
            fileCards[index].summary = event.summary
            fileCards[index].tags = classification.tags
            fileCards[index].kind = classification.kind
            fileCards[index].fileSize = classification.fileSize
            fileCards[index].originalFolderName = classification.originalFolderName
            fileCards[index].suggestedDestinationName = classification.suggestedDestinationName
            fileCards[index].updatedAt = .now
        } else {
            fileCards.append(
                FileCard(
                    title: event.title,
                    summary: event.summary,
                    sourceURL: standardizedURL,
                    tags: classification.tags,
                    kind: classification.kind,
                    fileSize: classification.fileSize,
                    originalFolderName: classification.originalFolderName,
                    suggestedDestinationName: classification.suggestedDestinationName
                )
            )
        }

        fileCards = fileCards.sortedByRecentUpdate()
        try persistFileCards()
    }

    private func autoCreateFileCardIfNeeded(for event: IslandEvent) {
        guard settings.autoCreateFileCards, event.kind == .file, event.resourceURL != nil else {
            return
        }

        do {
            try saveFileCard(for: event)
        } catch {
            runtimeStatus = .warning("File card not saved", message: error.localizedDescription)
        }
    }

    func saveSmartNote(for event: IslandEvent) throws {
        guard let note = SmartNoteFactory().note(from: event) else {
            throw SmartNoteError.unsupportedEvent
        }

        if let index = smartNotes.firstIndex(where: { $0.dedupeKey == note.dedupeKey }) {
            smartNotes[index].title = note.title
            smartNotes[index].body = note.body
            smartNotes[index].sourceURL = note.sourceURL
            smartNotes[index].tags = note.tags
            smartNotes[index].updatedAt = .now
        } else {
            smartNotes.append(note)
        }

        smartNotes = smartNotes.sortedBySmartNoteRecency()
        try persistSmartNotes()
    }

    private func autoCreateSmartNoteIfNeeded(for event: IslandEvent) {
        guard settings.developerFeatures.smartNotes else {
            return
        }

        do {
            try saveSmartNote(for: event)
        } catch SmartNoteError.unsupportedEvent {
        } catch {
            runtimeStatus = .warning("Smart note not saved", message: error.localizedDescription)
        }
    }

    func summarizeWithAI(_ event: IslandEvent) throws {
        let preparedEvent = settings.sendOnlySnippetsToCloudAI ? event.snippetLimited() : event
        let summary = try aiClient.summarize(event: preparedEvent, settings: settings)
        runtimeStatus = .info("AI summary", message: summary)
    }

    func removeFileCard(_ card: FileCard) {
        fileCards.removeAll { $0.id == card.id }
        do {
            try persistFileCards()
            runtimeStatus = .info("File card removed", message: card.title)
        } catch {
            runtimeStatus = .error("File card save failed", message: error.localizedDescription)
        }
    }

    func removeSmartNote(_ note: SmartNote) {
        smartNotes.removeAll { $0.id == note.id }
        do {
            try persistSmartNotes()
            runtimeStatus = .info("Smart note removed", message: note.title)
        } catch {
            runtimeStatus = .error("Smart note save failed", message: error.localizedDescription)
        }
    }

    private func updateFileCard(_ card: FileCard, movedTo movedURL: URL) throws {
        guard let index = fileCards.firstIndex(where: { $0.id == card.id }) else {
            return
        }

        fileCards[index].sourceURL = movedURL.standardizedFileURL
        fileCards[index].originalFolderName = movedURL.deletingLastPathComponent().lastPathComponent
        fileCards[index].updatedAt = .now
        fileCards = fileCards.sortedByRecentUpdate()
        try persistFileCards()
    }

    func addWatchedFolder(_ folder: URL) {
        guard !settings.watchedFolders.contains(folder) else {
            return
        }

        settings.watchedFolders.append(folder)
    }

    func removeWatchedFolder(_ folder: URL) {
        settings.watchedFolders.removeAll { $0 == folder }
    }

    func setFileInboxFolder(_ folder: URL) {
        settings.fileInboxFolder = folder
    }

    func resetFileInboxFolder() {
        settings.fileInboxFolder = AppSettings.defaultFileInboxFolder()
    }

    func addSensitiveFolder(_ folder: URL) {
        guard !settings.sensitiveFolders.contains(folder) else {
            return
        }

        settings.sensitiveFolders.append(folder)
    }

    func removeSensitiveFolder(_ folder: URL) {
        settings.sensitiveFolders.removeAll { $0 == folder }
    }

    func addMonitoredPage(_ page: URL) {
        guard !settings.monitoredPages.contains(page) else {
            return
        }

        settings.monitoredPages.append(page)
        settings.monitorWebPages = true
    }

    func removeMonitoredPage(_ page: URL) {
        settings.monitoredPages.removeAll { $0 == page }
    }

    func addGitHubRepository(_ repository: String) {
        let normalized = repository.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.contains("/"), !settings.githubRepositories.contains(where: {
            $0.caseInsensitiveCompare(normalized) == .orderedSame
        }) else {
            return
        }

        settings.githubRepositories.append(normalized)
        settings.monitorGitHub = true
    }

    func removeGitHubRepository(_ repository: String) {
        settings.githubRepositories.removeAll {
            $0.caseInsensitiveCompare(repository) == .orderedSame
        }
    }

    func setMailFeedURL(_ url: URL) {
        settings.mailFeedURL = url
        settings.monitorMail = true
    }

    private func persistSettings() {
        syncSourceStatusEnabledStates()

        do {
            try settingsStore?.save(settings)
        } catch {
            runtimeStatus = .error("Settings save failed", message: error.localizedDescription)
        }

        guard settings.startAtLogin != lastAppliedStartAtLogin else {
            return
        }

        do {
            try loginItemController.setEnabled(settings.startAtLogin)
            lastAppliedStartAtLogin = settings.startAtLogin
        } catch {
            runtimeStatus = .error("Login item update failed", message: error.localizedDescription)
        }
    }

    private func observeEventHistory() {
        eventStore.$events
            .dropFirst()
            .sink { [weak self] events in
                do {
                    try self?.eventHistoryStore?.save(events)
                } catch {
                    self?.runtimeStatus = .error("Event history save failed", message: error.localizedDescription)
                }
            }
            .store(in: &cancellables)
    }

    private func persistFileCards() throws {
        try fileCardStore?.save(fileCards)
    }

    private func persistSmartNotes() throws {
        try smartNoteStore?.save(smartNotes)
    }

    private static func initialSourceStatuses(for settings: AppSettings) -> [IslandEvent.Source: SourceRuntimeStatus] {
        [
            .fileWatcher: SourceRuntimeStatus(
                source: .fileWatcher,
                isEnabled: settings.watchDownloads,
                lastScannedAt: nil,
                lastEventCount: 0,
                errorMessage: nil
            ),
            .downloadProgress: SourceRuntimeStatus(
                source: .downloadProgress,
                isEnabled: settings.watchDownloadProgress,
                lastScannedAt: nil,
                lastEventCount: 0,
                errorMessage: nil
            ),
            .clipboard: SourceRuntimeStatus(
                source: .clipboard,
                isEnabled: settings.watchClipboard,
                lastScannedAt: nil,
                lastEventCount: 0,
                errorMessage: nil
            ),
            .codex: SourceRuntimeStatus(
                source: .codex,
                isEnabled: settings.showCodexStatus,
                lastScannedAt: nil,
                lastEventCount: 0,
                errorMessage: nil
            ),
            .github: SourceRuntimeStatus(
                source: .github,
                isEnabled: settings.monitorGitHub,
                lastScannedAt: nil,
                lastEventCount: 0,
                errorMessage: nil
            ),
            .mail: SourceRuntimeStatus(
                source: .mail,
                isEnabled: settings.monitorMail,
                lastScannedAt: nil,
                lastEventCount: 0,
                errorMessage: nil
            ),
            .webMonitor: SourceRuntimeStatus(
                source: .webMonitor,
                isEnabled: settings.monitorWebPages,
                lastScannedAt: nil,
                lastEventCount: 0,
                errorMessage: nil
            )
        ]
    }

    private func syncSourceStatusEnabledStates() {
        let enabledBySource: [IslandEvent.Source: Bool] = [
            .fileWatcher: settings.watchDownloads,
            .downloadProgress: settings.watchDownloadProgress,
            .clipboard: settings.watchClipboard,
            .codex: settings.showCodexStatus,
            .github: settings.monitorGitHub,
            .mail: settings.monitorMail,
            .webMonitor: settings.monitorWebPages
        ]

        for (source, isEnabled) in enabledBySource {
            var status = sourceStatuses[source] ?? SourceRuntimeStatus(
                source: source,
                isEnabled: isEnabled,
                lastScannedAt: nil,
                lastEventCount: 0,
                errorMessage: nil
            )
            status.isEnabled = isEnabled
            if !isEnabled {
                status.lastScannedAt = nil
                status.lastEventCount = 0
                status.errorMessage = nil
            }
            sourceStatuses[source] = status
        }
    }

    deinit {
        stopRefreshing()
    }
}

enum FileCardError: LocalizedError {
    case unsupportedEvent

    var errorDescription: String? {
        switch self {
        case .unsupportedEvent:
            "Only file events can be saved as file cards."
        }
    }
}

enum SmartNoteError: LocalizedError {
    case unsupportedEvent

    var errorDescription: String? {
        switch self {
        case .unsupportedEvent:
            "Only clipboard, file, and web events can be saved as smart notes."
        }
    }
}

private struct SmartNoteFactory {
    func note(from event: IslandEvent) -> SmartNote? {
        switch (event.source, event.kind) {
        case (.clipboard, .clipboard):
            SmartNote(
                title: event.title,
                body: event.summary,
                sourceKind: .clipboard,
                tags: clipboardTags(for: event)
            )
        case (.fileWatcher, .file):
            SmartNote(
                title: event.title,
                body: event.summary,
                sourceKind: .file,
                sourceURL: event.resourceURL,
                tags: fileTags(for: event)
            )
        case (.webMonitor, .webChange):
            SmartNote(
                title: event.title,
                body: event.summary,
                sourceKind: .web,
                sourceURL: event.resourceURL,
                tags: webTags(for: event)
            )
        default:
            nil
        }
    }

    private func clipboardTags(for event: IslandEvent) -> [String] {
        let text = "\(event.title) \(event.summary)".lowercased()
        var tags = ["clipboard"]
        if text.contains("link") || text.contains("http://") || text.contains("https://") {
            tags.append("link")
        }
        if text.contains("json") || text.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("{") {
            tags.append("json")
        }
        if text.contains("secret") || text.contains("token") || text.contains("password") {
            tags.append("secret")
        }
        return tags
    }

    private func fileTags(for event: IslandEvent) -> [String] {
        var tags = ["file"]
        let extensionTag = event.resourceURL?.pathExtension.lowercased()
        if let extensionTag, !extensionTag.isEmpty {
            tags.append(extensionTag)
        }
        let text = "\(event.title) \(event.summary) \(extensionTag ?? "")".lowercased()
        if text.contains("invoice") || text.contains("receipt") || text.contains("finance") {
            tags.append("finance")
        }
        if ["png", "jpg", "jpeg", "heic", "webp"].contains(extensionTag) {
            tags.append("image")
        }
        if ["swift", "js", "ts", "py", "json", "md"].contains(extensionTag) {
            tags.append("code")
        }
        if ["zip", "dmg", "pkg"].contains(extensionTag) {
            tags.append("package")
        }
        return tags
    }

    private func webTags(for event: IslandEvent) -> [String] {
        var tags = ["web"]
        if let host = event.resourceURL?.host?.lowercased() {
            tags.append(host)
        }
        return tags
    }
}
