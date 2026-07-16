# BooBar Smart Notes Phase 5 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a tested local Smart Notes loop that turns clipboard, file, and web events into durable searchable island notes.

**Architecture:** Add a pure `SmartNote` model and JSON store, then integrate note loading, searching, auto-creation, and removal into `UBarModel`. Add a pure `SmartNotesSnapshot` plus a focused SwiftUI `SmartNotesDashboardView`, then route a new Smart Notes tab from `IslandExpandedView`.

**Tech Stack:** Swift 5, SwiftUI, Swift Testing, existing `AppSettings`, `UBarModel`, `IslandEvent`, `IslandDashboardTabs`, and JSON store patterns.

---

## Scope And Assumptions

This plan implements `docs/superpowers/specs/2026-06-17-boobar-smart-notes-phase-5-design.md`.

It deliberately does not add cloud sync, account state, billing, token purchase, Chrome extension bridging, manual rich text editing, OCR, external APIs, or paste-onto-window behavior. It uses only current local settings and events.

The current worktree is broad and dirty from earlier phases. Do not revert unrelated changes or deleted starter files. Use unique DerivedData paths for all Xcode commands. Do not commit unless the user explicitly asks.

## File Structure

- Create `ubar/App/SmartNoteStore.swift`: `SmartNote`, search helpers, store protocol, and JSON store.
- Modify `ubar/App/UBarModel.swift`: load/persist notes, search/remove APIs, and event auto-creation.
- Modify `ubarTests/UBarModelTests.swift`: note store and model behavior tests.
- Create `ubar/Island/SmartNotesSnapshot.swift`: pure display snapshot for note rows and empty states.
- Create `ubar/Island/SmartNotesDashboardView.swift`: searchable island panel for notes.
- Modify `ubar/Island/IslandDashboardTabs.swift`: add `.smartNotes` and visibility rules.
- Modify `ubar/Island/IslandExpandedView.swift`: route `.smartNotes` to `SmartNotesDashboardView`.
- Modify `ubarTests/IslandDashboardSnapshotTests.swift`: snapshot, tab visibility, and layout tests.

---

### Task 1: Smart Note Model, Store, And Model Integration

**Files:**
- Create: `ubar/App/SmartNoteStore.swift`
- Modify: `ubar/App/UBarModel.swift`
- Test: `ubarTests/UBarModelTests.swift`

- [ ] **Step 1: Add failing Smart Note store/search/model tests**

Add these tests inside `struct UBarModelTests` in `ubarTests/UBarModelTests.swift`:

