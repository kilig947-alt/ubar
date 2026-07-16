//
//  IslandEvent.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

struct IslandEvent: Identifiable, Equatable, Codable {
    enum Source: String, CaseIterable, Codable {
        case fileWatcher
        case downloadProgress
        case clipboard
        case codex
        case github
        case mail
        case webMonitor
        case system

        var displayName: String {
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
            case .system:
                "System"
            }
        }
    }

    enum Kind: String, CaseIterable, Codable {
        case file
        case download
        case clipboard
        case task
        case github
        case mail
        case webChange
        case reminder

        var symbolName: String {
            switch self {
            case .file:
                "doc.text.magnifyingglass"
            case .download:
                "arrow.down.circle"
            case .clipboard:
                "doc.on.clipboard"
            case .task:
                "terminal"
            case .github:
                "chevron.left.forwardslash.chevron.right"
            case .mail:
                "envelope.badge"
            case .webChange:
                "globe"
            case .reminder:
                "bell"
            }
        }
    }

    enum Status: String, CaseIterable, Codable {
        case pending
        case waitingForConfirmation
        case completed
        case dismissed

        var isVisibleInIsland: Bool {
            self == .pending || self == .waitingForConfirmation
        }

        var displayName: String {
            switch self {
            case .pending:
                "Pending"
            case .waitingForConfirmation:
                "Needs confirmation"
            case .completed:
                "Completed"
            case .dismissed:
                "Dismissed"
            }
        }
    }

    enum Priority: Int, CaseIterable, Comparable, Codable {
        case low = 0
        case normal = 1
        case high = 2
        case urgent = 3

        static func < (lhs: Priority, rhs: Priority) -> Bool {
            lhs.rawValue < rhs.rawValue
        }

        var displayName: String {
            switch self {
            case .low:
                "Low"
            case .normal:
                "Normal"
            case .high:
                "High"
            case .urgent:
                "Urgent"
            }
        }
    }

    let id: UUID
    var source: Source
    var kind: Kind
    var title: String
    var summary: String
    var status: Status
    var priority: Priority
    var createdAt: Date
    var resourceURL: URL?

    var fingerprint: String {
        [
            source.rawValue,
            kind.rawValue,
            title,
            summary,
            resourceURL?.standardizedFileURL.absoluteString ?? ""
        ]
        .joined(separator: "|")
    }

    init(
        id: UUID = UUID(),
        source: Source,
        kind: Kind,
        title: String,
        summary: String,
        status: Status = .pending,
        priority: Priority = .normal,
        createdAt: Date = .now,
        resourceURL: URL? = nil
    ) {
        self.id = id
        self.source = source
        self.kind = kind
        self.title = title
        self.summary = summary
        self.status = status
        self.priority = priority
        self.createdAt = createdAt
        self.resourceURL = resourceURL
    }

    func snippetLimited(maxSummaryLength: Int = 280) -> IslandEvent {
        guard summary.count > maxSummaryLength else {
            return self
        }

        var copy = self
        let endIndex = summary.index(summary.startIndex, offsetBy: maxSummaryLength)
        copy.summary = String(summary[..<endIndex])
        return copy
    }
}
