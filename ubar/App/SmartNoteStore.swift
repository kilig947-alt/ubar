//
//  SmartNoteStore.swift
//  ubar
//
//  Created by Codex on 2026/6/17.
//

import Foundation

struct SmartNote: Identifiable, Equatable, Codable {
    enum SourceKind: String, Codable, Equatable, CaseIterable {
        case clipboard
        case file
        case web

        var displayName: String {
            switch self {
            case .clipboard:
                "Clipboard"
            case .file:
                "File"
            case .web:
                "Web"
            }
        }

        var symbolName: String {
            switch self {
            case .clipboard:
                "doc.on.clipboard"
            case .file:
                "doc.text.magnifyingglass"
            case .web:
                "globe"
            }
        }
    }

    let id: UUID
    var title: String
    var body: String
    var sourceKind: SourceKind
    var sourceURL: URL?
    var tags: [String]
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        body: String,
        sourceKind: SourceKind,
        sourceURL: URL? = nil,
        tags: [String] = [],
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.sourceKind = sourceKind
        self.sourceURL = sourceURL
        self.tags = Self.normalizedTags(tags)
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var searchableText: String {
        ([title, body, sourceKind.displayName, sourceKind.rawValue, sourceURL?.absoluteString, sourceURL?.path] + tags)
            .compactMap(\.self)
            .joined(separator: " ")
            .lowercased()
    }

    var dedupeKey: String {
        [
            sourceKind.rawValue,
            title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            body.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            sourceURL?.standardizedFileURL.absoluteString ?? ""
        ]
        .joined(separator: "|")
    }

    private static func normalizedTags(_ tags: [String]) -> [String] {
        var seen: Set<String> = []
        return tags.compactMap { tag in
            let normalized = tag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !normalized.isEmpty, seen.insert(normalized).inserted else {
                return nil
            }
            return normalized
        }
    }
}

protocol SmartNoteStoring: AnyObject {
    func load() throws -> [SmartNote]
    func save(_ notes: [SmartNote]) throws
}

final class JSONSmartNoteStore: SmartNoteStoring {
    private let fileURL: URL
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(
        fileURL: URL = JSONSmartNoteStore.defaultFileURL(),
        fileManager: FileManager = .default
    ) {
        self.fileURL = fileURL
        self.fileManager = fileManager
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    }

    func load() throws -> [SmartNote] {
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return []
        }

        let data = try Data(contentsOf: fileURL)
        return try decoder.decode([SmartNote].self, from: data)
    }

    func save(_ notes: [SmartNote]) throws {
        let folderURL = fileURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)
        let data = try encoder.encode(notes)
        try data.write(to: fileURL, options: [.atomic])
    }

    static func defaultFileURL() -> URL {
        let supportFolder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.temporaryDirectory
        return supportFolder
            .appending(path: "UBar", directoryHint: .isDirectory)
            .appending(path: "smart-notes.json")
    }
}

extension Array where Element == SmartNote {
    func searchedSmartNotes(by query: String) -> [SmartNote] {
        let terms = query
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)

        guard !terms.isEmpty else {
            return sortedBySmartNoteRecency()
        }

        return filter { note in
            terms.allSatisfy { note.searchableText.contains($0) }
        }
        .sortedBySmartNoteRecency()
    }

    func sortedBySmartNoteRecency() -> [SmartNote] {
        sorted { lhs, rhs in
            if lhs.updatedAt != rhs.updatedAt {
                return lhs.updatedAt > rhs.updatedAt
            }

            let titleComparison = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
            if titleComparison != .orderedSame {
                return titleComparison == .orderedAscending
            }

            return lhs.id.uuidString < rhs.id.uuidString
        }
    }
}