```swift
    @Test
    func smartNoteJSONStoreRoundTripsAndMissingFileLoadsEmpty() throws {
        let folder = try ModelTemporaryFolder()
        let fileURL = folder.url.appending(path: "smart-notes.json")
        let store = JSONSmartNoteStore(fileURL: fileURL)
        let note = SmartNote(
            title: "Clipboard JSON",
            body: "{\"ok\":true}",
            sourceKind: .clipboard,
            tags: ["clipboard", "json"],
            createdAt: Date(timeIntervalSince1970: 1_781_568_000),
            updatedAt: Date(timeIntervalSince1970: 1_781_568_000)
        )

        #expect(try store.load().isEmpty)

        try store.save([note])
        let loaded = try store.load()

        #expect(loaded == [note])
    }

    @Test
    func smartNotesSearchesTextTagsSourceAndOrdersDeterministically() {
        let now = Date(timeIntervalSince1970: 1_781_568_000)
        let older = SmartNote(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            title: "Release notes",
            body: "BooBar launch checklist",
            sourceKind: .web,
            sourceURL: URL(string: "https://boobar.app/changelog")!,
            tags: ["web", "boobar.app"],
            createdAt: now.addingTimeInterval(-120),
            updatedAt: now.addingTimeInterval(-120)
        )
        let newer = SmartNote(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
            title: "Invoice reminder",
            body: "Archive the receipt",
            sourceKind: .file,
            sourceURL: URL(filePath: "/tmp/invoice.pdf"),
            tags: ["file", "finance", "pdf"],
            createdAt: now.addingTimeInterval(-60),
            updatedAt: now.addingTimeInterval(-60)
        )

        let notes = [older, newer]

        #expect(notes.searchedSmartNotes(by: "").map(\.title) == ["Invoice reminder", "Release notes"])
        #expect(notes.searchedSmartNotes(by: "receipt finance").map(\.title) == ["Invoice reminder"])
        #expect(notes.searchedSmartNotes(by: "web boobar").map(\.title) == ["Release notes"])
        #expect(notes.searchedSmartNotes(by: "invoice.pdf").map(\.title) == ["Invoice reminder"])
    }

    @Test
    func modelLoadsSearchesAndRemovesSmartNotes() throws {
        let note = SmartNote(
            title: "Existing note",
            body: "Loaded from disk",
            sourceKind: .clipboard,
            tags: ["clipboard"]
        )
        let noteStore = InMemorySmartNoteStore(notes: [note])
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: nil,
            smartNoteStore: noteStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        #expect(model.smartNotes.map(\.title) == ["Existing note"])
        #expect(model.searchSmartNotes(query: "disk").map(\.id) == [note.id])

        model.removeSmartNote(note)

        #expect(model.smartNotes.isEmpty)
        #expect(noteStore.savedNotes?.isEmpty == true)
    }

    @Test
    func refreshAutoCreatesSmartNotesOnlyWhenEnabled() throws {
        let noteStore = InMemorySmartNoteStore()
        let model = UBarModel(
            settings: AppSettings(
                watchDownloads: false,
                watchClipboard: true,
                showCodexStatus: false,
                monitorWebPages: false,
                developerFeatures: DeveloperFeaturePreferences(smartNotes: true)
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: nil,
            smartNoteStore: noteStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: [
                    ClipboardEntry(text: "{\"ok\":true}", createdAt: .now)
                ]),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        try model.refresh()

        #expect(model.smartNotes.map(\.sourceKind) == [.clipboard])
        #expect(model.smartNotes.first?.tags.contains("json") == true)
        #expect(noteStore.savedNotes?.count == 1)
    }

    @Test
    func refreshSkipsSmartNoteAutoCreationWhenDisabled() throws {
        let noteStore = InMemorySmartNoteStore()
        let model = UBarModel(
            settings: AppSettings(
                watchDownloads: false,
                watchClipboard: true,
                showCodexStatus: false,
                developerFeatures: DeveloperFeaturePreferences(smartNotes: false)
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: nil,
            smartNoteStore: noteStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: [
                    ClipboardEntry(text: "save this", createdAt: .now)
                ]),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        try model.refresh()

        #expect(model.smartNotes.isEmpty)
        #expect(noteStore.savedNotes == nil)
    }

    @Test
    func smartNoteAutoCreationDeduplicatesRepeatedEventsAndCoversFileAndWeb() throws {
        let noteStore = InMemorySmartNoteStore()
        let fileURL = URL(filePath: "/tmp/invoice.pdf")
        let webURL = URL(string: "https://boobar.app/")!
        let fileEvent = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Invoice PDF",
            summary: "Finance document",
            resourceURL: fileURL
        )
        let webEvent = IslandEvent(
            source: .webMonitor,
            kind: .webChange,
            title: "BooBar changed",
            summary: "Landing page changed",
            resourceURL: webURL
        )
        let model = UBarModel(
            settings: AppSettings(
                watchDownloads: false,
                watchClipboard: false,
                showCodexStatus: false,
                developerFeatures: DeveloperFeaturePreferences(smartNotes: true)
            ),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: nil,
            smartNoteStore: noteStore,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            ),
            store: IslandEventStore()
        )

        try model.saveSmartNote(for: fileEvent)
        let firstFileNote = try #require(model.smartNotes.first(where: { $0.sourceKind == .file }))
        try model.saveSmartNote(for: fileEvent)
        try model.saveSmartNote(for: webEvent)

        #expect(model.smartNotes.count == 2)
        #expect(model.smartNotes.first(where: { $0.sourceKind == .file })?.id == firstFileNote.id)
        #expect(model.smartNotes.first(where: { $0.sourceKind == .file })?.tags.contains("pdf") == true)
        #expect(model.smartNotes.first(where: { $0.sourceKind == .web })?.tags.contains("boobar.app") == true)
        #expect(noteStore.savedNotes?.count == 2)
    }
```

