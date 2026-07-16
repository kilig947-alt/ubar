//
//  LocalRuleEngineTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct LocalRuleEngineTests {
    @Test
    func classifiesFinanceDocumentsAsHighPriority() {
        let result = LocalRuleEngine().classifyFile(
            url: URL(filePath: "/tmp/invoice-2026.pdf")
        )

        #expect(result.title == "Finance document")
        #expect(result.priority == .high)
        #expect(result.summaryPrefix?.contains("invoice-2026.pdf") == true)
    }

    @Test
    func classifiesSecretClipboardTextAsUrgent() {
        let result = LocalRuleEngine().classifyClipboard(
            text: "Authorization: Bearer abc123"
        )

        #expect(result.title == "Clipboard may contain a secret")
        #expect(result.priority == .urgent)
    }

    @Test
    func classifiesClipboardJSON() {
        let result = LocalRuleEngine().classifyClipboard(
            text: #"{"name":"UBar"}"#
        )

        #expect(result.title == "Clipboard JSON")
        #expect(result.priority == .normal)
    }
}
