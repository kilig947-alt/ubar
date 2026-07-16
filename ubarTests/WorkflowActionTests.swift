//
//  WorkflowActionTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct WorkflowActionTests {
    @Test
    func plannerCreatesExpectedActionsForClipboardLinks() {
        let event = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Clipboard link",
            summary: "https://boobar.app/"
        )
        let planner = WorkflowActionPlanner()

        let actions = planner.actions(for: event)

        #expect(actions.map(\.kind).contains(.openURL))
        #expect(actions.map(\.kind).contains(.copySummary))
        #expect(actions.map(\.kind).contains(.summarizeWithAI))
        #expect(actions.first(where: { $0.kind == .openURL })?.requiresConfirmation == false)
    }

    @Test
    func plannerCreatesOpenActionForMailLinks() {
        let event = IslandEvent(
            source: .mail,
            kind: .mail,
            title: "Production review",
            summary: "team@example.com · Inbox",
            resourceURL: URL(string: "message://1")
        )
        let planner = WorkflowActionPlanner()

        let actions = planner.actions(for: event)

        #expect(actions.first?.kind == .openURL)
        #expect(actions.first?.title == "Open message")
    }

    @Test
    func plannerRequiresConfirmationForSensitiveFileActions() throws {
        let sensitiveFolder = URL(filePath: "/tmp/secret", directoryHint: .isDirectory)
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "secret.pdf",
            summary: "New file",
            resourceURL: sensitiveFolder.appending(path: "secret.pdf")
        )
        let planner = WorkflowActionPlanner(
            policy: WorkflowSafetyPolicy(sensitiveFolders: [sensitiveFolder])
        )

        let actions = planner.actions(for: event)

        #expect(actions.map(\.kind).contains(.moveToInbox))
        let revealAction = try #require(actions.first(where: { $0.kind == .revealInFinder }))
        #expect(revealAction.requiresConfirmation == true)
        let moveAction = try #require(actions.first(where: { $0.kind == .moveToInbox }))
        #expect(moveAction.requiresConfirmation == true)
    }

    @Test
    func plannerUsesConfiguredFileInboxForMoveActions() throws {
        let inbox = URL(filePath: "/tmp/custom-inbox", directoryHint: .isDirectory)
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "report.pdf",
            summary: "New file",
            resourceURL: URL(filePath: "/tmp/report.pdf")
        )
        let planner = WorkflowActionPlanner(fileInboxURL: inbox)

        let action = try #require(planner.actions(for: event).first(where: { $0.kind == .moveToInbox }))

        #expect(action.destinationURL == inbox)
    }

    @Test
    func plannerCreatesFileCardActionForUnsavedFileEvents() {
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "report.pdf",
            summary: "New file",
            resourceURL: URL(filePath: "/tmp/report.pdf")
        )
        let planner = WorkflowActionPlanner(isFileCardSaved: false)

        let actions = planner.actions(for: event)

        #expect(actions.map(\.kind).contains(.saveFileCard))
    }

    @Test
    func plannerOmitsFileCardActionForSavedFileEvents() {
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "report.pdf",
            summary: "New file",
            resourceURL: URL(filePath: "/tmp/report.pdf")
        )
        let planner = WorkflowActionPlanner(isFileCardSaved: true)

        let actions = planner.actions(for: event)

        #expect(!actions.map(\.kind).contains(.saveFileCard))
    }

    @Test
    func plannerRequiresConfirmationForFileMovesWhenPolicyRequiresIt() throws {
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "report.pdf",
            summary: "New file",
            resourceURL: URL(filePath: "/tmp/downloads/report.pdf")
        )
        let planner = WorkflowActionPlanner(
            policy: WorkflowSafetyPolicy(requireConfirmationBeforeMovingFiles: true)
        )

        let actions = planner.actions(for: event)

        let moveAction = try #require(actions.first(where: { $0.kind == .moveToInbox }))
        let revealAction = try #require(actions.first(where: { $0.kind == .revealInFinder }))
        #expect(moveAction.requiresConfirmation)
        #expect(!revealAction.requiresConfirmation)
    }

    @Test
    func plannerCreatesFileCardRecoveryActions() throws {
        let card = FileCard(
            title: "Invoice",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/invoice.pdf"),
            tags: ["finance"],
            kind: .finance
        )

        let actions = WorkflowActionPlanner().actions(for: card)

        #expect(actions.map(\.kind) == [.openFileCard, .revealFileCard, .moveFileCardToInbox, .removeFileCard])
        #expect(actions.first(where: { $0.kind == .moveFileCardToInbox })?.destinationURL == WorkflowActionPlanner.defaultFileInboxURL())
    }

    @Test
    func plannerRequiresConfirmationForSensitiveFileCardReveal() throws {
        let sensitiveFolder = URL(filePath: "/tmp/private", directoryHint: .isDirectory)
        let card = FileCard(
            title: "Secret invoice",
            summary: "Finance document",
            sourceURL: sensitiveFolder.appending(path: "invoice.pdf")
        )
        let planner = WorkflowActionPlanner(
            policy: WorkflowSafetyPolicy(sensitiveFolders: [sensitiveFolder])
        )

        let revealAction = try #require(planner.actions(for: card).first(where: { $0.kind == .revealFileCard }))

        #expect(revealAction.requiresConfirmation)
    }

    @Test
    func plannerRequiresConfirmationForFileCardMovesWhenPolicyRequiresIt() throws {
        let card = FileCard(
            title: "Invoice",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/invoice.pdf")
        )
        let planner = WorkflowActionPlanner(
            policy: WorkflowSafetyPolicy(requireConfirmationBeforeMovingFiles: true)
        )

        let actions = planner.actions(for: card)

        let moveAction = try #require(actions.first(where: { $0.kind == .moveFileCardToInbox }))
        let revealAction = try #require(actions.first(where: { $0.kind == .revealFileCard }))
        #expect(moveAction.requiresConfirmation)
        #expect(!revealAction.requiresConfirmation)
    }

    @Test
    func modelMarksActionWaitingForConfirmationWhenRequired() throws {
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "secret.pdf",
            summary: "New file",
            resourceURL: URL(filePath: "/tmp/secret/secret.pdf")
        )
        let store = IslandEventStore(events: [event])
        let model = UBarModel(
            settings: AppSettings(
                watchedFolders: [],
                sensitiveFolders: [URL(filePath: "/tmp/secret", directoryHint: .isDirectory)]
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: store,
            actionRunner: RecordingWorkflowActionRunner()
        )
        let action = try #require(model.actions(for: event).first(where: { $0.kind == .revealInFinder }))

        try model.perform(action, for: event)

        #expect(model.eventStore.events.first?.status == .waitingForConfirmation)
    }

    @Test
    func modelCompletesEventAfterSafeActionRuns() throws {
        let event = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Clipboard text",
            summary: "hello"
        )
        let runner = RecordingWorkflowActionRunner()
        let store = IslandEventStore(events: [event])
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: store,
            actionRunner: runner
        )
        let action = try #require(model.actions(for: event).first(where: { $0.kind == .copySummary }))

        try model.perform(action, for: event)

        #expect(runner.performedActions.map(\.id) == [action.id])
        #expect(model.eventStore.events.first?.status == .completed)
    }

    @Test
    func modelSummarizesEventWithAIClient() throws {
        let event = IslandEvent(
            source: .mail,
            kind: .mail,
            title: "Production review",
            summary: "Needs approval"
        )
        let aiClient = RecordingAIClient(summary: "Approve after checking rollout risk.")
        let store = IslandEventStore(events: [event])
        let model = UBarModel(
            settings: AppSettings(
                aiProvider: AIProviderConfiguration(
                    provider: .localServer,
                    modelName: "llama",
                    endpointURL: URL(string: "http://localhost:11434"),
                    isEnabled: true
                ),
                watchedFolders: []
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: store,
            aiClient: aiClient
        )
        let action = try #require(model.actions(for: event).first(where: { $0.kind == .summarizeWithAI }))

        try model.perform(action, for: event)

        #expect(aiClient.requests.map(\.title) == ["Production review"])
        #expect(model.runtimeStatus?.title == "AI summary")
        #expect(model.runtimeStatus?.message == "Approve after checking rollout risk.")
        #expect(model.eventStore.events.first?.status == .completed)
    }

    @Test
    func modelLimitsEventSummaryBeforeCloudAI() throws {
        let longSummary = String(repeating: "x", count: 400)
        let event = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Long clipboard",
            summary: longSummary
        )
        let aiClient = RecordingAIClient(summary: "Short summary.")
        let model = UBarModel(
            settings: AppSettings(
                sendOnlySnippetsToCloudAI: true,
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
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore(events: [event]),
            aiClient: aiClient
        )

        try model.perform(WorkflowAction(kind: .summarizeWithAI, title: "Summarize"), for: event)

        #expect(aiClient.requests.first?.summary.count == 280)
    }

    @Test
    func modelSavesFileCardActionWithoutCallingSystemRunner() throws {
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "report.pdf",
            summary: "Finance document",
            resourceURL: URL(filePath: "/tmp/report.pdf")
        )
        let runner = RecordingWorkflowActionRunner()
        let store = IslandEventStore(events: [event])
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
            ),
            store: store,
            actionRunner: runner
        )
        let action = try #require(model.actions(for: event).first(where: { $0.kind == .saveFileCard }))

        try model.perform(action, for: event)

        #expect(runner.performedActions.isEmpty)
        #expect(model.fileCards.map(\.title) == ["report.pdf"])
        #expect(model.eventStore.events.first?.status == .completed)
    }

    @Test
    func modelRunsConfirmedSensitiveAction() throws {
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "secret.pdf",
            summary: "New file",
            resourceURL: URL(filePath: "/tmp/secret/secret.pdf")
        )
        let runner = RecordingWorkflowActionRunner()
        let store = IslandEventStore(events: [event])
        let model = UBarModel(
            settings: AppSettings(
                watchedFolders: [],
                sensitiveFolders: [URL(filePath: "/tmp/secret", directoryHint: .isDirectory)]
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: store,
            actionRunner: runner
        )
        let action = try #require(model.actions(for: event).first(where: { $0.kind == .revealInFinder }))

        try model.perform(action, for: event)
        try model.perform(action, for: event, confirmed: true)

        #expect(runner.performedActions.map(\.id) == [action.id])
        #expect(model.eventStore.events.first?.status == .completed)
    }

    @Test
    func modelRunsConfirmedSensitiveFileCardAction() throws {
        let card = FileCard(
            title: "secret.pdf",
            summary: "New file",
            sourceURL: URL(filePath: "/tmp/secret/secret.pdf")
        )
        let runner = RecordingWorkflowActionRunner()
        let model = UBarModel(
            settings: AppSettings(
                watchedFolders: [],
                sensitiveFolders: [URL(filePath: "/tmp/secret", directoryHint: .isDirectory)]
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: InMemoryFileCardStore(cards: [card]),
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            actionRunner: runner
        )
        let action = try #require(model.actions(for: card).first(where: { $0.kind == .revealFileCard }))

        try model.perform(action, for: card)
        try model.perform(action, for: card, confirmed: true)

        #expect(runner.performedCardActions.map(\.id) == [action.id])
        #expect(model.runtimeStatus?.title == "Action complete")
    }

    @Test
    func modelSurfacesUnsupportedCardActionsAsFailures() {
        let card = FileCard(
            title: "Invoice",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/invoice.pdf")
        )
        let model = UBarModel(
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
        let action = WorkflowAction(kind: .saveFileCard, title: "Save file card")

        model.performAction(action, for: card)

        #expect(model.runtimeStatus?.title == "Action failed")
    }

    @Test
    func modelPerformActionSurfacesRunnerFailures() throws {
        let event = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Clipboard text",
            summary: "hello"
        )
        let store = IslandEventStore(events: [event])
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: store,
            actionRunner: FailingWorkflowActionRunner()
        )
        let action = try #require(model.actions(for: event).first(where: { $0.kind == .copySummary }))

        model.performAction(action, for: event)

        #expect(model.runtimeStatus?.title == "Action failed")
        #expect(model.eventStore.events.first?.status == .pending)
    }

    @Test
    func systemRunnerMovesFilesWithoutOverwritingExistingInboxItems() throws {
        let folder = try TemporaryFolder()
        let sourceURL = folder.url.appending(path: "report.txt")
        let inboxURL = folder.url.appending(path: "Inbox", directoryHint: .isDirectory)
        let existingURL = inboxURL.appending(path: "report.txt")
        try FileManager.default.createDirectory(at: inboxURL, withIntermediateDirectories: true)
        try Data("new".utf8).write(to: sourceURL)
        try Data("old".utf8).write(to: existingURL)
        let action = WorkflowAction(
            kind: .moveToInbox,
            title: "Move to UBar Inbox",
            destinationURL: inboxURL
        )
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "report.txt",
            summary: "New file",
            resourceURL: sourceURL
        )

        try SystemWorkflowActionRunner(revealsMovedItems: false).run(action, for: event)

        #expect(!FileManager.default.fileExists(atPath: sourceURL.path))
        #expect(try String(contentsOf: existingURL, encoding: .utf8) == "old")
        #expect(try String(contentsOf: inboxURL.appending(path: "report 2.txt"), encoding: .utf8) == "new")
    }

    @Test
    func systemRunnerMovesFileCardAndReturnsDestination() throws {
        let folder = try TemporaryFolder()
        let sourceURL = folder.url.appending(path: "invoice.pdf")
        let inboxURL = folder.url.appending(path: "Inbox", directoryHint: .isDirectory)
        let existingURL = inboxURL.appending(path: "invoice.pdf")
        try FileManager.default.createDirectory(at: inboxURL, withIntermediateDirectories: true)
        try Data("invoice".utf8).write(to: sourceURL)
        try Data("existing".utf8).write(to: existingURL)
        let card = FileCard(
            title: "Invoice",
            summary: "Finance document",
            sourceURL: sourceURL,
            tags: ["finance"],
            kind: .finance
        )
        let action = WorkflowAction(
            kind: .moveFileCardToInbox,
            title: "Move to UBar Inbox",
            destinationURL: inboxURL
        )

        let optionalMovedURL = try SystemWorkflowActionRunner(revealsMovedItems: false).run(action, for: card)
        let movedURL = try #require(optionalMovedURL)

        #expect(movedURL == inboxURL.appending(path: "invoice 2.pdf"))
        #expect(FileManager.default.fileExists(atPath: movedURL.path))
        #expect(try String(contentsOf: existingURL, encoding: .utf8) == "existing")
        #expect(!FileManager.default.fileExists(atPath: sourceURL.path))
    }
}

