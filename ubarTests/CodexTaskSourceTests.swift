//
//  CodexTaskSourceTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct CodexTaskSourceTests {
    @Test
    func scanCreatesCodexTaskEventsFromStatusFile() throws {
        let folder = try TemporaryFolder()
        let fileURL = folder.url.appending(path: "codex-status.json")
        let updatedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let items = [
            CodexTaskSnapshot(
                id: "approval-1",
                title: "Approve xcodebuild",
                summary: "A command is waiting for confirmation.",
                status: .waitingForApproval,
                updatedAt: updatedAt
            )
        ]
        let data = try JSONEncoder().encode(items)
        try data.write(to: fileURL)

        var source = CodexTaskSource(statusFileURL: fileURL)
        let events = try source.scan()

        #expect(events.count == 1)
        #expect(events.first?.source == .codex)
        #expect(events.first?.kind == .task)
        #expect(events.first?.status == .waitingForConfirmation)
        #expect(events.first?.priority == .urgent)
        #expect(events.first?.title == "Approve xcodebuild")
    }

    @Test
    func scanDeduplicatesUnchangedTaskSnapshots() throws {
        let folder = try TemporaryFolder()
        let fileURL = folder.url.appending(path: "codex-status.json")
        let items = [
            CodexTaskSnapshot(
                id: "running-1",
                title: "Implement feature",
                summary: "Codex is editing files.",
                status: .running,
                updatedAt: .now
            )
        ]
        try JSONEncoder().encode(items).write(to: fileURL)

        var source = CodexTaskSource(statusFileURL: fileURL)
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
            .appending(path: "ubar-codex-source-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
