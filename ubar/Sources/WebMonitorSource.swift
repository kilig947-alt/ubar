//
//  WebMonitorSource.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

protocol WebPageReading: AnyObject {
    func readPage(at url: URL) throws -> String
}

final class URLSessionWebPageReader: WebPageReading {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func readPage(at url: URL) throws -> String {
        if url.isFileURL {
            return try String(contentsOf: url, encoding: .utf8)
        }

        let semaphore = DispatchSemaphore(value: 0)
        var result: Result<String, Error> = .success("")

        let task = session.dataTask(with: url) { data, _, error in
            defer { semaphore.signal() }

            if let error {
                result = .failure(error)
                return
            }

            let text = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            result = .success(text)
        }
        task.resume()
        semaphore.wait()

        return try result.get()
    }
}

struct WebMonitorSource: EventSource {
    private var pages: [URL]
    private let reader: WebPageReading
    private var baselineHashes: [URL: Int] = [:]

    var name: String { "Web Monitor" }

    init(pages: [URL], reader: WebPageReading = URLSessionWebPageReader()) {
        self.pages = pages
        self.reader = reader
    }

    mutating func updatePages(_ pages: [URL]) {
        self.pages = pages
        baselineHashes = baselineHashes.filter { pages.contains($0.key) }
    }

    mutating func scan() throws -> [IslandEvent] {
        var events: [IslandEvent] = []

        for page in pages {
            let content = try reader.readPage(at: page)
            let hash = content.hashValue

            guard let baselineHash = baselineHashes[page] else {
                baselineHashes[page] = hash
                continue
            }

            guard baselineHash != hash else {
                continue
            }

            baselineHashes[page] = hash
            events.append(
                IslandEvent(
                    source: .webMonitor,
                    kind: .webChange,
                    title: "Web page changed",
                    summary: page.absoluteString,
                    priority: .normal,
                    resourceURL: page
                )
            )
        }

        return events
    }
}