Add this test helper near the existing in-memory helpers in `UBarModelTests.swift`:

```swift
private final class InMemorySmartNoteStore: SmartNoteStoring {
    var notes: [SmartNote]
    var savedNotes: [SmartNote]?

    init(notes: [SmartNote] = []) {
        self.notes = notes
    }

    func load() throws -> [SmartNote] {
        notes
    }

    func save(_ notes: [SmartNote]) throws {
        savedNotes = notes
        self.notes = notes
    }
}
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-smart-notes-phase-5-task-1-red -only-testing:ubarTests/UBarModelTests/smartNoteJSONStoreRoundTripsAndMissingFileLoadsEmpty -only-testing:ubarTests/UBarModelTests/smartNotesSearchesTextTagsSourceAndOrdersDeterministically -only-testing:ubarTests/UBarModelTests/modelLoadsSearchesAndRemovesSmartNotes -only-testing:ubarTests/UBarModelTests/refreshAutoCreatesSmartNotesOnlyWhenEnabled -only-testing:ubarTests/UBarModelTests/refreshSkipsSmartNoteAutoCreationWhenDisabled -only-testing:ubarTests/UBarModelTests/smartNoteAutoCreationDeduplicatesRepeatedEventsAndCoversFileAndWeb
```

Expected: FAIL because `SmartNote`, `JSONSmartNoteStore`, and `smartNoteStore` integration do not exist.

- [ ] **Step 3: Create `SmartNoteStore.swift`**

Create `ubar/App/SmartNoteStore.swift`:

```swift
import Foundation

struct SmartNote: Identifiable, Equatable, Codable {
    enum SourceKind: String, Codable, Equatable, CaseIterable {
        case clipboard
        case file
        case web

        var displayName: String {
            switch self {
            case .clipboard:
                "Clipboard"
            case .file:
                "File"
            case .web:
                "Web"
            }
        }

        var symbolName: String {
            switch self {
            case .clipboard:
                "doc.on.clipboard"
            case .file:
                "doc.text.magnifyingglass"
            case .web:
                "globe"
            }
        }
    }

    let id: UUID
    var title: String
    var body: String
    var sourceKind: SourceKind
    var sourceURL: URL?
    var tags: [String]
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        body: String,
        sourceKind: SourceKind,
        sourceURL: URL? = nil,
        tags: [String] = [],
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.sourceKind = sourceKind
        self.sourceURL = sourceURL
        self.tags = Self.normalizedTags(tags)
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var searchableText: String {
        ([title, body, sourceKind.displayName, sourceKind.rawValue, sourceURL?.absoluteString, sourceURL?.path] + tags)
            .compactMap(\.self)
            .joined(separator: " ")
            .lowercased()
    }

    var dedupeKey: String {
        [
            sourceKind.rawValue,
            title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            body.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            sourceURL?.standardizedFileURL.absoluteString ?? ""
        ]
        .joined(separator: "|")
    }

    private static func normalizedTags(_ tags: [String]) -> [String] {
        var seen: Set<String> = []
        return tags.compactMap { tag in
            let normalized = tag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !normalized.isEmpty, seen.insert(normalized).inserted else {
                return nil
            }
            return normalized
        }
    }
}

protocol SmartNoteStoring: AnyObject {
    func load() throws -> [SmartNote]
    func save(_ notes: [SmartNote]) throws
}

final class JSONSmartNoteStore: SmartNoteStoring {
    private let fileURL: URL
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(
        fileURL: URL = JSONSmartNoteStore.defaultFileURL(),
        fileManager: FileManager = .default
    ) {
        self.fileURL = fileURL
        self.fileManager = fileManager
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    }

    func load() throws -> [SmartNote] {
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return []
        }

        let data = try Data(contentsOf: fileURL)
        return try decoder.decode([SmartNote].self, from: data)
    }

    func save(_ notes: [SmartNote]) throws {
        let folderURL = fileURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)
        let data = try encoder.encode(notes)
        try data.write(to: fileURL, options: [.atomic])
    }

    static func defaultFileURL() -> URL {
        let supportFolder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.temporaryDirectory
        return supportFolder
            .appending(path: "UBar", directoryHint: .isDirectory)
            .appending(path: "smart-notes.json")
    }
}

extension Array where Element == SmartNote {
    func searchedSmartNotes(by query: String) -> [SmartNote] {
        let terms = query
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)

        guard !terms.isEmpty else {
            return sortedBySmartNoteRecency()
        }

        return filter { note in
            terms.allSatisfy { note.searchableText.contains($0) }
        }
        .sortedBySmartNoteRecency()
    }

    func sortedBySmartNoteRecency() -> [SmartNote] {
        sorted { lhs, rhs in
            if lhs.updatedAt != rhs.updatedAt {
                return lhs.updatedAt > rhs.updatedAt
            }

            let titleComparison = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
            if titleComparison != .orderedSame {
                return titleComparison == .orderedAscending
            }

            return lhs.id.uuidString < rhs.id.uuidString
        }
    }
}
```

