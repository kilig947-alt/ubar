//
//  FileWatcherSource.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

struct FileWatcherSource: EventSource {
    let folders: [URL]
    private let localRules: LocalRuleEngine
    private var seenFiles: Set<FileSignature> = []

    var name: String { "File Watcher" }

    init(
        folders: [URL],
        localRules: LocalRuleEngine = LocalRuleEngine()
    ) {
        self.folders = folders
        self.localRules = localRules
    }

    mutating func scan() throws -> [IslandEvent] {
        let fileManager = FileManager.default
        var events: [IslandEvent] = []

        for folder in folders {
            let urls = try fileManager.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey, .isDirectoryKey],
                options: [.skipsHiddenFiles]
            )

            for url in urls {
                let resourceValues = try url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey, .isDirectoryKey])
                guard resourceValues.isDirectory != true else {
                    continue
                }

                guard let modificationDate = resourceValues.contentModificationDate else {
                    continue
                }

                let signature = FileSignature(path: url.path, modifiedAt: modificationDate)
                guard seenFiles.insert(signature).inserted else {
                    continue
                }

                let sizeDescription = ByteCountFormatter.string(fromByteCount: Int64(resourceValues.fileSize ?? 0), countStyle: .file)
                let rule = localRules.classifyFile(url: url)
                let summary = [rule.summaryPrefix, "\(folder.lastPathComponent): \(sizeDescription)"]
                    .compactMap(\.self)
                    .joined(separator: " · ")
                events.append(
                    IslandEvent(
                        source: .fileWatcher,
                        kind: .file,
                        title: rule.title,
                        summary: summary,
                        priority: rule.priority,
                        createdAt: modificationDate,
                        resourceURL: url
                    )
                )
            }
        }

        return events.sorted { $0.createdAt < $1.createdAt }
    }
}

private struct FileSignature: Hashable {
    let path: String
    let modifiedAt: Date
}
