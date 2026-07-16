//
//  WorkflowAction.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import AppKit
import Foundation

struct WorkflowAction: Identifiable, Equatable {
    enum Kind: String, Codable {
        case copySummary
        case summarizeWithAI
        case saveFileCard
        case openURL
        case revealInFinder
        case moveToInbox
        case openFileCard
        case revealFileCard
        case moveFileCardToInbox
        case removeFileCard
    }

    let id: UUID
    let kind: Kind
    let title: String
    let requiresConfirmation: Bool
    let destinationURL: URL?

    init(
        id: UUID = UUID(),
        kind: Kind,
        title: String,
        requiresConfirmation: Bool = false,
        destinationURL: URL? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.requiresConfirmation = requiresConfirmation
        self.destinationURL = destinationURL
    }
}

extension WorkflowAction.Kind {
    var symbolName: String {
        switch self {
        case .copySummary:
            "doc.on.doc"
        case .summarizeWithAI:
            "sparkles"
        case .saveFileCard:
            "rectangle.stack.badge.plus"
        case .openURL:
            "arrow.up.forward.app"
        case .revealInFinder:
            "folder"
        case .moveToInbox:
            "tray.and.arrow.down"
        case .openFileCard:
            "arrow.up.forward.app"
        case .revealFileCard:
            "folder"
        case .moveFileCardToInbox:
            "tray.and.arrow.down"
        case .removeFileCard:
            "trash"
        }
    }
}

struct WorkflowSafetyPolicy {
    var sensitiveFolders: [URL]
    var requireConfirmationBeforeMovingFiles: Bool

    init(
        sensitiveFolders: [URL] = [],
        requireConfirmationBeforeMovingFiles: Bool = false
    ) {
        self.sensitiveFolders = sensitiveFolders
        self.requireConfirmationBeforeMovingFiles = requireConfirmationBeforeMovingFiles
    }

    func requiresConfirmation(for url: URL?) -> Bool {
        guard let url else {
            return false
        }

        let standardizedPath = url.standardizedFileURL.path
        return sensitiveFolders.contains { folder in
            let folderPath = folder.standardizedFileURL.path
            return standardizedPath == folderPath || standardizedPath.hasPrefix(folderPath + "/")
        }
    }

    func requiresConfirmationForFileMove(url: URL?) -> Bool {
        requireConfirmationBeforeMovingFiles || requiresConfirmation(for: url)
    }
}

struct WorkflowActionPlanner {
    var policy: WorkflowSafetyPolicy
    var fileInboxURL: URL
    var isFileCardSaved: Bool

    init(
        policy: WorkflowSafetyPolicy = WorkflowSafetyPolicy(),
        fileInboxURL: URL = WorkflowActionPlanner.defaultFileInboxURL(),
        isFileCardSaved: Bool = false
    ) {
        self.policy = policy
        self.fileInboxURL = fileInboxURL
        self.isFileCardSaved = isFileCardSaved
    }

    func actions(for event: IslandEvent) -> [WorkflowAction] {
        var actions = [
            WorkflowAction(kind: .copySummary, title: "Copy summary")
        ]

        if event.kind != .file || event.resourceURL != nil {
            actions.append(
                WorkflowAction(kind: .summarizeWithAI, title: "Summarize")
            )
        }

        if event.kind == .clipboard, URL(string: event.summary)?.scheme != nil {
            actions.insert(
                WorkflowAction(kind: .openURL, title: "Open link"),
                at: 0
            )
        }

        if event.kind == .webChange, event.resourceURL != nil || URL(string: event.summary)?.scheme != nil {
            actions.insert(
                WorkflowAction(kind: .openURL, title: "Open page"),
                at: 0
            )
        }

        if event.kind == .mail, event.resourceURL != nil {
            actions.insert(
                WorkflowAction(kind: .openURL, title: "Open message"),
                at: 0
            )
        }

        if event.kind == .github, event.resourceURL != nil {
            actions.insert(
                WorkflowAction(kind: .openURL, title: "Open GitHub"),
                at: 0
            )
        }

        if event.kind == .file, event.resourceURL != nil {
            if !isFileCardSaved {
                actions.insert(
                    WorkflowAction(kind: .saveFileCard, title: "Save file card"),
                    at: 0
                )
            }

            let sensitiveFileNeedsConfirmation = policy.requiresConfirmation(for: event.resourceURL)
            actions.insert(
                WorkflowAction(
                    kind: .revealInFinder,
                    title: "Reveal in Finder",
                    requiresConfirmation: sensitiveFileNeedsConfirmation
                ),
                at: 0
            )
            actions.insert(
                WorkflowAction(
                    kind: .moveToInbox,
                    title: "Move to UBar Inbox",
                    requiresConfirmation: policy.requiresConfirmationForFileMove(url: event.resourceURL),
                    destinationURL: fileInboxURL
                ),
                at: 0
            )
        }

        return actions
    }

