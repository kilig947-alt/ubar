//
//  MailSource.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

struct MailMessageSnapshot: Codable, Equatable {
    let id: String
    let from: String
    let subject: String
    let mailbox: String
    let receivedAt: Date
    let isUnread: Bool
    let preview: String
    let url: URL?

    init(
        id: String,
        from: String,
        subject: String,
        mailbox: String = "Inbox",
        receivedAt: Date,
        isUnread: Bool = true,
        preview: String = "",
        url: URL? = nil
    ) {
        self.id = id
        self.from = from
        self.subject = subject
        self.mailbox = mailbox
        self.receivedAt = receivedAt
        self.isUnread = isUnread
        self.preview = preview
        self.url = url
    }
}

protocol MailMessageReading: AnyObject {
    func unreadMessages(feedURL: URL) throws -> [MailMessageSnapshot]
}

final class JSONMailMessageReader: MailMessageReading {
    private let fileManager: FileManager
    private let decoder: JSONDecoder
    private let allowMissingDefaultFeed: Bool

    init(
        fileManager: FileManager = .default,
        allowMissingDefaultFeed: Bool = true
    ) {
        self.fileManager = fileManager
        self.allowMissingDefaultFeed = allowMissingDefaultFeed
        self.decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }

    func unreadMessages(feedURL: URL) throws -> [MailMessageSnapshot] {
        guard fileManager.fileExists(atPath: feedURL.path) else {
            if allowMissingDefaultFeed && feedURL.standardizedFileURL == AppSettings.defaultMailFeedURL().standardizedFileURL {
                return []
            }

            throw MailSourceError.feedNotFound(feedURL)
        }

        let data = try Data(contentsOf: feedURL)
        let messages = try decoder.decode([MailMessageSnapshot].self, from: data)
        return messages.filter(\.isUnread)
    }
}

struct MailSource: EventSource {
    private var feedURL: URL
    private let reader: MailMessageReading
    private var seenSignatures: Set<MailMessageSignature> = []

    var name: String { "Mail" }

    init(
        feedURL: URL = AppSettings.defaultMailFeedURL(),
        reader: MailMessageReading = JSONMailMessageReader()
    ) {
        self.feedURL = feedURL
        self.reader = reader
    }

    mutating func update(feedURL: URL) {
        guard self.feedURL != feedURL else {
            return
        }

        self.feedURL = feedURL
        seenSignatures.removeAll()
    }

    mutating func scan() throws -> [IslandEvent] {
        let messages = try reader.unreadMessages(feedURL: feedURL)
        var events: [IslandEvent] = []

        for message in messages {
            let signature = MailMessageSignature(id: message.id, receivedAt: message.receivedAt)
            guard seenSignatures.insert(signature).inserted else {
                continue
            }

            events.append(event(from: message))
        }

        return events.sorted { $0.createdAt < $1.createdAt }
    }

    private func event(from message: MailMessageSnapshot) -> IslandEvent {
        let code = verificationCode(from: message)
        let priority: IslandEvent.Priority
        if code != nil || message.mailbox.localizedCaseInsensitiveContains("vip") {
            priority = .high
        } else {
            priority = .normal
        }
        let preview = message.preview.trimmingCharacters(in: .whitespacesAndNewlines)
        let summaryParts = [
            message.from,
            message.mailbox,
            code.map { "Code: \($0)" },
            preview.isEmpty ? nil : preview
        ]
        let summary = summaryParts.compactMap(\.self).joined(separator: " · ")

        return IslandEvent(
            source: .mail,
            kind: .mail,
            title: code == nil ? message.subject : "Verification code",
            summary: summary,
            priority: priority,
            createdAt: message.receivedAt,
            resourceURL: message.url
        )
    }

    private func verificationCode(from message: MailMessageSnapshot) -> String? {
        let searchable = "\(message.subject) \(message.preview)"
        let lowercased = searchable.lowercased()
        let markers = ["code", "verification", "verify", "one-time", "otp", "login"]
        guard markers.contains(where: { lowercased.contains($0) }) else {
            return nil
        }

        let pattern = #"(?<![A-Za-z0-9])([0-9]{4,8}|[A-Z0-9]{6})(?![A-Za-z0-9])"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return nil
        }

        let range = NSRange(searchable.startIndex ..< searchable.endIndex, in: searchable)
        guard let match = regex.firstMatch(in: searchable, range: range), match.numberOfRanges > 1,
              let codeRange = Range(match.range(at: 1), in: searchable) else {
            return nil
        }

        return String(searchable[codeRange])
    }
}

enum MailSourceError: LocalizedError, Equatable {
    case feedNotFound(URL)

    var errorDescription: String? {
        switch self {
        case .feedNotFound(let url):
            "Mail feed not found at \(url.path)."
        }
    }
}

private struct MailMessageSignature: Hashable {
    let id: String
    let receivedAt: Date
}