- [ ] **Step 4: Integrate Smart Notes into `UBarModel`**

Edit `ubar/App/UBarModel.swift`:

1. Add the published notes property after `fileCards`:

```swift
    @Published private(set) var smartNotes: [SmartNote] = []
```

2. Add the store property after `fileCardStore`:

```swift
    private let smartNoteStore: SmartNoteStoring?
```

3. Add the initializer parameter after `fileCardStore`:

```swift
        smartNoteStore: SmartNoteStoring? = JSONSmartNoteStore(),
```

4. Load notes after loading file cards:

```swift
        let loadedNotes: [SmartNote]
        do {
            loadedNotes = try smartNoteStore?.load() ?? []
        } catch {
            loadedNotes = []
            bootStatus = .warning("Smart notes unavailable", message: error.localizedDescription)
        }
```

5. Assign store and sorted notes after assigning `fileCardStore` and `fileCards`:

```swift
        self.smartNoteStore = smartNoteStore
        self.smartNotes = loadedNotes.sortedBySmartNoteRecency()
```

6. In `refresh()`, after `autoCreateFileCardIfNeeded(for: event)`, add:

```swift
            autoCreateSmartNoteIfNeeded(for: event)
```

7. Add public APIs near file card APIs:

```swift
    func searchSmartNotes(query: String) -> [SmartNote] {
        smartNotes.searchedSmartNotes(by: query)
    }

    func saveSmartNote(for event: IslandEvent) throws {
        guard let note = SmartNoteFactory().note(from: event) else {
            throw SmartNoteError.unsupportedEvent
        }

        if let index = smartNotes.firstIndex(where: { $0.dedupeKey == note.dedupeKey }) {
            smartNotes[index].title = note.title
            smartNotes[index].body = note.body
            smartNotes[index].sourceURL = note.sourceURL
            smartNotes[index].tags = note.tags
            smartNotes[index].updatedAt = .now
        } else {
            smartNotes.append(note)
        }

        smartNotes = smartNotes.sortedBySmartNoteRecency()
        try persistSmartNotes()
    }

    func removeSmartNote(_ note: SmartNote) {
        smartNotes.removeAll { $0.id == note.id }
        do {
            try persistSmartNotes()
            runtimeStatus = .info("Smart note removed", message: note.title)
        } catch {
            runtimeStatus = .error("Smart note save failed", message: error.localizedDescription)
        }
    }
```

8. Add private helpers near file card helpers:

```swift
    private func autoCreateSmartNoteIfNeeded(for event: IslandEvent) {
        guard settings.developerFeatures.smartNotes else {
            return
        }

        do {
            try saveSmartNote(for: event)
        } catch SmartNoteError.unsupportedEvent {
        } catch {
            runtimeStatus = .warning("Smart note not saved", message: error.localizedDescription)
        }
    }

    private func persistSmartNotes() throws {
        try smartNoteStore?.save(smartNotes)
    }
```

