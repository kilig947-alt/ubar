import Foundation

struct IslandModulesSnapshot: Equatable {
    let summary: Summary
    let cards: [ModuleCard]

    init(events: [IslandEvent], settings: AppSettings, now: Date = .now) {
        cards = ModuleSpec.all(settings: settings).map { spec in
            ModuleCard(spec: spec, events: events, now: now)
        }
        summary = Summary(cards: cards)
    }

    enum ModuleID: String, CaseIterable {
        case codexActivity
        case github
        case webMonitor
        case downloads
        case mailRelay
        case smartNotes
    }

    struct Summary: Equatable {
        let enabledCountText: String
        let activeCountText: String
        let eventCountText: String

        init(cards: [ModuleCard]) {
            let enabled = cards.filter(\.isEnabled).count
            let active = cards.filter { !$0.rows.isEmpty }.count
            let events = cards.reduce(0) { $0 + $1.eventCount }
            enabledCountText = "\(enabled) enabled"
            activeCountText = "\(active) active"
            eventCountText = "\(events) \(events == 1 ? "event" : "events")"
        }
    }

    struct ModuleCard: Identifiable, Equatable {
        let id: ModuleID
        let title: String
        let subtitle: String
        let systemImage: String
        let isEnabled: Bool
        let stateText: String
        let eventCount: Int
        let eventCountText: String
        let ageText: String
        let rows: [ActivityRow]

        fileprivate init(spec: ModuleSpec, events: [IslandEvent], now: Date) {
            let matchingEvents = events
                .enumerated()
                .filter { spec.sources.contains($0.element.source) }
                .sorted { lhs, rhs in
                    if lhs.element.createdAt == rhs.element.createdAt {
                        return lhs.offset < rhs.offset
                    }
                    return lhs.element.createdAt > rhs.element.createdAt
                }
                .map(\.element)

            id = spec.id
            title = spec.title
            subtitle = spec.subtitle
            systemImage = spec.systemImage
            isEnabled = spec.isEnabled
            stateText = spec.isEnabled ? "Enabled" : "Paused"
            eventCount = matchingEvents.count
            eventCountText = "\(matchingEvents.count) \(matchingEvents.count == 1 ? "event" : "events")"
            ageText = matchingEvents.first.map { IslandDashboardSnapshot.relativeAgeText(from: $0.createdAt, to: now) } ?? "No activity"
            rows = matchingEvents.prefix(2).map { ActivityRow(event: $0, now: now) }
        }
    }

    struct ActivityRow: Identifiable, Equatable {
        let id: UUID
        let iconName: String
        let title: String
        let detailText: String
        let ageText: String

        init(event: IslandEvent, now: Date) {
            id = event.id
            iconName = event.kind.symbolName
            title = event.title
            detailText = event.summary
            ageText = IslandDashboardSnapshot.relativeAgeText(from: event.createdAt, to: now)
        }
    }
}

private struct ModuleSpec {
    let id: IslandModulesSnapshot.ModuleID
    let title: String
    let subtitle: String
    let systemImage: String
    let isEnabled: Bool
    let sources: Set<IslandEvent.Source>

    static func all(settings: AppSettings) -> [ModuleSpec] {
        [
            ModuleSpec(
                id: .codexActivity,
                title: "Codex Activity",
                subtitle: "Local coding sessions",
                systemImage: "terminal.fill",
                isEnabled: settings.developerFeatures.codingActivity || settings.showCodexStatus,
                sources: [.codex]
            ),
            ModuleSpec(
                id: .github,
                title: "GitHub",
                subtitle: "Repository activity",
                systemImage: "chevron.left.forwardslash.chevron.right",
                isEnabled: settings.monitorGitHub || settings.islandPanels.showsGitHubCard,
                sources: [.github]
            ),
            ModuleSpec(
                id: .webMonitor,
                title: "Web Monitor",
                subtitle: "Page changes",
                systemImage: "globe",
                isEnabled: settings.monitorWebPages || settings.developerFeatures.chromeEnhancement,
                sources: [.webMonitor]
            ),
            ModuleSpec(
                id: .downloads,
                title: "Downloads",
                subtitle: "Resource progress",
                systemImage: "arrow.down.circle",
                isEnabled: settings.watchDownloadProgress || settings.developerFeatures.resourceDownload,
                sources: [.downloadProgress]
            ),
            ModuleSpec(
                id: .mailRelay,
                title: "Mail Relay",
                subtitle: "Codes and messages",
                systemImage: "envelope.badge",
                isEnabled: settings.monitorMail || settings.developerFeatures.mailRelay,
                sources: [.mail]
            ),
            ModuleSpec(
                id: .smartNotes,
                title: "Smart Notes",
                subtitle: "Clipboard and files",
                systemImage: "note.text.badge.plus",
                isEnabled: settings.developerFeatures.smartNotes,
                sources: [.clipboard, .fileWatcher]
            )
        ]
    }
}
