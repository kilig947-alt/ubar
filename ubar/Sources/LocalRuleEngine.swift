//
//  LocalRuleEngine.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

struct LocalRuleResult: Equatable {
    let title: String
    let summaryPrefix: String?
    let priority: IslandEvent.Priority
}

struct LocalRuleEngine {
    func classifyFile(url: URL) -> LocalRuleResult {
        let fileName = url.lastPathComponent
        let lowercasedName = fileName.lowercased()
        let pathExtension = url.pathExtension.lowercased()

        if lowercasedName.contains("invoice") || lowercasedName.contains("receipt") {
            return LocalRuleResult(
                title: "Finance document",
                summaryPrefix: "Review or archive \(fileName)",
                priority: .high
            )
        }

        if ["png", "jpg", "jpeg", "heic", "webp"].contains(pathExtension) {
            return LocalRuleResult(
                title: "Image ready",
                summaryPrefix: "Inspect or organize \(fileName)",
                priority: .normal
            )
        }

        if ["zip", "dmg", "pkg"].contains(pathExtension) {
            return LocalRuleResult(
                title: "Downloaded package",
                summaryPrefix: "Verify before opening \(fileName)",
                priority: .high
            )
        }

        if ["swift", "js", "ts", "py", "json", "md"].contains(pathExtension) {
            return LocalRuleResult(
                title: "Code file changed",
                summaryPrefix: "Review \(fileName)",
                priority: .normal
            )
        }

        return LocalRuleResult(
            title: fileName,
            summaryPrefix: nil,
            priority: .normal
        )
    }

    func classifyClipboard(text: String) -> LocalRuleResult {
        let payload = text.trimmingCharacters(in: .whitespacesAndNewlines)

        if looksLikeSecret(payload) {
            return LocalRuleResult(
                title: "Clipboard may contain a secret",
                summaryPrefix: "Review locally before sharing",
                priority: .urgent
            )
        }

        if URL(string: payload)?.scheme != nil {
            return LocalRuleResult(
                title: "Clipboard link",
                summaryPrefix: nil,
                priority: .normal
            )
        }

        if looksLikeJSON(payload) {
            return LocalRuleResult(
                title: "Clipboard JSON",
                summaryPrefix: "Format, inspect, or save JSON",
                priority: .normal
            )
        }

        return LocalRuleResult(
            title: "Clipboard text",
            summaryPrefix: nil,
            priority: .normal
        )
    }

    private func looksLikeJSON(_ text: String) -> Bool {
        guard let first = text.first, let last = text.last else {
            return false
        }

        return (first == "{" && last == "}") || (first == "[" && last == "]")
    }

    private func looksLikeSecret(_ text: String) -> Bool {
        let lowercased = text.lowercased()
        let secretMarkers = [
            "api_key",
            "apikey",
            "access_token",
            "secret",
            "bearer ",
            "private_key",
            "password"
        ]

        return secretMarkers.contains { lowercased.contains($0) }
    }
}
