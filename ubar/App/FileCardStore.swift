//
//  FileCardStore.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

enum FileCardKind: String, Codable, Equatable, CaseIterable {
    case document
    case image
    case archive
    case code
    case finance
    case other

    var displayName: String {
        switch self {
        case .document:
            "Document"
        case .image:
            "Image"
        case .archive:
            "Archive"
        case .code:
            "Code"
        case .finance:
            "Finance"
        case .other:
            "File"
        }
    }
}

struct FileCard: Identifiable, Equatable, Codable {
    let id: UUID
    var title: String
    var summary: String
    var sourceURL: URL
    var tags: [String]
    var kind: FileCardKind
    var fileSize: Int?
    var originalFolderName: String
    var suggestedDestinationName: String
    var createdAt: Date
    var updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case summary
        case sourceURL
        case tags
        case kind
        case fileSize
        case originalFolderName
        case suggestedDestinationName
        case createdAt
        case updatedAt
    }

    init(
        id: UUID = UUID(),
        title: String,
        summary: String,
        sourceURL: URL,
        tags: [String] = [],
        kind: FileCardKind = .other,
        fileSize: Int? = nil,
        originalFolderName: String? = nil,
        suggestedDestinationName: String = "Inbox",
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.sourceURL = sourceURL
        self.tags = tags
        self.kind = kind
        self.fileSize = fileSize
        self.originalFolderName = originalFolderName ?? sourceURL.deletingLastPathComponent().lastPathComponent
        self.suggestedDestinationName = suggestedDestinationName
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        summary = try container.decode(String.self, forKey: .summary)
        sourceURL = try container.decode(URL.self, forKey: .sourceURL)
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        let kindRawValue = try container.decodeIfPresent(String.self, forKey: .kind)
        kind = kindRawValue.flatMap(FileCardKind.init(rawValue:)) ?? .other
        fileSize = try container.decodeIfPresent(Int.self, forKey: .fileSize)
        originalFolderName = try container.decodeIfPresent(String.self, forKey: .originalFolderName)
            ?? sourceURL.deletingLastPathComponent().lastPathComponent
        suggestedDestinationName = try container.decodeIfPresent(String.self, forKey: .suggestedDestinationName) ?? "Inbox"
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    var searchableText: String {
        ([title, summary, sourceURL.path, kind.displayName, originalFolderName, suggestedDestinationName] + tags)
            .joined(separator: " ")
            .lowercased()
    }
}

protocol FileCardStoring: AnyObject {
    func load() throws -> [FileCard]
    func save(_ cards: [FileCard]) throws
}

final class JSONFileCardStore: FileCardStoring {
    private let fileURL: URL
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(
        fileURL: URL = JSONFileCardStore.defaultFileURL(),
        fileManager: FileManager = .default
    ) {
        self.fileURL = fileURL
        self.fileManager = fileManager
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    }

    func load() throws -> [FileCard] {
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return []
        }

        let data = try Data(contentsOf: fileURL)
        return try decoder.decode([FileCard].self, from: data)
    }

    func save(_ cards: [FileCard]) throws {
        let folderURL = fileURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)
        let data = try encoder.encode(cards)
        try data.write(to: fileURL, options: [.atomic])
    }

    static func defaultFileURL() -> URL {
        let supportFolder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.temporaryDirectory
        return supportFolder
            .appending(path: "UBar", directoryHint: .isDirectory)
            .appending(path: "file-cards.json")
    }
}

extension Array where Element == FileCard {
    func searched(by query: String) -> [FileCard] {
        let rawTerms = query
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
        let termGroups = Self.expandedSearchTermGroups(rawTerms)

        guard !termGroups.isEmpty else {
            return sortedByRecentUpdate()
        }

        return compactMap { card -> (card: FileCard, score: Int)? in
            guard termGroups.allSatisfy({ group in
                group.contains { card.searchableText.contains($0) }
            }) else {
                return nil
            }

            return (card, Self.searchScore(for: card, termGroups: termGroups))
        }
        .sorted { lhs, rhs in
            if lhs.score != rhs.score {
                return lhs.score > rhs.score
            }
            return Self.isRankedBefore(lhs.card, rhs.card)
        }
        .map(\.card)
    }

