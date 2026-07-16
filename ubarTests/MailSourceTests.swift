//
//  MailSourceTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct MailSourceTests {
    @Test
    func scanCreatesEventsForUnreadMessages() throws {
        let receivedAt = Date(timeIntervalSince1970: 100)
        var source = MailSource(
            feedURL: URL(filePath: "/tmp/mail-feed.json"),
            reader: InMemoryMailMessageReader(messages: [
                MailMessageSnapshot(
                    id: "1",
                    from: "team@example.com",
                    subject: "Production review",
                    mailbox: "VIP",
                    receivedAt: receivedAt,
                    preview: "Needs approval",
                    url: URL(string: "message://1")
                ),
                MailMessageSnapshot(
                    id: "2",
                    from: "read@example.com",
                    subject: "Already read",
                    receivedAt: receivedAt,
                    isUnread: false
                )
            ])
        )

        let events = try source.scan()

        #expect(events.count == 1)
        #expect(events.first?.source == .mail)
        #expect(events.first?.kind == .mail)
        #expect(events.first?.priority == .high)
        #expect(events.first?.title == "Production review")
        #expect(events.first?.summary == "team@example.com · VIP · Needs approval")
        #expect(events.first?.resourceURL == URL(string: "message://1"))
    }

    @Test
    func scanDeduplicatesUnchangedMessages() throws {
        let message = MailMessageSnapshot(
            id: "1",
            from: "team@example.com",
            subject: "Production review",
            receivedAt: Date(timeIntervalSince1970: 100)
        )
        var source = MailSource(
            reader: InMemoryMailMessageReader(messages: [message])
        )

        let first = try source.scan()
        let second = try source.scan()

        #expect(first.count == 1)
        #expect(second.isEmpty)
    }

    @Test
    func scanPromotesVerificationCodes() throws {
        var source = MailSource(
            reader: InMemoryMailMessageReader(messages: [
                MailMessageSnapshot(
                    id: "code-1",
                    from: "login@example.com",
                    subject: "Your verification code is 482913",
                    receivedAt: Date(timeIntervalSince1970: 200),
                    preview: "Use this code to sign in."
                )
            ])
        )

        let event = try #require(try source.scan().first)

        #expect(event.title == "Verification code")
        #expect(event.summary.contains("Code: 482913"))
        #expect(event.priority == .high)
    }

    @Test
    func jsonReaderReturnsEmptyForMissingDefaultFeed() throws {
        let reader = JSONMailMessageReader()

        let messages = try reader.unreadMessages(feedURL: AppSettings.defaultMailFeedURL())

        #expect(messages.isEmpty)
    }

    @Test
    func jsonReaderThrowsForMissingCustomFeed() throws {
        let reader = JSONMailMessageReader()
        let url = URL(filePath: "/tmp/ubar-missing-mail-\(UUID().uuidString).json")

        #expect(throws: MailSourceError.self) {
            try reader.unreadMessages(feedURL: url)
        }
    }
}

final class InMemoryMailMessageReader: MailMessageReading {
    let messages: [MailMessageSnapshot]

    init(messages: [MailMessageSnapshot]) {
        self.messages = messages
    }

    func unreadMessages(feedURL: URL) throws -> [MailMessageSnapshot] {
        messages.filter(\.isUnread)
    }
}