9. Add the factory and error enum after `FileCardError`:

```swift
enum SmartNoteError: LocalizedError {
    case unsupportedEvent

    var errorDescription: String? {
        switch self {
        case .unsupportedEvent:
            "Only clipboard, file, and web events can be saved as smart notes."
        }
    }
}

private struct SmartNoteFactory {
    func note(from event: IslandEvent) -> SmartNote? {
        switch (event.source, event.kind) {
        case (.clipboard, .clipboard):
            return SmartNote(
                title: event.title,
                body: event.summary,
                sourceKind: .clipboard,
                tags: clipboardTags(for: event)
            )
        case (.fileWatcher, .file):
            return SmartNote(
                title: event.title,
                body: event.summary,
                sourceKind: .file,
                sourceURL: event.resourceURL,
                tags: fileTags(for: event)
            )
        case (.webMonitor, .webChange):
            return SmartNote(
                title: event.title,
                body: event.summary,
                sourceKind: .web,
                sourceURL: event.resourceURL,
                tags: webTags(for: event)
            )
        default:
            return nil
        }
    }

    private func clipboardTags(for event: IslandEvent) -> [String] {
        let text = "\(event.title) \(event.summary)".lowercased()
        var tags = ["clipboard"]
        if text.contains("link") || text.contains("http://") || text.contains("https://") {
            tags.append("link")
        }
        if text.contains("json") || text.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("{") {
            tags.append("json")
        }
        if text.contains("secret") || text.contains("token") || text.contains("password") {
            tags.append("secret")
        }
        return tags
    }

    private func fileTags(for event: IslandEvent) -> [String] {
        var tags = ["file"]
        let extensionTag = event.resourceURL?.pathExtension.lowercased()
        if let extensionTag, !extensionTag.isEmpty {
            tags.append(extensionTag)
        }
        let text = "\(event.title) \(event.summary) \(extensionTag ?? "")".lowercased()
        if text.contains("invoice") || text.contains("receipt") || text.contains("finance") {
            tags.append("finance")
        }
        if ["png", "jpg", "jpeg", "heic", "webp"].contains(extensionTag) {
            tags.append("image")
        }
        if ["swift", "js", "ts", "py", "json", "md"].contains(extensionTag) {
            tags.append("code")
        }
        if ["zip", "dmg", "pkg"].contains(extensionTag) {
            tags.append("package")
        }
        return tags
    }

    private func webTags(for event: IslandEvent) -> [String] {
        var tags = ["web"]
        if let host = event.resourceURL?.host?.lowercased() {
            tags.append(host)
        }
        return tags
    }
}
```

