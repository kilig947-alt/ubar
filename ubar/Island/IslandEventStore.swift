//
//  IslandEventStore.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Combine

final class IslandEventStore: ObservableObject {
    @Published private(set) var events: [IslandEvent]

    init(events: [IslandEvent] = []) {
        self.events = events
    }

    var visibleEvents: [IslandEvent] {
        events
            .filter { $0.status.isVisibleInIsland }
            .sortedByIslandPriority()
    }

    var activityEvents: [IslandEvent] {
        events
    }

    var pendingCount: Int {
        visibleEvents.count
    }

    var headline: IslandEvent? {
        visibleEvents.first
    }

    func displayEvents(includeHistory: Bool) -> [IslandEvent] {
        guard includeHistory else {
            return visibleEvents
        }

        return events.sortedByIslandPriority()
    }

    func add(_ event: IslandEvent) {
        guard !events.contains(where: { $0.fingerprint == event.fingerprint }) else {
            return
        }

        events.append(event)
    }

    func replaceAll(with events: [IslandEvent]) {
        self.events = events
    }

    func clearResolved() {
        events.removeAll { !$0.status.isVisibleInIsland }
    }

    func clearAll() {
        events.removeAll()
    }

    func complete(_ event: IslandEvent) {
        updateStatus(for: event.id, status: .completed)
    }

    func waitForConfirmation(_ event: IslandEvent) {
        updateStatus(for: event.id, status: .waitingForConfirmation)
    }

    func dismiss(_ event: IslandEvent) {
        updateStatus(for: event.id, status: .dismissed)
    }

    private func updateStatus(for id: UUID, status: IslandEvent.Status) {
        guard let index = events.firstIndex(where: { $0.id == id }) else {
            return
        }

        events[index].status = status
    }
}

private extension Array where Element == IslandEvent {
    func sortedByIslandPriority() -> [IslandEvent] {
        sorted { lhs, rhs in
            if lhs.priority != rhs.priority {
                return lhs.priority > rhs.priority
            }

            return lhs.createdAt < rhs.createdAt
        }
    }
}

extension IslandEventStore {
    static func preview(from registry: SourceRegistry) -> IslandEventStore {
        var registry = registry
        let scanned = (try? registry.scanAll()) ?? []
        guard !scanned.isEmpty else {
            return preview
        }

        return IslandEventStore(events: scanned)
    }

    static func preview(from folders: [URL] = []) -> IslandEventStore {
        if folders.isEmpty {
            return preview
        }

        var source = FileWatcherSource(folders: folders)
        let scanned = (try? source.scan()) ?? []
        return IslandEventStore(events: scanned)
    }

    static var preview: IslandEventStore {
        IslandEventStore(events: [
            IslandEvent(
                source: .codex,
                kind: .task,
                title: "Codex task running",
                summary: "Watching a long-running implementation task.",
                status: .waitingForConfirmation,
                priority: .urgent,
                createdAt: .now.addingTimeInterval(-90)
            ),
            IslandEvent(
                source: .fileWatcher,
                kind: .file,
                title: "New screenshot detected",
                summary: "Ready to turn into a searchable file card.",
                priority: .high,
                createdAt: .now.addingTimeInterval(-60)
            ),
            IslandEvent(
                source: .clipboard,
                kind: .clipboard,
                title: "Clipboard looks like JSON",
                summary: "Format, extract keys, or save as a note.",
                priority: .normal,
                createdAt: .now.addingTimeInterval(-30)
            )
        ])
    }
}
