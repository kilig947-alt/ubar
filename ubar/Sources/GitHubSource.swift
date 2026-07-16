//
//  GitHubSource.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

struct GitHubNotification: Codable, Equatable {
    struct Subject: Codable, Equatable {
        let title: String
        let type: String
        let url: URL?
        let latestCommentURL: URL?

        private enum CodingKeys: String, CodingKey {
            case title
            case type
            case url
            case latestCommentURL = "latest_comment_url"
        }
    }

    struct Repository: Codable, Equatable {
        let fullName: String
        let htmlURL: URL?

        private enum CodingKeys: String, CodingKey {
            case fullName = "full_name"
            case htmlURL = "html_url"
        }
    }

    let id: String
    let unread: Bool
    let reason: String
    let updatedAt: Date
    let subject: Subject
    let repository: Repository

    private enum CodingKeys: String, CodingKey {
        case id
        case unread
        case reason
        case updatedAt = "updated_at"
        case subject
        case repository
    }
}

protocol GitHubNotificationReading: AnyObject {
    func unreadNotifications(repositories: [String], tokenName: String) throws -> [GitHubNotification]
}

final class URLSessionGitHubNotificationReader: GitHubNotificationReading {
    private let session: URLSession
    private let decoder: JSONDecoder
    private let environment: [String: String]
    private let fixtureURL: URL?

    init(
        session: URLSession = .shared,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        fixtureURL: URL? = nil
    ) {
        self.session = session
        self.environment = environment
        self.fixtureURL = fixtureURL
        self.decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }

    func unreadNotifications(repositories: [String], tokenName: String) throws -> [GitHubNotification] {
        if let fixtureURL {
            return try readFixture(fixtureURL, repositories: repositories)
        }

        guard let token = environment[tokenName], !token.isEmpty else {
            throw GitHubSourceError.missingToken(tokenName)
        }

        var request = URLRequest(url: URL(string: "https://api.github.com/notifications?all=false&participating=false")!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")

        let data = try perform(request)
        let notifications = try decoder.decode([GitHubNotification].self, from: data)
        return filter(notifications, repositories: repositories)
    }

    private func readFixture(_ url: URL, repositories: [String]) throws -> [GitHubNotification] {
        let data = try Data(contentsOf: url)
        let notifications = try decoder.decode([GitHubNotification].self, from: data)
        return filter(notifications, repositories: repositories)
    }

    private func perform(_ request: URLRequest) throws -> Data {
        let semaphore = DispatchSemaphore(value: 0)
        var result: Result<Data, Error> = .success(Data())

        let task = session.dataTask(with: request) { data, response, error in
            defer { semaphore.signal() }

            if let error {
                result = .failure(error)
                return
            }

            if let http = response as? HTTPURLResponse, !(200 ..< 300).contains(http.statusCode) {
                result = .failure(GitHubSourceError.httpStatus(http.statusCode))
                return
            }

            result = .success(data ?? Data())
        }
        task.resume()
        semaphore.wait()

        return try result.get()
    }

    private func filter(_ notifications: [GitHubNotification], repositories: [String]) -> [GitHubNotification] {
        let allowed = Set(repositories.map { $0.lowercased() })
        guard !allowed.isEmpty else {
            return notifications.filter(\.unread)
        }

        return notifications.filter { notification in
            notification.unread && allowed.contains(notification.repository.fullName.lowercased())
        }
    }
}

struct GitHubSource: EventSource {
    private var repositories: [String]
    private var tokenName: String
    private let reader: GitHubNotificationReading
    private var seenSignatures: Set<GitHubNotificationSignature> = []

    var name: String { "GitHub" }

    init(
        repositories: [String],
        tokenName: String,
        reader: GitHubNotificationReading = URLSessionGitHubNotificationReader()
    ) {
        self.repositories = repositories
        self.tokenName = tokenName
        self.reader = reader
    }

    mutating func update(repositories: [String], tokenName: String) {
        self.repositories = repositories
        self.tokenName = tokenName
        seenSignatures = seenSignatures.filter { signature in
            repositories.contains { $0.caseInsensitiveCompare(signature.repository) == .orderedSame }
        }
    }

    mutating func scan() throws -> [IslandEvent] {
        guard !tokenName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GitHubSourceError.missingTokenName
        }

        let notifications = try reader.unreadNotifications(repositories: repositories, tokenName: tokenName)
        var events: [IslandEvent] = []

        for notification in notifications {
            let signature = GitHubNotificationSignature(
                id: notification.id,
                repository: notification.repository.fullName,
                updatedAt: notification.updatedAt
            )
            guard seenSignatures.insert(signature).inserted else {
                continue
            }

            events.append(event(from: notification))
        }

        return events.sorted { $0.createdAt < $1.createdAt }
    }

    private func event(from notification: GitHubNotification) -> IslandEvent {
        let priority: IslandEvent.Priority = notification.reason == "review_requested" ? .urgent : .high
        let title = "\(notification.subject.type): \(notification.subject.title)"
        let summary = "\(notification.repository.fullName) · \(notification.reason)"
        let url = notification.subject.latestCommentURL ?? notification.subject.url ?? notification.repository.htmlURL

        return IslandEvent(
            source: .github,
            kind: .github,
            title: title,
            summary: summary,
            priority: priority,
            createdAt: notification.updatedAt,
            resourceURL: url
        )
    }
}

enum GitHubSourceError: LocalizedError {
    case missingTokenName
    case missingToken(String)
    case httpStatus(Int)

    var errorDescription: String? {
        switch self {
        case .missingTokenName:
            "GitHub token environment variable name is required."
        case .missingToken(let tokenName):
            "Missing GitHub token in \(tokenName)."
        case .httpStatus(let statusCode):
            "GitHub API returned HTTP \(statusCode)."
        }
    }
}

private struct GitHubNotificationSignature: Hashable {
    let id: String
    let repository: String
    let updatedAt: Date
}
