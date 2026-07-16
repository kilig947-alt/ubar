//
//  IslandEventHistoryStoreTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct IslandEventHistoryStoreTests {
    @Test
    func jsonHistoryStoreRoundTripsEvents() throws {
        let folder = try TemporaryFolder()
        let store = JSONIslandEventHistoryStore(
            fileURL: folder.url.appending(path: "events.json")
        )
        let event = IslandEvent(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            source: .fileWatcher,
            kind: .file,
            title: "Finance document",
            summary: "Review invoice",
            status: .waitingForConfirmation,
            priority: .high,
            createdAt: Date(timeIntervalSince1970: 1_800_000_000),
            resourceURL: URL(filePath: "/tmp/invoice.pdf")
        )

        try store.save([event])
        let loaded = try store.load()

        #expect(loaded == [event])
    }
}

private struct TemporaryFolder {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "ubar-event-history-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
