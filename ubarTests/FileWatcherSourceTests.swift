//
//  FileWatcherSourceTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct FileWatcherSourceTests {
    @Test
    func scanCreatesFileEventsForVisibleFiles() throws {
        let folder = try TemporaryFolder()
        let invoiceURL = folder.url.appending(path: "invoice.pdf")
        let hiddenURL = folder.url.appending(path: ".DS_Store")
        try Data("invoice".utf8).write(to: invoiceURL)
        try Data("metadata".utf8).write(to: hiddenURL)

        var source = FileWatcherSource(folders: [folder.url])
        let events = try source.scan()

        #expect(events.count == 1)
        #expect(events.first?.source == .fileWatcher)
        #expect(events.first?.kind == .file)
        #expect(events.first?.title == "Finance document")
        #expect(events.first?.priority == .high)
        let summary = try #require(events.first?.summary)
        #expect(summary.contains("invoice.pdf"))
        #expect(summary.contains("7"), "Expected summary to include file size, got: \(summary)")
    }

    @Test
    func scanDoesNotEmitEventsForFilesAlreadySeenByPathAndModificationDate() throws {
        let folder = try TemporaryFolder()
        let reportURL = folder.url.appending(path: "report.md")
        try Data("hello".utf8).write(to: reportURL)

        var source = FileWatcherSource(folders: [folder.url])
        let firstScan = try source.scan()
        let secondScan = try source.scan()

        #expect(firstScan.count == 1)
        #expect(secondScan.isEmpty)
    }
}

private struct TemporaryFolder {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "ubar-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