- [ ] **Step 5: Run Task 1 green tests**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-smart-notes-phase-5-task-1-green -only-testing:ubarTests/UBarModelTests/smartNoteJSONStoreRoundTripsAndMissingFileLoadsEmpty -only-testing:ubarTests/UBarModelTests/smartNotesSearchesTextTagsSourceAndOrdersDeterministically -only-testing:ubarTests/UBarModelTests/modelLoadsSearchesAndRemovesSmartNotes -only-testing:ubarTests/UBarModelTests/refreshAutoCreatesSmartNotesOnlyWhenEnabled -only-testing:ubarTests/UBarModelTests/refreshSkipsSmartNoteAutoCreationWhenDisabled -only-testing:ubarTests/UBarModelTests/smartNoteAutoCreationDeduplicatesRepeatedEventsAndCoversFileAndWeb
```

Expected: `TEST SUCCEEDED`.

---

### Task 2: Smart Notes Snapshot And Tab Routing

**Files:**
- Create: `ubar/Island/SmartNotesSnapshot.swift`
- Modify: `ubar/Island/IslandDashboardTabs.swift`
- Test: `ubarTests/IslandDashboardSnapshotTests.swift`

- [ ] **Step 1: Add failing snapshot and tab tests**

Add these tests inside `struct IslandDashboardSnapshotTests`:

```swift
    @Test
    func smartNotesSnapshotFormatsRowsCountsTagsAndEmptyStates() {
        let now = Date(timeIntervalSince1970: 1_781_568_000)
        let notes = [
            SmartNote(
                title: "Clipboard JSON",
                body: "{\"ok\":true}",
                sourceKind: .clipboard,
                tags: ["clipboard", "json"],
                createdAt: now.addingTimeInterval(-120),
                updatedAt: now.addingTimeInterval(-60)
            ),
            SmartNote(
                title: "Invoice PDF",
                body: "Finance document",
                sourceKind: .file,
                sourceURL: URL(filePath: "/tmp/invoice.pdf"),
                tags: ["file", "finance", "pdf"],
                createdAt: now.addingTimeInterval(-240),
                updatedAt: now.addingTimeInterval(-240)
            )
        ]

        let snapshot = SmartNotesSnapshot(notes: notes, query: "", now: now)

        #expect(snapshot.titleText == "2 smart notes")
        #expect(snapshot.emptyMessage == nil)
        #expect(snapshot.rows.map(\.title) == ["Clipboard JSON", "Invoice PDF"])
        #expect(snapshot.rows.first?.sourceText == "Clipboard")
        #expect(snapshot.rows.first?.tagText == "clipboard · json")
        #expect(snapshot.rows.first?.ageText == "1m")

        let filtered = SmartNotesSnapshot(notes: notes, query: "finance", now: now)
        #expect(filtered.titleText == "1 matching note")
        #expect(filtered.rows.map(\.title) == ["Invoice PDF"])

        let empty = SmartNotesSnapshot(notes: [], query: "", now: now)
        #expect(empty.titleText == "No smart notes")
        #expect(empty.emptyMessage == "Smart notes appear after clipboard, file, or web signals.")

        let noMatches = SmartNotesSnapshot(notes: notes, query: "missing", now: now)
        #expect(noMatches.titleText == "No matches")
        #expect(noMatches.emptyMessage == "No notes match missing.")
    }

    @Test
    func smartNotesTabIsVisibleWhenEnabledOrNotesExist() {
        var settings = AppSettings()
        settings.developerFeatures.smartNotes = false

        #expect(!IslandDashboardTab.visibleTabs(for: settings, fileCardCount: 0, smartNoteCount: 0).contains(.smartNotes))
        #expect(IslandDashboardTab.visibleTabs(for: settings, fileCardCount: 0, smartNoteCount: 1).contains(.smartNotes))

        settings.developerFeatures.smartNotes = true
        #expect(IslandDashboardTab.visibleTabs(for: settings, fileCardCount: 0, smartNoteCount: 0).contains(.smartNotes))
    }
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-smart-notes-phase-5-task-2-red -only-testing:ubarTests/IslandDashboardSnapshotTests/smartNotesSnapshotFormatsRowsCountsTagsAndEmptyStates -only-testing:ubarTests/IslandDashboardSnapshotTests/smartNotesTabIsVisibleWhenEnabledOrNotesExist
```

Expected: FAIL because `SmartNotesSnapshot`, `.smartNotes`, and the `smartNoteCount` visible-tab parameter do not exist.

- [ ] **Step 3: Create `SmartNotesSnapshot.swift`**

Create `ubar/Island/SmartNotesSnapshot.swift`:

```swift
import Foundation

struct SmartNotesSnapshot: Equatable {
    let titleText: String
    let emptyMessage: String?
    let rows: [Row]

    init(notes: [SmartNote], query: String, now: Date = .now) {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = notes.searchedSmartNotes(by: trimmedQuery)

        rows = matches.map { Row(note: $0, now: now) }
        titleText = Self.titleText(count: rows.count, isFiltering: !trimmedQuery.isEmpty)
        if rows.isEmpty {
            emptyMessage = trimmedQuery.isEmpty
                ? "Smart notes appear after clipboard, file, or web signals."
                : "No notes match \(trimmedQuery)."
        } else {
            emptyMessage = nil
        }
    }

