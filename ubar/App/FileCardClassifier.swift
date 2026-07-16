//
//  FileCardClassifier.swift
//  ubar
//
//  Created by Codex on 2026/6/17.
//

import Foundation

struct FileCardClassification: Equatable {
    let kind: FileCardKind
    let tags: [String]
    let fileSize: Int?
    let originalFolderName: String
    let suggestedDestinationName: String
}

struct FileCardClassifier {
    func classify(
        sourceURL: URL,
        title: String,
        summary: String,
        fileSize: Int? = nil
    ) -> FileCardClassification {
        let fileName = sourceURL.lastPathComponent.lowercased()
        let pathExtension = sourceURL.pathExtension.lowercased()
        let haystack = [fileName, title.lowercased(), summary.lowercased()].joined(separator: " ")
        let kind: FileCardKind
        let destination: String

        if haystack.contains("invoice") || haystack.contains("receipt") || haystack.contains("finance") {
            kind = .finance
            destination = "Finance"
        } else if ["png", "jpg", "jpeg", "heic", "webp"].contains(pathExtension) {
            kind = .image
            destination = "Images"
        } else if ["zip", "dmg", "pkg"].contains(pathExtension) {
            kind = .archive
            destination = "Packages"
        } else if ["swift", "js", "ts", "py", "json", "md"].contains(pathExtension) {
            kind = .code
            destination = "Code"
        } else if ["pdf", "doc", "docx", "txt", "rtf"].contains(pathExtension) {
            kind = .document
            destination = "Documents"
        } else {
            kind = .other
            destination = "Inbox"
        }

        var tags = Set<String>()
        tags.insert(kind.rawValue)
        if !pathExtension.isEmpty {
            tags.insert(pathExtension)
        }
        if haystack.contains("screenshot") || haystack.contains("capture") {
            tags.insert("screenshot")
        }

        return FileCardClassification(
            kind: kind,
            tags: tags.sorted(),
            fileSize: fileSize,
            originalFolderName: sourceURL.deletingLastPathComponent().lastPathComponent,
            suggestedDestinationName: destination
        )
    }
}
