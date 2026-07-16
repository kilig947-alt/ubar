import Foundation

enum Source: String {
    case fileWatcher
    case clipboard
    case codex
    case webMonitor
}

enum Kind: String {
    case file
    case clipboard
    case task
    case webChange
}

enum Status {
    case pending
    case waitingForConfirmation
    case completed
    case dismissed

    var isVisibleInIsland: Bool {
        self == .pending || self == .waitingForConfirmation
    }
}

enum Priority: Int, Comparable {
    case low = 0
    case normal = 1
    case high = 2
    case urgent = 3

    static func < (lhs: Priority, rhs: Priority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

struct Event: Identifiable, Equatable {
    let id: UUID
    var source: Source
    var kind: Kind
    var title: String
    var summary: String
    var status: Status
    var priority: Priority
    var createdAt: Date

    init(
        id: UUID = UUID(),
        source: Source,
        kind: Kind,
        title: String,
        summary: String,
        status: Status = .pending,
        priority: Priority = .normal,
        createdAt: Date = .now
    ) {
        self.id = id
        self.source = source
        self.kind = kind
        self.title = title
        self.summary = summary
        self.status = status
        self.priority = priority
        self.createdAt = createdAt
    }
}

struct Store {
    var events: [Event]

    var visibleEvents: [Event] {
        events
            .filter { $0.status.isVisibleInIsland }
            .sorted { lhs, rhs in
                if lhs.priority != rhs.priority {
                    return lhs.priority > rhs.priority
                }

                return lhs.createdAt < rhs.createdAt
            }
    }

    var pendingCount: Int {
        visibleEvents.count
    }
}

func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
    guard condition() else {
        fputs("FAIL: \(message)\n", stderr)
        exit(1)
    }
}

let low = Event(
    source: .fileWatcher,
    kind: .file,
    title: "Old low priority",
    summary: "Downloads changed",
    priority: .low,
    createdAt: .now.addingTimeInterval(-120)
)
let urgentNew = Event(
    source: .codex,
    kind: .task,
    title: "Codex needs approval",
    summary: "A command is waiting",
    priority: .urgent,
    createdAt: .now
)
let urgentOld = Event(
    source: .clipboard,
    kind: .clipboard,
    title: "Copied token",
    summary: "Clipboard contains a code",
    priority: .urgent,
    createdAt: .now.addingTimeInterval(-60)
)

let sortedStore = Store(events: [low, urgentNew, urgentOld])
expect(
    sortedStore.visibleEvents.map(\.id) == [urgentOld.id, urgentNew.id, low.id],
    "visible events should sort by priority desc, then creation date asc"
)

let pending = Event(
    source: .fileWatcher,
    kind: .file,
    title: "New screenshot",
    summary: "Ready to classify"
)
let completed = Event(
    source: .fileWatcher,
    kind: .file,
    title: "Archived invoice",
    summary: "Moved to Finance",
    status: .completed,
    priority: .high,
    createdAt: .now.addingTimeInterval(-20)
)
let dismissed = Event(
    source: .webMonitor,
    kind: .webChange,
    title: "Ignored price update",
    summary: "User dismissed",
    status: .dismissed,
    priority: .urgent,
    createdAt: .now.addingTimeInterval(-30)
)

let visibilityStore = Store(events: [dismissed, completed, pending])
expect(visibilityStore.visibleEvents.map(\.id) == [pending.id], "completed and dismissed events should be hidden")
expect(visibilityStore.pendingCount == 1, "pendingCount should count visible island events")

print("event store verification passed")