    private static func titleText(count: Int, isFiltering: Bool) -> String {
        if isFiltering {
            switch count {
            case 0:
                return "No matches"
            case 1:
                return "1 matching note"
            default:
                return "\(count) matching notes"
            }
        }

        switch count {
        case 0:
            return "No smart notes"
        case 1:
            return "1 smart note"
        default:
            return "\(count) smart notes"
        }
    }

    struct Row: Identifiable, Equatable {
        let id: UUID
        let title: String
        let bodyText: String
        let sourceText: String
        let sourceIconName: String
        let tagText: String
        let ageText: String

        init(note: SmartNote, now: Date) {
            id = note.id
            title = note.title
            bodyText = note.body
            sourceText = note.sourceKind.displayName
            sourceIconName = note.sourceKind.symbolName
            tagText = note.tags.joined(separator: " · ")
            ageText = IslandDashboardSnapshot.relativeAgeText(from: note.updatedAt, to: now)
        }
    }
}
```

- [ ] **Step 4: Add Smart Notes tab routing data**

Edit `ubar/Island/IslandDashboardTabs.swift`:

1. Add `.smartNotes` after `.fileCards`.
2. Add symbol:

```swift
        case .smartNotes:
            "note.text"
```

3. Add help:

```swift
        case .smartNotes:
            "Smart Notes"
