//
//  SourceRegistryTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct SourceRegistryTests {
    @Test
    func scanAllKeepsSourceStateAcrossRefreshes() throws {
        var registry = SourceRegistry(
            fileWatcher: FileWatcherSource(folders: []),
            clipboard: ClipboardSource(entries: [
                ClipboardEntry(text: "https://boobar.app/", createdAt: .now)
            ]),
            codex: CodexTaskSource(statusFileURL: nil),
            webMonitor: WebMonitorSource(pages: [])
        )

        let firstScan = try registry.scanAll()
        let secondScan = try registry.scanAll()

        #expect(firstScan.count == 1)
        #expect(secondScan.isEmpty)
    }

    @Test
    func scanAllUsesWatchedFoldersFromSettings() throws {
        let folder = try TemporaryFolder()
        let fileURL = folder.url.appending(path: "capture.png")
        try Data("image".utf8).write(to: fileURL)

        var registry = SourceRegistry(
            fileWatcher: FileWatcherSource(folders: []),
            clipboard: ClipboardSource(entries: []),
            codex: CodexTaskSource(statusFileURL: nil),
            webMonitor: WebMonitorSource(pages: [])
        )

        let events = try registry.scanAll(
            settings: AppSettings(
                watchDownloads: true,
                watchClipboard: false,
                showCodexStatus: false,
                watchedFolders: [folder.url]
            )
        )

        #expect(events.count == 1)
        #expect(events.first?.title == "Image ready")
        #expect(events.first?.summary.contains("capture.png") == true)
    }

    @Test
    func scanAllIncludesCodexEventsWhenEnabled() throws {
        let folder = try TemporaryFolder()
        let fileURL = folder.url.appending(path: "codex-status.json")
        let snapshots = [
            CodexTaskSnapshot(
                id: "task-1",
                title: "Review patch",
                summary: "Codex needs a decision.",
                status: .waitingForApproval,
                updatedAt: .now
            )
        ]
        try JSONEncoder().encode(snapshots).write(to: fileURL)
        var registry = SourceRegistry(
            fileWatcher: FileWatcherSource(folders: []),
            clipboard: ClipboardSource(entries: []),
            codex: CodexTaskSource(statusFileURL: fileURL),
            webMonitor: WebMonitorSource(pages: [])
        )

        let events = try registry.scanAll(
            settings: AppSettings(
                watchDownloads: false,
                watchDownloadProgress: false,
                watchClipboard: false,
                showCodexStatus: true,
                watchedFolders: []
            )
        )

        #expect(events.count == 1)
        #expect(events.first?.source == .codex)
    }

    @Test
    func scanAllIncludesWebMonitorEventsWhenEnabled() throws {
        let url = URL(string: "https://boobar.app/")!
        let reader = InMemoryWebPageReader(contents: [
            url: ["old", "new"]
        ])
        var registry = SourceRegistry(
            fileWatcher: FileWatcherSource(folders: []),
            clipboard: ClipboardSource(entries: []),
            codex: CodexTaskSource(statusFileURL: nil),
            webMonitor: WebMonitorSource(pages: [], reader: reader)
        )
        let settings = AppSettings(
            watchDownloads: false,
            watchDownloadProgress: false,
            watchClipboard: false,
            showCodexStatus: false,
            monitorWebPages: true,
            watchedFolders: [],
            monitoredPages: [url]
        )

        _ = try registry.scanAll(settings: settings)
        let events = try registry.scanAll(settings: settings)

        #expect(events.count == 1)
        #expect(events.first?.source == .webMonitor)
    }

    @Test
    func scanAllIncludesGitHubEventsWhenEnabled() throws {
        let notification = GitHubNotification(
            id: "1",
            unread: true,
            reason: "subscribed",
            updatedAt: .now,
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
        var registry = SourceRegistry(
            fileWatcher: FileWatcherSource(folders: []),
            clipboard: ClipboardSource(entries: []),
            codex: CodexTaskSource(statusFileURL: nil),
            github: GitHubSource(
                repositories: ["fguby/BooBar"],
                tokenName: "GITHUB_TOKEN",
                reader: InMemoryGitHubNotificationReader(notifications: [notification])
            ),
            webMonitor: WebMonitorSource(pages: [])
        )

        let events = try registry.scanAll(
            settings: AppSettings(
                watchDownloads: false,
                watchDownloadProgress: false,
                watchClipboard: false,
                showCodexStatus: false,
                monitorGitHub: true,
                monitorWebPages: false,
                githubRepositories: ["fguby/BooBar"],
                githubTokenName: "GITHUB_TOKEN"
            )
        )

        #expect(events.count == 1)
        #expect(events.first?.source == .github)
    }

    @Test
    func scanAllIncludesMailEventsWhenEnabled() throws {
        let feedURL = URL(filePath: "/tmp/mail-feed.json")
        let message = MailMessageSnapshot(
            id: "mail-1",
            from: "ops@example.com",
            subject: "Incident update",
            receivedAt: .now,
            preview: "Follow up required"
        )
        var registry = SourceRegistry(
            fileWatcher: FileWatcherSource(folders: []),
            clipboard: ClipboardSource(entries: []),
            codex: CodexTaskSource(statusFileURL: nil),
            mail: MailSource(
                feedURL: feedURL,
                reader: RegistryMailMessageReader(messages: [message])
            ),
            webMonitor: WebMonitorSource(pages: [])
        )

        let events = try registry.scanAll(
            settings: AppSettings(
                watchDownloads: false,
                watchDownloadProgress: false,
                watchClipboard: false,
                showCodexStatus: false,
                monitorGitHub: false,
                monitorMail: true,
                monitorWebPages: false,
                mailFeedURL: feedURL
            )
        )

        #expect(events.count == 1)
        #expect(events.first?.source == .mail)
    }

    @Test
    func scanAllIncludesDownloadProgressEventsWhenEnabled() throws {
        let folder = try TemporaryFolder()
        let url = folder.url.appending(path: "video.mp4.crdownload")
        try Data("partial".utf8).write(to: url)
        var registry = SourceRegistry(
            fileWatcher: FileWatcherSource(folders: []),
            clipboard: ClipboardSource(entries: []),
            codex: CodexTaskSource(statusFileURL: nil),
            webMonitor: WebMonitorSource(pages: [])
        )

        let events = try registry.scanAll(
            settings: AppSettings(
                watchDownloads: false,
                watchDownloadProgress: true,
                watchClipboard: false,
                showCodexStatus: false,
                monitorWebPages: false,
                watchedFolders: [folder.url]
            )
        )

        #expect(events.count == 1)
        #expect(events.first?.source == .downloadProgress)
    }

    @Test
    func scanEnabledSourcesReportsPerSourceFailuresWithoutDroppingSuccessfulSources() {
        let missingFolder = URL(filePath: "/tmp/ubar-registry-missing-\(UUID().uuidString)", directoryHint: .isDirectory)
        var registry = SourceRegistry(
            fileWatcher: FileWatcherSource(folders: [missingFolder]),
            clipboard: ClipboardSource(entries: [
                ClipboardEntry(text: "https://boobar.app/", createdAt: .now)
            ]),
            codex: CodexTaskSource(statusFileURL: nil),
            webMonitor: WebMonitorSource(pages: [])
        )

        let report = registry.scanEnabledSources(
            settings: AppSettings(
                watchDownloads: true,
                watchDownloadProgress: false,
                watchClipboard: true,
                showCodexStatus: false,
                monitorWebPages: false,
                watchedFolders: [missingFolder]
            )
        )

        #expect(report.events.map(\.source) == [.clipboard])
        #expect(report.enabledCount == 2)
        #expect(report.successCount == 1)
        #expect(report.failureCount == 1)
        #expect(report.statuses[.fileWatcher]?.errorMessage != nil)
        #expect(report.statuses[.clipboard]?.lastEventCount == 1)
        #expect(report.statuses[.codex]?.isEnabled == false)
        #expect(report.statuses[.mail]?.isEnabled == false)
    }
}

private struct TemporaryFolder {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "ubar-registry-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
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

private final class RegistryMailMessageReader: MailMessageReading {
    let messages: [MailMessageSnapshot]

    init(messages: [MailMessageSnapshot]) {
        self.messages = messages
    }

    func unreadMessages(feedURL: URL) throws -> [MailMessageSnapshot] {
        messages.filter(\.isUnread)
    }
}
