//
//  CodexTaskSource.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

struct CodexTaskSnapshot: Codable, Equatable {
    enum Status: String, Codable {
        case running
        case waitingForApproval
        case completed
        case failed
    }

    let id: String
    let title: String
    let summary: String
    let status: Status
    let updatedAt: Date
}

struct CodexTaskSource: EventSource {
    private let statusFileURL: URL?
    private var seenSignatures: Set<CodexTaskSignature> = []
    private let decoder: JSONDecoder

    var name: String { "Codex" }

    init(statusFileURL: URL? = CodexTaskSource.defaultStatusFileURL()) {
        self.statusFileURL = statusFileURL
        self.decoder = JSONDecoder()
    }

    mutating func scan() throws -> [IslandEvent] {
        guard let statusFileURL, FileManager.default.fileExists(atPath: statusFileURL.path) else {
            return []
        }

        let data = try Data(contentsOf: statusFileURL)
        let snapshots = try decoder.decode([CodexTaskSnapshot].self, from: data)
        var events: [IslandEvent] = []

        for snapshot in snapshots {
            let signature = CodexTaskSignature(
                id: snapshot.id,
                status: snapshot.status,
                updatedAt: snapshot.updatedAt
            )
            guard seenSignatures.insert(signature).inserted else {
                continue
            }

            guard let event = event(from: snapshot) else {
                continue
            }

            events.append(event)
        }

        return events.sorted { $0.createdAt < $1.createdAt }
    }

    private func event(from snapshot: CodexTaskSnapshot) -> IslandEvent? {
        switch snapshot.status {
        case .waitingForApproval:
            IslandEvent(
                source: .codex,
                kind: .task,
                title: snapshot.title,
                summary: snapshot.summary,
                status: .waitingForConfirmation,
                priority: .urgent,
                createdAt: snapshot.updatedAt
            )
        case .running:
            IslandEvent(
                source: .codex,
                kind: .task,
                title: snapshot.title,
                summary: snapshot.summary,
                priority: .high,
                createdAt: snapshot.updatedAt
            )
        case .failed:
            IslandEvent(
                source: .codex,
                kind: .task,
                title: snapshot.title,
                summary: snapshot.summary,
                priority: .urgent,
                createdAt: snapshot.updatedAt
            )
        case .completed:
            nil
        }
    }

    static func defaultStatusFileURL() -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appending(path: "UBar", directoryHint: .isDirectory)
            .appending(path: "codex-status.json")
    }
}

private struct CodexTaskSignature: Hashable {
    let id: String
    let status: CodexTaskSnapshot.Status
    let updatedAt: Date
}