private final class RecordingWorkflowActionRunner: WorkflowActionRunning {
    var performedActions: [WorkflowAction] = []
    var performedCardActions: [WorkflowAction] = []

    func run(_ action: WorkflowAction, for event: IslandEvent) throws {
        performedActions.append(action)
    }

    func run(_ action: WorkflowAction, for card: FileCard) throws -> URL? {
        performedCardActions.append(action)
        return nil
    }
}

private final class RecordingAIClient: AIClienting {
    var requests: [IslandEvent] = []
    let summary: String

    init(summary: String) {
        self.summary = summary
    }

    func summarize(event: IslandEvent, settings: AppSettings) throws -> String {
        requests.append(event)
        return summary
    }
}

private final class FailingWorkflowActionRunner: WorkflowActionRunning {
    func run(_ action: WorkflowAction, for event: IslandEvent) throws {
        throw ActionFailure.failed
    }

    func run(_ action: WorkflowAction, for card: FileCard) throws -> URL? {
        throw ActionFailure.failed
    }
}

private enum ActionFailure: Error {
    case failed
}

private final class InMemoryFileCardStore: FileCardStoring {
    var cards: [FileCard]

    init(cards: [FileCard] = []) {
        self.cards = cards
    }

    func load() throws -> [FileCard] {
        cards
    }

    func save(_ cards: [FileCard]) throws {
        self.cards = cards
    }
}

private struct TemporaryFolder {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "ubar-workflow-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
