//
//  WebMonitorSourceTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct WebMonitorSourceTests {
    @Test
    func scanEmitsEventWhenPageContentChangesAfterBaseline() throws {
        let url = URL(string: "https://boobar.app/")!
        let reader = InMemoryWebPageReader(contents: [
            url: ["initial", "updated"]
        ])
        var source = WebMonitorSource(pages: [url], reader: reader)

        let firstScan = try source.scan()
        let secondScan = try source.scan()

        #expect(firstScan.isEmpty)
        #expect(secondScan.count == 1)
        #expect(secondScan.first?.source == .webMonitor)
        #expect(secondScan.first?.kind == .webChange)
        #expect(secondScan.first?.title == "Web page changed")
        #expect(secondScan.first?.summary.contains("boobar.app") == true)
    }

    @Test
    func scanDoesNotEmitWhenContentIsUnchanged() throws {
        let url = URL(string: "https://example.com/")!
        let reader = InMemoryWebPageReader(contents: [
            url: ["same", "same"]
        ])
        var source = WebMonitorSource(pages: [url], reader: reader)

        _ = try source.scan()
        let secondScan = try source.scan()

        #expect(secondScan.isEmpty)
    }
}

private final class InMemoryWebPageReader: WebPageReading {
    private var contents: [URL: [String]]

    init(contents: [URL: [String]]) {
        self.contents = contents
    }

    func readPage(at url: URL) throws -> String {
        guard var queue = contents[url], !queue.isEmpty else {
            return ""
        }

        let value = queue.removeFirst()
        contents[url] = queue
        return value
    }
}