```

4. Change the visible-tabs signature:

```swift
    static func visibleTabs(for settings: AppSettings, fileCardCount: Int = 0, smartNoteCount: Int = 0) -> [IslandDashboardTab] {
```

5. Add this after the file cards block:

```swift
        if settings.developerFeatures.smartNotes || smartNoteCount > 0 {
            tabs.append(.smartNotes)
        }
```

- [ ] **Step 5: Run Task 2 green tests**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-smart-notes-phase-5-task-2-green -only-testing:ubarTests/IslandDashboardSnapshotTests/smartNotesSnapshotFormatsRowsCountsTagsAndEmptyStates -only-testing:ubarTests/IslandDashboardSnapshotTests/smartNotesTabIsVisibleWhenEnabledOrNotesExist
```

Expected: `TEST SUCCEEDED`.

---

### Task 3: Smart Notes Island Panel Rendering

**Files:**
- Create: `ubar/Island/SmartNotesDashboardView.swift`
- Modify: `ubar/Island/IslandExpandedView.swift`
- Test: `ubarTests/IslandDashboardSnapshotTests.swift`

- [ ] **Step 1: Add failing panel layout test**

Add this test inside `struct IslandDashboardSnapshotTests`:

```swift
    @Test
    func smartNotesPanelLayoutFitsDefaultExpandedIslandContentWidth() {
        let availableContentWidth = IslandAppearancePreferences().maximumPanelWidth - 36

        #expect(SmartNotesDashboardView.layout.contentWidth <= availableContentWidth)
        #expect(SmartNotesDashboardView.layout.rowMinimumHeight >= 68)
    }
```

- [ ] **Step 2: Run test and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-smart-notes-phase-5-task-3-red -only-testing:ubarTests/IslandDashboardSnapshotTests/smartNotesPanelLayoutFitsDefaultExpandedIslandContentWidth
```

Expected: FAIL because `SmartNotesDashboardView` does not exist.

- [ ] **Step 3: Create `SmartNotesDashboardView.swift`**

Create `ubar/Island/SmartNotesDashboardView.swift`:

```swift
import SwiftUI

struct SmartNotesDashboardView: View {
    @ObservedObject var model: UBarModel
    @State private var query = ""

    static let layout = Layout()

    struct Layout {
        let contentWidth: Double = 584
        let rowMinimumHeight: Double = 72
    }

    private var snapshot: SmartNotesSnapshot {
        SmartNotesSnapshot(notes: model.smartNotes, query: query)
    }

    var body: some View {
        let snapshot = snapshot

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.white.opacity(0.55))
                TextField("Search smart notes", text: $query)
                    .textFieldStyle(.plain)
                    .foregroundStyle(.white)
            }
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .padding(.horizontal, 14)
            .frame(height: 42)
            .background(BooBarTheme.islandCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            Text(snapshot.titleText)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(BooBarTheme.islandGreen)

            if let emptyMessage = snapshot.emptyMessage {
                Text(emptyMessage)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.58))
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .background(BooBarTheme.islandCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(snapshot.rows) { row in
                            SmartNoteRow(row: row) {
                                if let note = model.smartNotes.first(where: { $0.id == row.id }) {
                                    model.removeSmartNote(note)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct SmartNoteRow: View {
    let row: SmartNotesSnapshot.Row
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: row.sourceIconName)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(BooBarTheme.islandGreen)
                .frame(width: 38, height: 38)
                .background(BooBarTheme.islandGreen.opacity(0.16), in: RoundedRectangle(cornerRadius: 9))

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(row.title)
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(row.sourceText)
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .foregroundStyle(BooBarTheme.islandGreen)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(BooBarTheme.islandGreen.opacity(0.13), in: Capsule())
                }

                Text(row.bodyText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(1)

                Text(metadataText)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.42))
                    .lineLimit(1)
            }

            Spacer()

            Button(action: onRemove) {
                Image(systemName: "trash")
            }
            .buttonStyle(IslandIconButtonStyle())
            .help("Remove smart note")
        }
        .padding(10)
        .frame(minHeight: SmartNotesDashboardView.layout.rowMinimumHeight)
        .background(BooBarTheme.islandCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private var metadataText: String {
        [row.tagText.isEmpty ? nil : row.tagText, row.ageText]
            .compactMap(\.self)
            .joined(separator: " · ")
    }
}
```

- [ ] **Step 4: Route Smart Notes tab from `IslandExpandedView`**

Edit `ubar/Island/IslandExpandedView.swift`:

1. Change `visibleTabs` to include note count:

```swift
        IslandDashboardTab.visibleTabs(
            for: model.settings,
            fileCardCount: model.fileCards.count,
            smartNoteCount: model.smartNotes.count
        )
```

2. Add the switch branch after `.fileCards`:

```swift
                case .smartNotes:
                    SmartNotesDashboardView(model: model)
```

- [ ] **Step 5: Run Task 3 green test**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-smart-notes-phase-5-task-3-green -only-testing:ubarTests/IslandDashboardSnapshotTests/smartNotesPanelLayoutFitsDefaultExpandedIslandContentWidth
```

Expected: `TEST SUCCEEDED`.

---

### Task 4: Final Verification And Review

**Files:**
- All files changed by Tasks 1-3.

- [ ] **Step 1: Run full non-UI test suite**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-smart-notes-phase-5-final-tests -skip-testing:ubarUITests
```

Expected: `TEST SUCCEEDED`.

- [ ] **Step 2: Run final build**

Run:

```bash
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-smart-notes-phase-5-final-build CODE_SIGNING_ALLOWED=NO
```

Expected: `BUILD SUCCEEDED`.

- [ ] **Step 3: Request final review**

Dispatch a final reviewer with this prompt:

```text
Review the BooBar Smart Notes Phase 5 implementation against docs/superpowers/specs/2026-06-17-boobar-smart-notes-phase-5-design.md and docs/superpowers/plans/2026-06-17-boobar-smart-notes-phase-5.md. Focus on SmartNote persistence/search, UBarModel auto-creation and deduplication, disabled behavior, tab visibility, SmartNotesSnapshot formatting, SwiftUI layout fit, and test coverage. Report Critical/Important/Minor issues with file paths and line numbers. Do not modify files.
```

- [ ] **Step 4: Address review feedback**

If the reviewer reports Critical or Important issues, fix them and rerun the relevant tests plus final verification commands. Minor issues can be documented unless they are quick and clearly in scope.

- [ ] **Step 5: Summarize Phase 5 status**

Report:

- Key files changed.
- Test/build commands and results.
- Final reviewer result.
- Any residual test gaps.
- That no commit was made unless the user explicitly asked for one.
