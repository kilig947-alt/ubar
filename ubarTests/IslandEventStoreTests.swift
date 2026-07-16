//
//  IslandEventStoreTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct IslandEventStoreTests {
    @Test
    func pendingEventsAreSortedByPriorityThenCreationDate() {
        let low = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Old low priority",
            summary: "Downloads changed",
            priority: .low,
            createdAt: .now.addingTimeInterval(-120)
        )
        let urgentNew = IslandEvent(
            source: .codex,
            kind: .task,
            title: "Codex needs approval",
            summary: "A command is waiting",
            priority: .urgent,
            createdAt: .now
        )
        let urgentOld = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Copied token",
            summary: "Clipboard contains a code",
            priority: .urgent,
            createdAt: .now.addingTimeInterval(-60)
        )

        let store = IslandEventStore(events: [low, urgentNew, urgentOld])

        #expect(store.visibleEvents.map(\.id) == [
            urgentOld.id,
            urgentNew.id,
            low.id
        ])
    }

    @Test
    func completedAndDismissedEventsAreHiddenFromTheIslandQueue() {
        let pending = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "New screenshot",
            summary: "Ready to classify",
            priority: .normal,
            createdAt: .now
        )
        let completed = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Archived invoice",
            summary: "Moved to Finance",
            status: .completed,
            priority: .high,
            createdAt: .now.addingTimeInterval(-20)
        )
        let dismissed = IslandEvent(
            source: .webMonitor,
            kind: .webChange,
            title: "Ignored price update",
            summary: "User dismissed",
            status: .dismissed,
            priority: .urgent,
            createdAt: .now.addingTimeInterval(-30)
        )

        let store = IslandEventStore(events: [dismissed, completed, pending])

        #expect(store.visibleEvents.map(\.id) == [pending.id])
        #expect(store.pendingCount == 1)
    }

    @Test
    func displayEventsCanIncludeCompletedAndDismissedHistory() {
        let completed = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Archived invoice",
            summary: "Moved to Finance",
            status: .completed,
            priority: .high,
            createdAt: .now
        )
        let dismissed = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Ignored text",
            summary: "User dismissed",
            status: .dismissed,
            priority: .normal,
            createdAt: .now.addingTimeInterval(1)
        )

        let store = IslandEventStore(events: [completed, dismissed])

        #expect(store.displayEvents(includeHistory: false).isEmpty)
        #expect(store.displayEvents(includeHistory: true).map(\.id) == [completed.id, dismissed.id])
    }

    @Test
    func activityEventsKeepResolvedHistoryOutOfTheVisibleQueue() {
        let now = Date(timeIntervalSince1970: 1_781_568_000)
        let completed = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Archived invoice",
            summary: "Moved to Finance",
            status: .completed,
            priority: .high,
            createdAt: now.addingTimeInterval(-60)
        )
        let pending = IslandEvent(
            source: .codex,
            kind: .task,
            title: "Running task",
            summary: "Still visible",
            status: .pending,
            priority: .normal,
            createdAt: now.addingTimeInterval(-120)
        )
        let store = IslandEventStore(events: [completed, pending])

        let shellSnapshot = IslandShellSnapshot(
            events: store.activityEvents,
            settings: AppSettings(),
            now: now
        )

        #expect(store.displayEvents(includeHistory: false).map(\.id) == [pending.id])
        #expect(shellSnapshot.statusSegments.map { $0.text } == ["5h 1 active", "7d 2 events"])
    }

    @Test
    func addIgnoresDuplicateEventsWithSameFingerprint() {
        let first = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Clipboard text",
            summary: "same payload",
            createdAt: .now
        )
        let duplicate = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Clipboard text",
            summary: "same payload",
            createdAt: .now.addingTimeInterval(30)
        )
        let store = IslandEventStore()

        store.add(first)
        store.add(duplicate)

        #expect(store.events.map(\.id) == [first.id])
    }

    @Test
    func clearResolvedRemovesOnlyCompletedAndDismissedEvents() {
        let pending = IslandEvent(
            source: .clipboard,
            kind: .clipboard,
            title: "Clipboard text",
            summary: "Needs action"
        )
        let waiting = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Secret file",
            summary: "Needs confirmation",
            status: .waitingForConfirmation
        )
        let completed = IslandEvent(
            source: .codex,
            kind: .task,
            title: "Completed task",
            summary: "Done",
            status: .completed
        )
        let dismissed = IslandEvent(
            source: .webMonitor,
            kind: .webChange,
            title: "Dismissed page",
            summary: "Ignored",
            status: .dismissed
        )
        let store = IslandEventStore(events: [pending, completed, waiting, dismissed])

        store.clearResolved()

        #expect(store.events.map(\.id) == [pending.id, waiting.id])
    }

    @Test
    func clearAllRemovesEveryEvent() {
        let store = IslandEventStore(events: [
            IslandEvent(source: .clipboard, kind: .clipboard, title: "One", summary: "A"),
            IslandEvent(source: .codex, kind: .task, title: "Two", summary: "B")
        ])

        store.clearAll()

        #expect(store.events.isEmpty)
    }
}