    func actions(for card: FileCard) -> [WorkflowAction] {
        [
            WorkflowAction(kind: .openFileCard, title: "Open file"),
            WorkflowAction(
                kind: .revealFileCard,
                title: "Reveal in Finder",
                requiresConfirmation: policy.requiresConfirmation(for: card.sourceURL)
            ),
            WorkflowAction(
                kind: .moveFileCardToInbox,
                title: "Move to UBar Inbox",
                requiresConfirmation: policy.requiresConfirmationForFileMove(url: card.sourceURL),
                destinationURL: fileInboxURL
            ),
            WorkflowAction(kind: .removeFileCard, title: "Remove card")
        ]
    }

    static func defaultFileInboxURL() -> URL {
        AppSettings.defaultFileInboxFolder()
    }
}

protocol WorkflowActionRunning: AnyObject {
    func run(_ action: WorkflowAction, for event: IslandEvent) throws
    func run(_ action: WorkflowAction, for card: FileCard) throws -> URL?
}

enum WorkflowActionError: LocalizedError, Equatable {
    case unsupportedCardAction(WorkflowAction.Kind)

    var errorDescription: String? {
        switch self {
        case let .unsupportedCardAction(kind):
            "Unsupported file card action: \(kind.rawValue)"
        }
    }
}

final class SystemWorkflowActionRunner: WorkflowActionRunning {
    private let revealsMovedItems: Bool

    init(revealsMovedItems: Bool = true) {
        self.revealsMovedItems = revealsMovedItems
    }

    func run(_ action: WorkflowAction, for event: IslandEvent) throws {
        switch action.kind {
        case .copySummary:
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(event.summary, forType: .string)
        case .summarizeWithAI:
            return
        case .saveFileCard:
            return
        case .openURL:
            guard let url = event.resourceURL ?? URL(string: event.summary) else {
                return
            }
            NSWorkspace.shared.open(url)
        case .revealInFinder:
            guard let url = event.resourceURL else {
                return
            }
            NSWorkspace.shared.activateFileViewerSelecting([url])
        case .moveToInbox:
            guard let sourceURL = event.resourceURL, let destinationFolder = action.destinationURL else {
                return
            }

            let movedURL = try moveFile(sourceURL, toFolder: destinationFolder)
            if revealsMovedItems {
                NSWorkspace.shared.activateFileViewerSelecting([movedURL])
            }
        case .openFileCard, .revealFileCard, .moveFileCardToInbox, .removeFileCard:
            return
        }
    }

    func run(_ action: WorkflowAction, for card: FileCard) throws -> URL? {
        switch action.kind {
        case .openFileCard:
            NSWorkspace.shared.open(card.sourceURL)
            return nil
        case .revealFileCard:
            NSWorkspace.shared.activateFileViewerSelecting([card.sourceURL])
            return nil
        case .moveFileCardToInbox:
            guard let destinationFolder = action.destinationURL else {
                return nil
            }
            let movedURL = try moveFile(card.sourceURL, toFolder: destinationFolder)
            if revealsMovedItems {
                NSWorkspace.shared.activateFileViewerSelecting([movedURL])
            }
            return movedURL
        case .removeFileCard:
            return nil
        default:
            throw WorkflowActionError.unsupportedCardAction(action.kind)
        }
    }

    private func moveFile(_ sourceURL: URL, toFolder destinationFolder: URL) throws -> URL {
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: destinationFolder, withIntermediateDirectories: true)

        let destinationURL = availableDestinationURL(
            in: destinationFolder,
            originalFileName: sourceURL.lastPathComponent,
            fileManager: fileManager
        )
        try fileManager.moveItem(at: sourceURL, to: destinationURL)
        return destinationURL
    }

    private func availableDestinationURL(
        in folder: URL,
        originalFileName: String,
        fileManager: FileManager
    ) -> URL {
        let baseURL = URL(filePath: originalFileName)
        let baseName = baseURL.deletingPathExtension().lastPathComponent
        let pathExtension = baseURL.pathExtension
        var candidate = folder.appending(path: originalFileName)
        var suffix = 2

        while fileManager.fileExists(atPath: candidate.path) {
            let fileName = pathExtension.isEmpty ? "\(baseName) \(suffix)" : "\(baseName) \(suffix).\(pathExtension)"
            candidate = folder.appending(path: fileName)
            suffix += 1
        }

        return candidate
    }
}
