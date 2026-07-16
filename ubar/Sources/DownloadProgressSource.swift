//
//  DownloadProgressSource.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

struct DownloadProgressSource: EventSource {
    let folders: [URL]
    private let reader: DownloadProgressReading
    private var snapshots: [String: DownloadProgressSnapshot] = [:]

    var name: String { "Download Progress" }

    init(
        folders: [URL],
        reader: DownloadProgressReading = FileSystemDownloadProgressReader()
    ) {
        self.folders = folders
        self.reader = reader
    }

    mutating func scan() throws -> [IslandEvent] {
        var events: [IslandEvent] = []
        var currentPaths = Set<String>()

        for folder in folders {
            let candidates = try reader.downloadCandidates(in: folder)
            for candidate in candidates {
                currentPaths.insert(candidate.url.path)
                let previous = snapshots[candidate.url.path]
                snapshots[candidate.url.path] = candidate

                if previous == candidate {
                    continue
                }

                events.append(event(for: candidate, folder: folder, previous: previous))
            }
        }

        snapshots = snapshots.filter { currentPaths.contains($0.key) }
        return events.sorted { $0.createdAt < $1.createdAt }
    }

    private func event(
        for snapshot: DownloadProgressSnapshot,
        folder: URL,
        previous: DownloadProgressSnapshot?
    ) -> IslandEvent {
        let sizeDescription = ByteCountFormatter.string(
            fromByteCount: Int64(snapshot.sizeInBytes),
            countStyle: .file
        )
        let trend: String
        if let previous, snapshot.sizeInBytes > previous.sizeInBytes {
            trend = "growing"
        } else {
            trend = "waiting"
        }

        return IslandEvent(
            source: .downloadProgress,
            kind: .download,
            title: snapshot.displayName,
            summary: "\(folder.lastPathComponent): \(sizeDescription) · \(trend)",
            priority: .normal,
            createdAt: snapshot.modifiedAt,
            resourceURL: snapshot.url
        )
    }
}

protocol DownloadProgressReading {
    func downloadCandidates(in folder: URL) throws -> [DownloadProgressSnapshot]
}

struct DownloadProgressSnapshot: Equatable {
    let url: URL
    let sizeInBytes: Int
    let modifiedAt: Date

    var displayName: String {
        let name = url.lastPathComponent
        for suffix in DownloadProgressSnapshot.inProgressSuffixes where name.hasSuffix(suffix) {
            return String(name.dropLast(suffix.count))
        }
        return name
    }

    static let inProgressSuffixes = [
        ".download",
        ".crdownload",
        ".part",
        ".partial",
        ".tmpdownload"
    ]

    static func isInProgressDownload(_ url: URL) -> Bool {
        let name = url.lastPathComponent.lowercased()
        return inProgressSuffixes.contains { name.hasSuffix($0) }
    }
}

final class FileSystemDownloadProgressReader: DownloadProgressReading {
    func downloadCandidates(in folder: URL) throws -> [DownloadProgressSnapshot] {
        let fileManager = FileManager.default
        let urls = try fileManager.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        )

        return try urls.compactMap { url in
            guard DownloadProgressSnapshot.isInProgressDownload(url) else {
                return nil
            }

            let values = try url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey, .isDirectoryKey])
            guard values.isDirectory != true else {
                return nil
            }

            return DownloadProgressSnapshot(
                url: url,
                sizeInBytes: values.fileSize ?? 0,
                modifiedAt: values.contentModificationDate ?? .now
            )
        }
    }
}
