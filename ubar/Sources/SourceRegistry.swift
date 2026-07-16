//
//  SourceRegistry.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

struct SourceRegistry {
    var fileWatcher: FileWatcherSource
    var downloadProgress: DownloadProgressSource
    var clipboard: ClipboardSource
    var codex: CodexTaskSource
    var github: GitHubSource
    var mail: MailSource
    var webMonitor: WebMonitorSource

    init(
        fileWatcher: FileWatcherSource,
        downloadProgress: DownloadProgressSource? = nil,
        clipboard: ClipboardSource,
        codex: CodexTaskSource,
        github: GitHubSource? = nil,
        mail: MailSource? = nil,
        webMonitor: WebMonitorSource
    ) {
        self.fileWatcher = fileWatcher
        self.downloadProgress = downloadProgress ?? DownloadProgressSource(folders: fileWatcher.folders)
        self.clipboard = clipboard
        self.codex = codex
        self.github = github ?? GitHubSource(repositories: [], tokenName: "GITHUB_TOKEN")
        self.mail = mail ?? MailSource()
        self.webMonitor = webMonitor
    }

    mutating func updateWatchedFolders(_ folders: [URL]) {
        guard fileWatcher.folders != folders else {
            return
        }

        fileWatcher = FileWatcherSource(folders: folders)
        downloadProgress = DownloadProgressSource(folders: folders)
    }

    mutating func updateMonitoredPages(_ pages: [URL]) {
        webMonitor.updatePages(pages)
    }

    mutating func updateGitHub(repositories: [String], tokenName: String) {
        github.update(repositories: repositories, tokenName: tokenName)
    }

    mutating func updateMail(feedURL: URL) {
        mail.update(feedURL: feedURL)
    }

    mutating func scanAll() throws -> [IslandEvent] {
        try fileWatcher.scan() + clipboard.scan()
    }

    mutating func scanAll(settings: AppSettings) throws -> [IslandEvent] {
        updateWatchedFolders(settings.watchedFolders)
        updateMonitoredPages(settings.monitoredPages)
        updateGitHub(repositories: settings.githubRepositories, tokenName: settings.githubTokenName)
        updateMail(feedURL: settings.mailFeedURL)
        var events: [IslandEvent] = []

        if settings.watchDownloads {
            events.append(contentsOf: try fileWatcher.scan())
        }

        if settings.watchDownloadProgress {
            events.append(contentsOf: try downloadProgress.scan())
        }

        if settings.watchClipboard {
            events.append(contentsOf: try clipboard.scan())
        }

        if settings.showCodexStatus {
            events.append(contentsOf: try codex.scan())
        }

        if settings.monitorGitHub {
            events.append(contentsOf: try github.scan())
        }

        if settings.monitorMail {
            events.append(contentsOf: try mail.scan())
        }

        if settings.monitorWebPages {
            events.append(contentsOf: try webMonitor.scan())
        }

        return events
    }

    mutating func scanEnabledSources(settings: AppSettings, scannedAt: Date = .now) -> SourceScanReport {
        updateWatchedFolders(settings.watchedFolders)
        updateMonitoredPages(settings.monitoredPages)
        updateGitHub(repositories: settings.githubRepositories, tokenName: settings.githubTokenName)
        updateMail(feedURL: settings.mailFeedURL)
        var report = SourceScanReport()

        SourceScanReport.scanSource(
            .fileWatcher,
            isEnabled: settings.watchDownloads,
            scannedAt: scannedAt,
            into: &report
        ) {
            try fileWatcher.scan()
        }

        SourceScanReport.scanSource(
            .downloadProgress,
            isEnabled: settings.watchDownloadProgress,
            scannedAt: scannedAt,
            into: &report
        ) {
            try downloadProgress.scan()
        }

        SourceScanReport.scanSource(
            .clipboard,
            isEnabled: settings.watchClipboard,
            scannedAt: scannedAt,
            into: &report
        ) {
            try clipboard.scan()
        }

        SourceScanReport.scanSource(
            .codex,
            isEnabled: settings.showCodexStatus,
            scannedAt: scannedAt,
            into: &report
        ) {
            try codex.scan()
        }

        SourceScanReport.scanSource(
            .github,
            isEnabled: settings.monitorGitHub,
            scannedAt: scannedAt,
            into: &report
        ) {
            try github.scan()
        }

        SourceScanReport.scanSource(
            .mail,
            isEnabled: settings.monitorMail,
            scannedAt: scannedAt,
            into: &report
        ) {
            try mail.scan()
        }

        SourceScanReport.scanSource(
            .webMonitor,
            isEnabled: settings.monitorWebPages,
            scannedAt: scannedAt,
            into: &report
        ) {
            try webMonitor.scan()
        }

        return report
    }

    static var preview: SourceRegistry {
        SourceRegistry(
            fileWatcher: FileWatcherSource(folders: []),
            downloadProgress: DownloadProgressSource(folders: []),
            clipboard: ClipboardSource(entries: [
                ClipboardEntry(text: "https://boobar.app/", createdAt: .now.addingTimeInterval(-10)),
                ClipboardEntry(text: "JSON copied from chat", createdAt: .now.addingTimeInterval(-5))
            ]),
            codex: CodexTaskSource(statusFileURL: nil),
            github: GitHubSource(repositories: [], tokenName: "GITHUB_TOKEN"),
            mail: MailSource(),
            webMonitor: WebMonitorSource(pages: [])
        )
    }
}

struct SourceScanReport {
    var events: [IslandEvent] = []
    var statuses: [IslandEvent.Source: SourceRuntimeStatus] = [:]
    var enabledCount = 0
    var successCount = 0
    var failureCount = 0

    var failureMessages: [String] {
        statuses.values
            .filter { $0.isEnabled }
            .compactMap { status in
                status.errorMessage.map { "\(status.source.displayName): \($0)" }
            }
            .sorted()
    }
}

struct SourceScanError: LocalizedError {
    let messages: [String]

    var errorDescription: String? {
        messages.joined(separator: "\n")
    }
}

private extension SourceScanReport {
    static func scanSource(
        _ source: IslandEvent.Source,
        isEnabled: Bool,
        scannedAt: Date,
        into report: inout SourceScanReport,
        scan: () throws -> [IslandEvent]
    ) {
        guard isEnabled else {
            report.statuses[source] = SourceRuntimeStatus(
                source: source,
                isEnabled: false,
                lastScannedAt: nil,
                lastEventCount: 0,
                errorMessage: nil
            )
            return
        }

        report.enabledCount += 1

        do {
            let events = try scan()
            report.events.append(contentsOf: events)
            report.successCount += 1
            report.statuses[source] = SourceRuntimeStatus(
                source: source,
                isEnabled: true,
                lastScannedAt: scannedAt,
                lastEventCount: events.count,
                errorMessage: nil
            )
        } catch {
            report.failureCount += 1
            report.statuses[source] = SourceRuntimeStatus(
                source: source,
                isEnabled: true,
                lastScannedAt: scannedAt,
                lastEventCount: 0,
                errorMessage: error.localizedDescription
            )
        }
    }
}
