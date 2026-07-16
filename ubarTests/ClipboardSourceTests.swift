//
//  ClipboardSourceTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct ClipboardSourceTests {
    @Test
    func scanCreatesClipboardEventForPlainText() throws {
        var source = ClipboardSource(entries: [
            ClipboardEntry(text: "hello world", createdAt: .now)
        ])

        let events = try source.scan()

        #expect(events.count == 1)
        #expect(events.first?.source == .clipboard)
        #expect(events.first?.kind == .clipboard)
        #expect(events.first?.title == "Clipboard text")
        #expect(events.first?.summary.contains("hello world") == true)
    }

    @Test
    func scanClassifiesUrlsAsLinksAndSkipsDuplicates() throws {
        var source = ClipboardSource(entries: [
            ClipboardEntry(text: "https://example.com", createdAt: .now),
            ClipboardEntry(text: "https://example.com", createdAt: .now.addingTimeInterval(1))
        ])

        let events = try source.scan()

        #expect(events.count == 1)
        #expect(events.first?.kind == .clipboard)
        #expect(events.first?.title == "Clipboard link")
        #expect(events.first?.summary.contains("example.com") == true)
    }

    @Test
    func scanMarksSecretLookingClipboardTextUrgent() throws {
        var source = ClipboardSource(entries: [
            ClipboardEntry(text: "api_key = abc123", createdAt: .now)
        ])

        let events = try source.scan()

        #expect(events.first?.title == "Clipboard may contain a secret")
        #expect(events.first?.priority == .urgent)
        #expect(events.first?.summary.contains("Review locally") == true)
    }
}
