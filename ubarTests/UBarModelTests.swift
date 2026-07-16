//
//  UBarModelTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct UBarModelTests {
    @Test
    func refreshScansSourcesIntoEventStoreWithoutDuplicatingSeenEvents() throws {
        let model = UBarModel(
            settings: AppSettings(
                watchDownloads: false,
                watchClipboard: true,
                showCodexStatus: false
            ),
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: [
                    ClipboardEntry(text: "https://boobar.app/", createdAt: .now)
                ]),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        try model.refresh()
        try model.refresh()

        #expect(model.eventStore.visibleEvents.count == 1)
        #expect(model.eventStore.visibleEvents.first?.source == .clipboard)
    }

    @Test
    func refreshSkipsDisabledSources() throws {
        let model = UBarModel(
            settings: AppSettings(
                watchDownloads: false,
                watchDownloadProgress: false,
                watchClipboard: false,
                showCodexStatus: false,
                watchedFolders: []
            ),
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: [
                    ClipboardEntry(text: "Hidden clipboard text", createdAt: .now)
                ]),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        try model.refresh()

        #expect(model.eventStore.visibleEvents.isEmpty)
    }

    @Test
    func settingsChangesArePersisted() throws {
        let store = InMemorySettingsStore()
        let model = UBarModel(
            settings: AppSettings(watchDownloads: true),
            settingsStore: store,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        model.settings.watchDownloads = false
        model.settings.watchedFolders = [URL(filePath: "/tmp/ubar-watch")]

        #expect(store.savedSettings?.watchDownloads == false)
        #expect(store.savedSettings?.watchedFolders == [URL(filePath: "/tmp/ubar-watch")])
    }

    @Test
    func startAtLoginChangesUpdateLoginItemController() throws {
        let settingsStore = InMemorySettingsStore()
        let loginItems = RecordingLoginItemController()
        let model = UBarModel(
            settings: AppSettings(startAtLogin: false),
            settingsStore: settingsStore,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore(),
            loginItemController: loginItems
        )

        model.settings.startAtLogin = true
        model.settings.startAtLogin = false

        #expect(loginItems.requests == [true, false])
    }

    @Test
    func unrelatedSettingsChangesDoNotTouchLoginItems() throws {
        let settingsStore = InMemorySettingsStore()
        let loginItems = RecordingLoginItemController()
        let model = UBarModel(
            settings: AppSettings(startAtLogin: false),
            settingsStore: settingsStore,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore(),
            loginItemController: loginItems
        )

        model.settings.watchDownloads = false
        model.addWatchedFolder(URL(filePath: "/tmp/ubar-watch"))

        #expect(loginItems.requests.isEmpty)
    }

    @Test
    func addAndRemoveWatchedFoldersPersistSettings() throws {
        let store = InMemorySettingsStore()
        let model = UBarModel(
            settings: AppSettings(watchDownloads: true, watchedFolders: []),
            settingsStore: store,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )
        let folder = URL(filePath: "/tmp/ubar-folder")

        model.addWatchedFolder(folder)
        model.addWatchedFolder(folder)
        model.removeWatchedFolder(folder)

        #expect(model.settings.watchedFolders.isEmpty)
        #expect(store.savedSettings?.watchedFolders.isEmpty == true)
    }

    @Test
    func addAndRemoveMonitoredPagesUseModelHelpers() throws {
        let store = InMemorySettingsStore()
        let model = UBarModel(
            settings: AppSettings(monitorWebPages: false, monitoredPages: []),
            settingsStore: store,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )
        let page = URL(string: "https://boobar.app/")!

        model.addMonitoredPage(page)
        model.removeMonitoredPage(page)

        #expect(model.settings.monitoredPages.isEmpty)
        #expect(store.savedSettings?.monitorWebPages == true)
    }

    @Test
    func mailFeedURLHelperEnablesMailMonitoring() throws {
        let store = InMemorySettingsStore()
        let model = UBarModel(
            settings: AppSettings(monitorMail: false),
            settingsStore: store,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )
        let feedURL = URL(filePath: "/tmp/mail-feed.json")

        model.setMailFeedURL(feedURL)

        #expect(model.settings.mailFeedURL == feedURL)
        #expect(model.settings.monitorMail)
        #expect(store.savedSettings?.monitorMail == true)
    }

    @Test
    func fileInboxFolderChangesPersistSettingsAndDriveMoveActions() throws {
        let store = InMemorySettingsStore()
        let inbox = URL(filePath: "/tmp/custom-ubar-inbox", directoryHint: .isDirectory)
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: store,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "report.txt",
            summary: "New file",
            resourceURL: URL(filePath: "/tmp/report.txt")
        )

        model.setFileInboxFolder(inbox)
        let action = try #require(model.actions(for: event).first(where: { $0.kind == .moveToInbox }))

        #expect(store.savedSettings?.fileInboxFolder == inbox)
        #expect(action.destinationURL == inbox)
    }

    @Test
    func addAndRemoveMonitoredPagesPersistSettingsAndEnableWebMonitoring() throws {
        let store = InMemorySettingsStore()
        let model = UBarModel(
            settings: AppSettings(monitorWebPages: false, monitoredPages: []),
            settingsStore: store,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )
        let page = URL(string: "https://boobar.app/")!

        model.addMonitoredPage(page)
        model.addMonitoredPage(page)
        model.removeMonitoredPage(page)

        #expect(model.settings.monitorWebPages)
        #expect(model.settings.monitoredPages.isEmpty)
        #expect(store.savedSettings?.monitorWebPages == true)
        #expect(store.savedSettings?.monitoredPages.isEmpty == true)
    }

    @Test
    func addAndRemoveGitHubRepositoriesPersistSettingsAndEnableMonitoringViaHelpers() throws {
        let store = InMemorySettingsStore()
        let model = UBarModel(
            settings: AppSettings(monitorGitHub: false, githubRepositories: []),
            settingsStore: store,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        model.addGitHubRepository("fguby/BooBar")
        model.removeGitHubRepository("FGUBY/BOOBAR")

        #expect(model.settings.githubRepositories.isEmpty)
        #expect(model.settings.monitorGitHub)
        #expect(store.savedSettings?.monitorGitHub == true)
    }

    @Test
    func addAndRemoveGitHubRepositoriesPersistSettingsAndEnableMonitoring() throws {
        let store = InMemorySettingsStore()
        let model = UBarModel(
            settings: AppSettings(monitorGitHub: false, githubRepositories: []),
            settingsStore: store,
            eventHistoryStore: nil,
            fileCardStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        model.addGitHubRepository(" fguby/BooBar ")
        model.addGitHubRepository("FGUBY/BOOBAR")
        model.removeGitHubRepository("fguby/boobar")

        #expect(model.settings.monitorGitHub)
        #expect(model.settings.githubRepositories.isEmpty)
        #expect(store.savedSettings?.monitorGitHub == true)
        #expect(store.savedSettings?.githubRepositories.isEmpty == true)
    }

    @Test
    func addAndRemoveSensitiveFoldersPersistSettings() throws {
        let store = InMemorySettingsStore()
        let model = UBarModel(
            settings: AppSettings(sensitiveFolders: []),
            settingsStore: store,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )
        let folder = URL(filePath: "/tmp/secret", directoryHint: .isDirectory)

        model.addSensitiveFolder(folder)
        model.addSensitiveFolder(folder)
        model.removeSensitiveFolder(folder)

        #expect(model.settings.sensitiveFolders.isEmpty)
        #expect(store.savedSettings?.sensitiveFolders.isEmpty == true)
    }

    @Test
    func loadsAndPersistsEventHistory() throws {
        let historyStore = InMemoryEventHistoryStore(events: [
            IslandEvent(
                source: .codex,
                kind: .task,
                title: "Existing task",
                summary: "Loaded from disk",
                priority: .high
            )
        ])
        let model = UBarModel(
            settings: AppSettings(
                watchDownloads: false,
                watchClipboard: true,
                showCodexStatus: false
            ),
            settingsStore: nil,
            eventHistoryStore: historyStore,
            fileCardStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: [
                    ClipboardEntry(text: "new clipboard", createdAt: .now)
                ]),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        #expect(model.eventStore.events.map(\.title) == ["Existing task"])

        try model.refresh()

        #expect(historyStore.savedEvents?.count == 2)
        #expect(historyStore.savedEvents?.contains(where: { $0.title == "Clipboard text" }) == true)
    }

    @Test
    func clearHistoryActionsPersistUpdatedEvents() {
        let completed = IslandEvent(
            source: .codex,
            kind: .task,
            title: "Done",
            summary: "Completed",
            status: .completed
        )
        let pending = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Pending",
            summary: "Needs action"
        )
        let historyStore = InMemoryEventHistoryStore()
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: historyStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore(events: [completed, pending])
        )

        model.clearResolvedHistory()

        #expect(model.eventStore.events.map(\.id) == [pending.id])
        #expect(historyStore.savedEvents?.map(\.id) == [pending.id])
        #expect(model.runtimeStatus?.title == "History cleared")

        model.clearAllEvents()

        #expect(model.eventStore.events.isEmpty)
        #expect(historyStore.savedEvents?.isEmpty == true)
    }

    @Test
    func settingsSaveFailuresSurfaceRuntimeStatus() {
        let store = FailingSettingsStore(error: TestFailure.settings)
        let model = UBarModel(
            settings: AppSettings(watchDownloads: true),
            settingsStore: store,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        model.settings.watchDownloads = false

        #expect(model.runtimeStatus?.title == "Settings save failed")
    }

    @Test
    func loginItemFailuresSurfaceRuntimeStatusAndDoNotMarkApplied() {
        let loginItems = FailingLoginItemController(error: TestFailure.loginItem)
        let model = UBarModel(
            settings: AppSettings(startAtLogin: false),
            settingsStore: nil,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore(),
            loginItemController: loginItems
        )

        model.settings.startAtLogin = true
        model.settings.startAtLogin = false

        #expect(loginItems.requests == [true])
        #expect(model.runtimeStatus?.title == "Login item update failed")
    }

    @Test
    func eventHistorySaveFailuresSurfaceRuntimeStatus() {
        let historyStore = FailingEventHistoryStore(error: TestFailure.history)
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: historyStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        model.eventStore.add(
            IslandEvent(
                source: .system,
                kind: .reminder,
                title: "Follow up",
                summary: "Check pending signals."
            )
        )

        #expect(model.runtimeStatus?.title == "Event history save failed")
    }

    @Test
    func refreshNowSurfacesScanFailures() {
        let missingFolder = URL(filePath: "/tmp/ubar-missing-\(UUID().uuidString)", directoryHint: .isDirectory)
        let model = UBarModel(
            settings: AppSettings(
                watchDownloads: true,
                watchClipboard: false,
                showCodexStatus: false,
                monitorWebPages: false,
                watchedFolders: [missingFolder]
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: [missingFolder]),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        model.refreshNow()

        #expect(model.runtimeStatus?.title == "Refresh failed")
    }

    @Test
    func refreshNowKeepsSuccessfulSourceEventsWhenAnotherSourceFails() {
        let missingFolder = URL(filePath: "/tmp/ubar-partial-missing-\(UUID().uuidString)", directoryHint: .isDirectory)
        let model = UBarModel(
            settings: AppSettings(
                watchDownloads: true,
                watchClipboard: true,
                showCodexStatus: false,
                monitorWebPages: false,
                watchedFolders: [missingFolder]
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: [missingFolder]),
                clipboard: ClipboardSource(entries: [
                    ClipboardEntry(text: "https://boobar.app/", createdAt: .now)
                ]),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        model.refreshNow()

        #expect(model.eventStore.events.map(\.source) == [.clipboard])
        #expect(model.runtimeStatus?.title == "Some sources failed")
        #expect(model.sourceStatuses[.fileWatcher]?.errorMessage != nil)
        #expect(model.sourceStatuses[.clipboard]?.lastEventCount == 1)
    }

    @Test
    func fileCardsLoadSaveSearchAndRemove() throws {
        let existing = FileCard(
            title: "Existing card",
            summary: "Loaded from disk",
            sourceURL: URL(filePath: "/tmp/existing.pdf"),
            tags: ["pdf"]
        )
        let cardStore = InMemoryFileCardStore(cards: [existing])
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: cardStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Invoice PDF",
            summary: "Finance document from Downloads",
            priority: .high,
            resourceURL: URL(filePath: "/tmp/invoice.pdf")
        )

        try model.saveFileCard(for: event)

        #expect(model.fileCards.count == 2)
        #expect(model.searchFileCards(query: "finance pdf").map(\.title) == ["Invoice PDF"])
        #expect(model.hasFileCard(for: URL(filePath: "/tmp/invoice.pdf")))
        #expect(cardStore.savedCards?.contains(where: { $0.title == "Invoice PDF" }) == true)

        let saved = try #require(model.fileCards.first(where: { $0.title == "Invoice PDF" }))
        model.removeFileCard(saved)

        #expect(!model.hasFileCard(for: URL(filePath: "/tmp/invoice.pdf")))
        #expect(cardStore.savedCards?.contains(where: { $0.id == saved.id }) == false)
    }

    @Test
    func modelRemovesFileCardAction() throws {
        let card = FileCard(
            title: "Invoice",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/invoice.pdf"),
            tags: ["finance"],
            kind: .finance
        )
        let otherCard = FileCard(
            title: "Screenshot",
            summary: "Image file",
            sourceURL: URL(filePath: "/tmp/screenshot.png"),
            tags: ["image"],
            kind: .image
        )
        let store = InMemoryFileCardStore(cards: [card, otherCard])
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: store,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            )
        )

        try model.perform(WorkflowAction(kind: .removeFileCard, title: "Remove card"), for: card)

        #expect(model.fileCards.map(\.id) == [otherCard.id])
        #expect(store.cards.map(\.id) == [otherCard.id])
        #expect(model.runtimeStatus?.title == "File card removed")
    }

    @Test
    func modelUpdatesMovedFileCardAfterAction() throws {
        let oldCard = FileCard(
            title: "Old note",
            summary: "Older file",
            sourceURL: URL(filePath: "/tmp/old.txt"),
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        let card = FileCard(
            title: "Invoice",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/invoice.pdf"),
            tags: ["finance"],
            kind: .finance,
            updatedAt: Date(timeIntervalSince1970: 50)
        )
        let store = InMemoryFileCardStore(cards: [oldCard, card])
        let runner = MovingFileCardActionRunner(
            movedURL: URL(filePath: "/tmp/Inbox/invoice.pdf")
        )
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: store,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            actionRunner: runner
        )
        let action = WorkflowAction(
            kind: .moveFileCardToInbox,
            title: "Move to UBar Inbox",
            destinationURL: URL(filePath: "/tmp/Inbox", directoryHint: .isDirectory)
        )

        try model.perform(action, for: card)

        let movedCard = try #require(model.fileCards.first)
        #expect(movedCard.id == card.id)
        #expect(movedCard.sourceURL == URL(filePath: "/tmp/Inbox/invoice.pdf"))
        #expect(movedCard.originalFolderName == "Inbox")
        #expect(movedCard.updatedAt > oldCard.updatedAt)
        #expect(store.cards.first?.id == card.id)
        #expect(store.cards.first?.sourceURL == URL(filePath: "/tmp/Inbox/invoice.pdf"))
    }

    @Test
    func fileCardStatusSummarizesIndexedCards() {
        let emptyModel = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: InMemoryFileCardStore(cards: []),
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            )
        )
        let card = FileCard(
            title: "Invoice",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/invoice.pdf"),
            tags: ["finance"],
            kind: .finance,
            updatedAt: Date(timeIntervalSince1970: 200)
        )
        let olderCard = FileCard(
            title: "Archive",
            summary: "Old document",
            sourceURL: URL(filePath: "/tmp/archive.pdf"),
            tags: ["document"],
            kind: .document,
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        let singleCardModel = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: InMemoryFileCardStore(cards: [card]),
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            )
        )
        let multiCardModel = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: InMemoryFileCardStore(cards: [olderCard, card]),
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            )
        )

        #expect(emptyModel.fileCardStatusTitle == "No indexed files")
        #expect(emptyModel.fileCardStatusDetail == "Cards appear after watched folders detect files.")
        #expect(singleCardModel.fileCardStatusTitle == "1 indexed file")
        #expect(singleCardModel.fileCardStatusDetail == "Newest: Invoice")
        #expect(multiCardModel.fileCardStatusTitle == "2 indexed files")
        #expect(multiCardModel.fileCardStatusDetail == "Newest: Invoice")
    }

    @Test
    func saveFileCardStoresClassificationMetadata() throws {
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Finance document",
            summary: "Review or archive invoice.pdf · Downloads: 144 KB",
            resourceURL: URL(filePath: "/tmp/Downloads/invoice.pdf")
        )
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: InMemoryFileCardStore(),
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            )
        )

        try model.saveFileCard(for: event)

        let card = try #require(model.fileCards.first)
        #expect(card.kind == .finance)
        #expect(card.originalFolderName == "Downloads")
        #expect(card.suggestedDestinationName == "Finance")
        #expect(card.tags.contains("finance"))
    }

    @Test
    func saveFileCardRefreshesExistingCardMetadata() throws {
        let folder = try ModelTemporaryFolder()
        let fileURL = folder.url.appending(path: "invoice.pdf")
        let fileData = Data("invoice bytes".utf8)
        try fileData.write(to: fileURL)
        let existingID = UUID()
        let oldUpdatedAt = Date(timeIntervalSince1970: 1)
        let existing = FileCard(
            id: existingID,
            title: "Old title",
            summary: "Old summary",
            sourceURL: fileURL.standardizedFileURL,
            tags: ["old"],
            kind: .other,
            fileSize: nil,
            originalFolderName: "OldFolder",
            suggestedDestinationName: "Inbox",
            updatedAt: oldUpdatedAt
        )
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: InMemoryFileCardStore(cards: [existing]),
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            )
        )
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Updated invoice",
            summary: "Finance document from Downloads",
            resourceURL: fileURL
        )

        try model.saveFileCard(for: event)

        #expect(model.fileCards.count == 1)
        let card = try #require(model.fileCards.first)
        #expect(card.id == existingID)
        #expect(card.title == "Updated invoice")
        #expect(card.summary == "Finance document from Downloads")
        #expect(card.tags.contains("finance"))
        #expect(card.tags.contains("pdf"))
        #expect(card.kind == .finance)
        #expect(card.fileSize == fileData.count)
        #expect(card.originalFolderName == folder.url.lastPathComponent)
        #expect(card.suggestedDestinationName == "Finance")
        #expect(card.updatedAt > oldUpdatedAt)
    }

    @Test
    func saveFileCardCapturesActualFileSize() throws {
        let folder = try ModelTemporaryFolder()
        let fileURL = folder.url.appending(path: "notes.txt")
        let fileData = Data("hello file card".utf8)
        try fileData.write(to: fileURL)
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: InMemoryFileCardStore(),
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            )
        )
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Notes",
            summary: "Text document",
            resourceURL: fileURL
        )

        try model.saveFileCard(for: event)

        let card = try #require(model.fileCards.first)
        #expect(card.fileSize == fileData.count)
    }

    @Test
    func refreshAutomaticallyCreatesFileCardsForFileEvents() throws {
        let folder = try ModelTemporaryFolder()
        let fileURL = folder.url.appending(path: "invoice.pdf")
        try Data("invoice".utf8).write(to: fileURL)
        let cardStore = InMemoryFileCardStore()
        let model = UBarModel(
            settings: AppSettings(
                watchDownloads: true,
                watchDownloadProgress: false,
                watchClipboard: false,
                showCodexStatus: false,
                autoCreateFileCards: true,
                watchedFolders: [folder.url]
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: cardStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: [folder.url]),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        try model.refresh()

        #expect(model.eventStore.events.first?.kind == .file)
        #expect(model.fileCards.map { $0.title } == ["Finance document"])
        #expect(cardStore.savedCards?.map { $0.title } == ["Finance document"])
    }

    @Test
    func fileCardSaveFailuresSurfaceRuntimeStatus() {
        let cardStore = FailingFileCardStore(error: TestFailure.fileCard)
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: cardStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Invoice PDF",
            summary: "Finance document",
            resourceURL: URL(filePath: "/tmp/invoice.pdf")
        )

        model.performAction(
            WorkflowAction(kind: .saveFileCard, title: "Save file card"),
            for: event
        )

        #expect(model.runtimeStatus?.title == "Action failed")
    }

    @Test
    func aiAvailabilityStatusReflectsProviderReadiness() {
        let disabledModel = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )
        let readyModel = UBarModel(
            settings: AppSettings(
                aiProvider: AIProviderConfiguration(
                    provider: .openAI,
                    modelName: "gpt-4.1-mini",
                    apiKeyName: "OPENAI_API_KEY",
                    isEnabled: true
                ),
                watchedFolders: []
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        #expect(disabledModel.aiAvailabilityStatus.level == .warning)
        #expect(readyModel.aiAvailabilityStatus.level == .info)
    }

    @Test
    func smartNoteJSONStoreRoundTripsAndMissingFileLoadsEmpty() throws {
        let folder = try ModelTemporaryFolder()
        let fileURL = folder.url.appending(path: "smart-notes.json")
        let store = JSONSmartNoteStore(fileURL: fileURL)
        let note = SmartNote(
            title: "Clipboard JSON",
            body: "{\"ok\":true}",
            sourceKind: .clipboard,
            tags: ["clipboard", "json"],
            createdAt: Date(timeIntervalSince1970: 1_781_568_000),
            updatedAt: Date(timeIntervalSince1970: 1_781_568_000)
        )

        #expect(try store.load().isEmpty)

        try store.save([note])
        let loaded = try store.load()

        #expect(loaded == [note])
    }

    @Test
    func smartNotesSearchesTextTagsSourceAndOrdersDeterministically() {
        let now = Date(timeIntervalSince1970: 1_781_568_000)
        let older = SmartNote(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            title: "Release notes",
            body: "BooBar launch checklist",
            sourceKind: .web,
            sourceURL: URL(string: "https://boobar.app/changelog")!,
            tags: ["web", "boobar.app"],
            createdAt: now.addingTimeInterval(-120),
            updatedAt: now.addingTimeInterval(-120)
        )
        let newer = SmartNote(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
            title: "Invoice reminder",
            body: "Archive the receipt",
            sourceKind: .file,
            sourceURL: URL(filePath: "/tmp/invoice.pdf"),
            tags: ["file", "finance", "pdf"],
            createdAt: now.addingTimeInterval(-60),
            updatedAt: now.addingTimeInterval(-60)
        )

        let notes = [older, newer]

        #expect(notes.searchedSmartNotes(by: "").map(\.title) == ["Invoice reminder", "Release notes"])
        #expect(notes.searchedSmartNotes(by: "receipt finance").map(\.title) == ["Invoice reminder"])
        #expect(notes.searchedSmartNotes(by: "web boobar").map(\.title) == ["Release notes"])
        #expect(notes.searchedSmartNotes(by: "invoice.pdf").map(\.title) == ["Invoice reminder"])
    }

    @Test
    func modelLoadsSearchesAndRemovesSmartNotes() throws {
        let note = SmartNote(
            title: "Existing note",
            body: "Loaded from disk",
            sourceKind: .clipboard,
            tags: ["clipboard"]
        )
        let noteStore = InMemorySmartNoteStore(notes: [note])
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: nil,
            smartNoteStore: noteStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        #expect(model.smartNotes.map(\.title) == ["Existing note"])
        #expect(model.searchSmartNotes(query: "disk").map(\.id) == [note.id])

        model.removeSmartNote(note)

        #expect(model.smartNotes.isEmpty)
        #expect(noteStore.savedNotes?.isEmpty == true)
    }

    @Test
    func refreshAutoCreatesSmartNotesOnlyWhenEnabled() throws {
        let noteStore = InMemorySmartNoteStore()
        let model = UBarModel(
            settings: AppSettings(
                watchDownloads: false,
                watchClipboard: true,
                showCodexStatus: false,
                monitorWebPages: false,
                developerFeatures: DeveloperFeaturePreferences(smartNotes: true)
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: nil,
            smartNoteStore: noteStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: [
                    ClipboardEntry(text: "{\"ok\":true}", createdAt: .now)
                ]),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        try model.refresh()

        #expect(model.smartNotes.map(\.sourceKind) == [.clipboard])
        #expect(model.smartNotes.first?.tags.contains("json") == true)
        #expect(noteStore.savedNotes?.count == 1)
    }

    @Test
    func refreshSkipsSmartNoteAutoCreationWhenDisabled() throws {
        let noteStore = InMemorySmartNoteStore()
        let model = UBarModel(
            settings: AppSettings(
                watchDownloads: false,
                watchClipboard: true,
                showCodexStatus: false,
                developerFeatures: DeveloperFeaturePreferences(smartNotes: false)
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: nil,
            smartNoteStore: noteStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: [
                    ClipboardEntry(text: "save this", createdAt: .now)
                ]),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        try model.refresh()

        #expect(model.smartNotes.isEmpty)
        #expect(noteStore.savedNotes == nil)
    }

    @Test
    func smartNoteAutoCreationDeduplicatesRepeatedEventsAndCoversFileAndWeb() throws {
        let noteStore = InMemorySmartNoteStore()
        let fileURL = URL(filePath: "/tmp/invoice.pdf")
        let webURL = URL(string: "https://boobar.app/")!
        let fileEvent = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Invoice PDF",
            summary: "Finance document",
            resourceURL: fileURL
        )
        let webEvent = IslandEvent(
            source: .webMonitor,
            kind: .webChange,
            title: "BooBar changed",
            summary: "Landing page changed",
            resourceURL: webURL
        )
        let model = UBarModel(
            settings: AppSettings(
                watchDownloads: false,
                watchClipboard: false,
                showCodexStatus: false,
                developerFeatures: DeveloperFeaturePreferences(smartNotes: true)
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: nil,
            smartNoteStore: noteStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        try model.saveSmartNote(for: fileEvent)
        let firstFileNote = try #require(model.smartNotes.first(where: { $0.sourceKind == .file }))
        try model.saveSmartNote(for: fileEvent)
        try model.saveSmartNote(for: webEvent)

        #expect(model.smartNotes.count == 2)
        #expect(model.smartNotes.first(where: { $0.sourceKind == .file })?.id == firstFileNote.id)
        #expect(model.smartNotes.first(where: { $0.sourceKind == .file })?.tags.contains("pdf") == true)
        #expect(model.smartNotes.first(where: { $0.sourceKind == .web })?.tags.contains("boobar.app") == true)
        #expect(noteStore.savedNotes?.count == 2)
    }
}

private final class InMemorySettingsStore: AppSettingsStoring {
    var savedSettings: AppSettings?

    func load() throws -> AppSettings? {
        savedSettings
    }

    func save(_ settings: AppSettings) throws {
        savedSettings = settings
    }
}

private final class RecordingLoginItemController: LoginItemControlling {
    var requests: [Bool] = []

    func setEnabled(_ enabled: Bool) throws {
        requests.append(enabled)
    }
}

private final class InMemoryEventHistoryStore: IslandEventHistoryStoring {
    var events: [IslandEvent]
    var savedEvents: [IslandEvent]?

    init(events: [IslandEvent] = []) {
        self.events = events
    }

    func load() throws -> [IslandEvent] {
        events
    }

    func save(_ events: [IslandEvent]) throws {
        savedEvents = events
    }
}

private enum TestFailure: Error {
    case settings
    case loginItem
    case history
    case fileCard
}

private final class FailingSettingsStore: AppSettingsStoring {
    let error: Error

    init(error: Error) {
        self.error = error
    }

    func load() throws -> AppSettings? {
        nil
    }

    func save(_ settings: AppSettings) throws {
        throw error
    }
}

private final class FailingLoginItemController: LoginItemControlling {
    let error: Error
    var requests: [Bool] = []

    init(error: Error) {
        self.error = error
    }

    func setEnabled(_ enabled: Bool) throws {
        requests.append(enabled)
        throw error
    }
}

private final class FailingEventHistoryStore: IslandEventHistoryStoring {
    let error: Error

    init(error: Error) {
        self.error = error
    }

    func load() throws -> [IslandEvent] {
        []
    }

    func save(_ events: [IslandEvent]) throws {
        throw error
    }
}

private final class InMemoryFileCardStore: FileCardStoring {
    var cards: [FileCard]
    var savedCards: [FileCard]?

    init(cards: [FileCard] = []) {
        self.cards = cards
    }

    func load() throws -> [FileCard] {
        cards
    }

    func save(_ cards: [FileCard]) throws {
        savedCards = cards
        self.cards = cards
    }
}

private final class InMemorySmartNoteStore: SmartNoteStoring {
    var notes: [SmartNote]
    var savedNotes: [SmartNote]?

    init(notes: [SmartNote] = []) {
        self.notes = notes
    }

    func load() throws -> [SmartNote] {
        notes
    }

    func save(_ notes: [SmartNote]) throws {
        savedNotes = notes
        self.notes = notes
    }
}

private final class MovingFileCardActionRunner: WorkflowActionRunning {
    let movedURL: URL

    init(movedURL: URL) {
        self.movedURL = movedURL
    }

    func run(_ action: WorkflowAction, for event: IslandEvent) throws {}

    func run(_ action: WorkflowAction, for card: FileCard) throws -> URL? {
        movedURL
    }
}

private final class FailingFileCardStore: FileCardStoring {
    let error: Error

    init(error: Error) {
        self.error = error
    }

    func load() throws -> [FileCard] {
        []
    }

    func save(_ cards: [FileCard]) throws {
        throw error
    }
}

private struct ModelTemporaryFolder {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "ubar-model-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
