//
//  DownloadProgressSourceTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct DownloadProgressSourceTests {
    @Test
    func scanCreatesEventsForInProgressDownloadFiles() throws {
        let folder = URL(filePath: "/tmp/downloads", directoryHint: .isDirectory)
        let url = folder.appending(path: "video.mp4.crdownload")
        var source = DownloadProgressSource(
            folders: [folder],
            reader: InMemoryDownloadProgressReader(snapshots: [
                folder: [
                    DownloadProgressSnapshot(
                        url: url,
                        sizeInBytes: 4096,
                        modifiedAt: .now
                    )
                ]
            ])
        )

        let events = try source.scan()

        #expect(events.count == 1)
        #expect(events.first?.source == .downloadProgress)
        #expect(events.first?.kind == .download)
        #expect(events.first?.title == "video.mp4")
        #expect(events.first?.summary.contains("4 KB") == true)
    }

    @Test
    func scanEmitsAgainOnlyWhenDownloadSnapshotChanges() throws {
        let folder = URL(filePath: "/tmp/downloads", directoryHint: .isDirectory)
        let url = folder.appending(path: "archive.zip.download")
        let reader = SequencedDownloadProgressReader(responses: [
            [
                folder: [
                    DownloadProgressSnapshot(url: url, sizeInBytes: 100, modifiedAt: Date(timeIntervalSince1970: 1))
                ]
            ],
            [
                folder: [
                    DownloadProgressSnapshot(url: url, sizeInBytes: 100, modifiedAt: Date(timeIntervalSince1970: 1))
                ]
            ],
            [
                folder: [
                    DownloadProgressSnapshot(url: url, sizeInBytes: 200, modifiedAt: Date(timeIntervalSince1970: 2))
                ]
            ]
        ])
        var source = DownloadProgressSource(folders: [folder], reader: reader)

        let first = try source.scan()
        let second = try source.scan()
        let third = try source.scan()

        #expect(first.count == 1)
        #expect(second.isEmpty)
        #expect(third.count == 1)
    }
}

private struct InMemoryDownloadProgressReader: DownloadProgressReading {
    let snapshots: [URL: [DownloadProgressSnapshot]]

    func downloadCandidates(in folder: URL) throws -> [DownloadProgressSnapshot] {
        snapshots[folder] ?? []
    }
}

private final class SequencedDownloadProgressReader: DownloadProgressReading {
    private var responses: [[URL: [DownloadProgressSnapshot]]]

    init(responses: [[URL: [DownloadProgressSnapshot]]]) {
        self.responses = responses
    }

    func downloadCandidates(in folder: URL) throws -> [DownloadProgressSnapshot] {
        guard !responses.isEmpty else {
            return []
        }

        var current = responses.removeFirst()
        let snapshots = current[folder] ?? []
        current[folder] = snapshots
        return snapshots
    }
}
