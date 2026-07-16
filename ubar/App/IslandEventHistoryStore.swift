//
//  IslandEventHistoryStore.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

protocol IslandEventHistoryStoring: AnyObject {
    func load() throws -> [IslandEvent]
    func save(_ events: [IslandEvent]) throws
}

final class JSONIslandEventHistoryStore: IslandEventHistoryStoring {
    private let fileURL: URL
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(
        fileURL: URL = JSONIslandEventHistoryStore.defaultFileURL(),
        fileManager: FileManager = .default
    ) {
        self.fileURL = fileURL
        self.fileManager = fileManager
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    }

    func load() throws -> [IslandEvent] {
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return []
        }

        let data = try Data(contentsOf: fileURL)
        return try decoder.decode([IslandEvent].self, from: data)
    }

    func save(_ events: [IslandEvent]) throws {
        let folderURL = fileURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)
        let data = try encoder.encode(events)
        try data.write(to: fileURL, options: [.atomic])
    }

    static func defaultFileURL() -> URL {
        let supportFolder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.temporaryDirectory
        return supportFolder
            .appending(path: "UBar", directoryHint: .isDirectory)
            .appending(path: "events.json")
    }
}
