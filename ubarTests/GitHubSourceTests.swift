//
//  GitHubSourceTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct GitHubSourceTests {
    @Test
    func scanCreatesEventsForUnreadRepositoryNotifications() throws {
        let updatedAt = Date(timeIntervalSince1970: 100)
        var source = GitHubSource(
            repositories: ["fguby/BooBar"],
            tokenName: "GITHUB_TOKEN",
            reader: InMemoryGitHubNotificationReader(notifications: [
                GitHubNotification(
                    id: "1",
                    unread: true,
                    reason: "review_requested",
                    updatedAt: updatedAt,
                    subject: GitHubNotification.Subject(
                        title: "Add menu bar status",
                        type: "PullRequest",
                        url: URL(string: "https://api.github.com/repos/fguby/BooBar/pulls/1"),
                        latestCommentURL: nil
                    ),
                    repository: GitHubNotification.Repository(
                        fullName: "fguby/BooBar",
                        htmlURL: URL(string: "https://github.com/fguby/BooBar")
                    )
                ),
                GitHubNotification(
                    id: "2",
                    unread: true,
                    reason: "subscribed",
                    updatedAt: updatedAt,
                    subject: GitHubNotification.Subject(
                        title: "Other repo",
                        type: "Issue",
                        url: nil,
                        latestCommentURL: nil
                    ),
                    repository: GitHubNotification.Repository(
                        fullName: "someone/else",
                        htmlURL: nil
                    )
                )
            ])
        )

        let events = try source.scan()

        #expect(events.count == 1)
        #expect(events.first?.source == .github)
        #expect(events.first?.kind == .github)
        #expect(events.first?.priority == .urgent)
        #expect(events.first?.title == "PullRequest: Add menu bar status")
        #expect(events.first?.summary == "fguby/BooBar · review_requested")
    }

    @Test
    func scanDeduplicatesUnchangedNotifications() throws {
        let notification = GitHubNotification(
            id: "1",
            unread: true,
            reason: "subscribed",
            updatedAt: Date(timeIntervalSince1970: 100),
            subject: GitHubNotification.Subject(
                title: "Issue changed",
                type: "Issue",
                url: nil,
                latestCommentURL: nil
            ),
            repository: GitHubNotification.Repository(
                fullName: "fguby/BooBar",
                htmlURL: nil
            )
        )
        var source = GitHubSource(
            repositories: ["fguby/BooBar"],
            tokenName: "GITHUB_TOKEN",
            reader: InMemoryGitHubNotificationReader(notifications: [notification])
        )

        let first = try source.scan()
        let second = try source.scan()

        #expect(first.count == 1)
        #expect(second.isEmpty)
    }

    @Test
    func scanRequiresTokenName() throws {
        var source = GitHubSource(
            repositories: ["fguby/BooBar"],
            tokenName: "",
            reader: InMemoryGitHubNotificationReader(notifications: [])
        )

        #expect(throws: GitHubSourceError.self) {
            try source.scan()
        }
    }
}

private final class InMemoryGitHubNotificationReader: GitHubNotificationReading {
    let notifications: [GitHubNotification]

    init(notifications: [GitHubNotification]) {
        self.notifications = notifications
    }

    func unreadNotifications(repositories: [String], tokenName: String) throws -> [GitHubNotification] {
        let allowed = Set(repositories.map { $0.lowercased() })
        return notifications.filter { notification in
            notification.unread && (allowed.isEmpty || allowed.contains(notification.repository.fullName.lowercased()))
        }
    }
}