    func sortedByRecentUpdate() -> [FileCard] {
        sorted(by: Self.isRankedBefore)
    }

    nonisolated private static func isRankedBefore(_ lhs: FileCard, _ rhs: FileCard) -> Bool {
        if lhs.updatedAt != rhs.updatedAt {
            return lhs.updatedAt > rhs.updatedAt
        }

        let lhsTitle = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
        if lhsTitle != .orderedSame {
            return lhsTitle == .orderedAscending
        }

        let lhsPath = lhs.sourceURL.path.localizedCaseInsensitiveCompare(rhs.sourceURL.path)
        if lhsPath != .orderedSame {
            return lhsPath == .orderedAscending
        }

        return lhs.id.uuidString < rhs.id.uuidString
    }

    private static func expandedSearchTermGroups(_ terms: [String]) -> [[String]] {
        let stopWords: Set<String> = [
            "a",
            "an",
            "and",
            "card",
            "cards",
            "file",
            "files",
            "find",
            "for",
            "from",
            "in",
            "me",
            "my",
            "of",
            "open",
            "show",
            "the",
            "to"
        ]
        let aliases: [String: [String]] = [
            "bill": ["bill", "invoice", "receipt", "finance"],
            "bills": ["bill", "invoice", "receipt", "finance"],
            "code": ["code", "swift", "js", "ts", "py", "json", "md"],
            "document": ["document", "doc", "pdf", "txt", "md"],
            "documents": ["document", "doc", "pdf", "txt", "md"],
            "finance": ["finance", "invoice", "receipt"],
            "image": ["image", "png", "jpg", "jpeg", "heic", "webp"],
            "images": ["image", "png", "jpg", "jpeg", "heic", "webp"],
            "package": ["package", "zip", "dmg", "pkg"],
            "packages": ["package", "zip", "dmg", "pkg"],
            "photo": ["photo", "image", "png", "jpg", "jpeg", "heic"],
            "photos": ["photo", "image", "png", "jpg", "jpeg", "heic"],
            "picture": ["picture", "image", "png", "jpg", "jpeg", "heic"],
            "pictures": ["picture", "image", "png", "jpg", "jpeg", "heic"],
            "receipt": ["receipt", "finance", "invoice"],
            "receipts": ["receipt", "finance", "invoice"],
            "screenshot": ["screenshot", "image", "png", "jpg", "jpeg"],
            "screenshots": ["screenshot", "image", "png", "jpg", "jpeg"],
            "source": ["source", "code", "swift", "js", "ts", "py", "json"]
        ]

        return terms.compactMap { term -> [String]? in
            guard !stopWords.contains(term) else {
                return nil
            }

            return aliases[term] ?? [term]
        }
    }

    private static func searchScore(for card: FileCard, termGroups: [[String]]) -> Int {
        termGroups.reduce(0) { score, group in
            let best = group.map { term -> Int in
                if card.title.lowercased().contains(term) {
                    return 70
                }
                if card.tags.map({ $0.lowercased() }).contains(term) || card.kind.rawValue == term {
                    return 60
                }
                if card.kind.displayName.lowercased().contains(term) {
                    return 55
                }
                if card.sourceURL.lastPathComponent.lowercased().contains(term) {
                    return 50
                }
                if card.originalFolderName.lowercased().contains(term) {
                    return 45
                }
                if card.suggestedDestinationName.lowercased().contains(term) {
                    return 40
                }
                if card.summary.lowercased().contains(term) {
                    return 30
                }
                if card.sourceURL.path.lowercased().contains(term) {
                    return 20
                }
                return 1
            }.max() ?? 0
            return score + best
        }
    }
}
