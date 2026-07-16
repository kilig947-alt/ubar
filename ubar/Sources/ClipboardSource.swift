//
//  ClipboardSource.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import AppKit
import Foundation

protocol ClipboardReading {
    func currentEntry() -> ClipboardSnapshot?
}

struct ClipboardEntry: Equatable {
    let text: String
    let createdAt: Date
}

struct ClipboardSnapshot: Equatable {
    let text: String
    let changeCount: Int
    let createdAt: Date
}

struct PasteboardClipboardReader: ClipboardReading {
    private let pasteboard: NSPasteboard

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    func currentEntry() -> ClipboardSnapshot? {
        guard let text = pasteboard.string(forType: .string) else {
            return nil
        }

        return ClipboardSnapshot(
            text: text,
            changeCount: pasteboard.changeCount,
            createdAt: .now
        )
    }
}

struct ClipboardSource: EventSource {
    private let entries: [ClipboardEntry]
    private let reader: ClipboardReading?
    private let localRules: LocalRuleEngine
    private var seenPayloads: Set<String> = []
    private var lastChangeCount: Int?

    var name: String { "Clipboard" }

    init(
        entries: [ClipboardEntry] = [],
        localRules: LocalRuleEngine = LocalRuleEngine()
    ) {
        self.entries = entries
        self.reader = nil
        self.localRules = localRules
    }

    init(
        reader: ClipboardReading,
        localRules: LocalRuleEngine = LocalRuleEngine()
    ) {
        self.entries = []
        self.reader = reader
        self.localRules = localRules
    }

    mutating func scan() throws -> [IslandEvent] {
        let entries = entriesToScan()
        var events: [IslandEvent] = []

        for entry in entries {
            let payload = entry.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !payload.isEmpty, seenPayloads.insert(payload).inserted else {
                continue
            }

            let rule = localRules.classifyClipboard(text: payload)
            let summary = [rule.summaryPrefix, String(payload.prefix(120))]
                .compactMap(\.self)
                .joined(separator: " · ")

            events.append(
                IslandEvent(
                    source: .clipboard,
                    kind: .clipboard,
                    title: rule.title,
                    summary: summary,
                    priority: rule.priority,
                    createdAt: entry.createdAt
                )
            )
        }

        return events.sorted { $0.createdAt < $1.createdAt }
    }

    private mutating func entriesToScan() -> [ClipboardEntry] {
        guard let reader else {
            return entries
        }

        guard let snapshot = reader.currentEntry() else {
            return []
        }

        guard lastChangeCount != snapshot.changeCount else {
            return []
        }

        lastChangeCount = snapshot.changeCount
        return [
            ClipboardEntry(text: snapshot.text, createdAt: snapshot.createdAt)
        ]
    }
}
