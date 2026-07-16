# BooBar File Cards Phase 2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn UBar file cards from hidden JSON records into a visible BooBar-style recovery/search workflow in the expanded island.

**Architecture:** Add deterministic file-card classification and display snapshots before wiring SwiftUI. Keep filesystem effects in `UBarModel` and `SystemWorkflowActionRunner`; keep search/ranking and metadata formatting pure so tests can prove behavior without launching the app.

**Tech Stack:** Swift 5, SwiftUI, AppKit `NSWorkspace`, Swift Testing, existing `UBarModel`, `FileCardStore`, `WorkflowAction`, and island dashboard components.

---

## Scope And Assumptions

This plan implements the first Phase 2 product loop from `docs/superpowers/specs/2026-06-17-boobar-file-cards-phase-2-design.md`.

It deliberately does not implement weather, billing, account token purchase, Chrome extension bridging, POP3 relay, or smart notes. Those remain separate BooBar parity plans.

The current worktree is already broad and dirty. Do not revert unrelated changes. New Swift files should compile through the existing filesystem-synchronized Xcode groups, but if local Xcode requires manual project entries, update `ubar.xcodeproj/project.pbxproj` in the same style as the existing Phase 1 files.

## File Structure

- Modify `ubar/App/FileCardStore.swift`: add `FileCardKind`, metadata fields, Codable migration, scored search.
- Create `ubar/App/FileCardClassifier.swift`: classify file metadata and suggested destinations.
- Modify `ubar/App/UBarModel.swift`: save richer cards, update cards after moves, expose file-card actions.
- Modify `ubar/Workflow/WorkflowAction.swift`: add file-card action kinds and reusable file-moving result.
- Create `ubar/Island/FileCardSearchSnapshot.swift`: pure display rows for file cards.
- Create `ubar/Island/FileCardDashboardView.swift`: island file-card search/results UI.
- Modify `ubar/Island/IslandDashboardTabs.swift`: add a file-card tab.
- Modify `ubar/Island/IslandExpandedView.swift`: route the file-card tab.
- Modify `ubar/Settings/FileOrganizationSettingsPane.swift`: show indexed card count and newest indexed file.
- Modify tests in `ubarTests/FileCardStoreTests.swift`, `ubarTests/UBarModelTests.swift`, `ubarTests/WorkflowActionTests.swift`, and `ubarTests/IslandDashboardSnapshotTests.swift`.

---

### Task 1: Add File Card Metadata And Classification

**Files:**
- Modify: `ubar/App/FileCardStore.swift`
- Create: `ubar/App/FileCardClassifier.swift`
- Test: `ubarTests/FileCardStoreTests.swift`

- [ ] **Step 1: Write failing metadata and migration tests**

Add these tests to `ubarTests/FileCardStoreTests.swift` inside `struct FileCardStoreTests`.

```swift
    @Test
    func classifierSuggestsMetadataForCommonFileTypes() {
        let classifier = FileCardClassifier()

        let invoice = classifier.classify(
            sourceURL: URL(filePath: "/Users/me/Downloads/invoice-june.pdf"),
            title: "Finance document",
            summary: "Review or archive invoice-june.pdf · Downloads: 144 KB",
            fileSize: 144_000
        )
        let image = classifier.classify(
            sourceURL: URL(filePath: "/Users/me/Desktop/capture.png"),
            title: "Image ready",
            summary: "Inspect or organize capture.png · Desktop: 2 MB",
            fileSize: 2_000_000
        )
        let source = classifier.classify(
            sourceURL: URL(filePath: "/Users/me/project/App.swift"),
            title: "Code file changed",
            summary: "Review App.swift · project: 8 KB",
            fileSize: 8_192
        )

        #expect(invoice.kind == .finance)
        #expect(invoice.tags.contains("finance"))
        #expect(invoice.suggestedDestinationName == "Finance")
        #expect(image.kind == .image)
        #expect(image.suggestedDestinationName == "Images")
        #expect(source.kind == .code)
        #expect(source.suggestedDestinationName == "Code")
    }

    @Test
    func jsonStoreLoadsLegacyFileCardsWithMetadataDefaults() throws {
        let folder = try TemporaryFolder()
        let storeURL = folder.url.appending(path: "legacy-cards.json")
        let legacyJSON = """
        [
          {
            "id" : "00000000-0000-0000-0000-000000000001",
            "title" : "Quarterly report",
            "summary" : "Finance document",
            "sourceURL" : "file:///tmp/report.pdf",
            "tags" : ["finance", "pdf"],
            "createdAt" : 771120000,
            "updatedAt" : 771120000
          }
        ]
        """
        try Data(legacyJSON.utf8).write(to: storeURL)
        let store = JSONFileCardStore(fileURL: storeURL)

        let loaded = try store.load()

        let card = try #require(loaded.first)
        #expect(card.kind == .other)
        #expect(card.fileSize == nil)
        #expect(card.originalFolderName == "tmp")
        #expect(card.suggestedDestinationName == "Inbox")
    }
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-task-1-red -only-testing:ubarTests/FileCardStoreTests
```

Expected: FAIL because `FileCardClassifier`, `FileCardKind`, and the new metadata fields do not exist.

- [ ] **Step 3: Add file-card metadata model**

In `ubar/App/FileCardStore.swift`, add this enum above `struct FileCard`.

```swift
enum FileCardKind: String, Codable, Equatable, CaseIterable {
    case document
    case image
    case archive
    case code
    case finance
    case other

    var displayName: String {
        switch self {
        case .document:
            "Document"
        case .image:
            "Image"
        case .archive:
            "Archive"
        case .code:
            "Code"
        case .finance:
            "Finance"
        case .other:
            "File"
        }
    }
}
```

Replace `FileCard` with this implementation.

```swift
struct FileCard: Identifiable, Equatable, Codable {
    let id: UUID
    var title: String
    var summary: String
    var sourceURL: URL
    var tags: [String]
    var kind: FileCardKind
    var fileSize: Int?
    var originalFolderName: String
    var suggestedDestinationName: String
    var createdAt: Date
    var updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case summary
        case sourceURL
        case tags
        case kind
        case fileSize
        case originalFolderName
        case suggestedDestinationName
        case createdAt
        case updatedAt
    }

    init(
        id: UUID = UUID(),
        title: String,
        summary: String,
        sourceURL: URL,
        tags: [String] = [],
        kind: FileCardKind = .other,
        fileSize: Int? = nil,
        originalFolderName: String? = nil,
        suggestedDestinationName: String = "Inbox",
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.sourceURL = sourceURL
        self.tags = tags
        self.kind = kind
        self.fileSize = fileSize
        self.originalFolderName = originalFolderName ?? sourceURL.deletingLastPathComponent().lastPathComponent
        self.suggestedDestinationName = suggestedDestinationName
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        summary = try container.decode(String.self, forKey: .summary)
        sourceURL = try container.decode(URL.self, forKey: .sourceURL)
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        kind = try container.decodeIfPresent(FileCardKind.self, forKey: .kind) ?? .other
        fileSize = try container.decodeIfPresent(Int.self, forKey: .fileSize)
        originalFolderName = try container.decodeIfPresent(String.self, forKey: .originalFolderName)
            ?? sourceURL.deletingLastPathComponent().lastPathComponent
        suggestedDestinationName = try container.decodeIfPresent(String.self, forKey: .suggestedDestinationName) ?? "Inbox"
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    var searchableText: String {
        ([title, summary, sourceURL.path, kind.displayName, originalFolderName, suggestedDestinationName] + tags)
            .joined(separator: " ")
            .lowercased()
    }
}
```

- [ ] **Step 4: Add deterministic classifier**

Create `ubar/App/FileCardClassifier.swift`.

```swift
import Foundation

struct FileCardClassification: Equatable {
    let kind: FileCardKind
    let tags: [String]
    let fileSize: Int?
    let originalFolderName: String
    let suggestedDestinationName: String
}

struct FileCardClassifier {
    func classify(
        sourceURL: URL,
        title: String,
        summary: String,
        fileSize: Int? = nil
    ) -> FileCardClassification {
        let fileName = sourceURL.lastPathComponent.lowercased()
        let pathExtension = sourceURL.pathExtension.lowercased()
        let haystack = [fileName, title.lowercased(), summary.lowercased()].joined(separator: " ")
        let kind: FileCardKind
        let destination: String

        if haystack.contains("invoice") || haystack.contains("receipt") || haystack.contains("finance") {
            kind = .finance
            destination = "Finance"
        } else if ["png", "jpg", "jpeg", "heic", "webp"].contains(pathExtension) {
            kind = .image
            destination = "Images"
        } else if ["zip", "dmg", "pkg"].contains(pathExtension) {
            kind = .archive
            destination = "Packages"
        } else if ["swift", "js", "ts", "py", "json", "md"].contains(pathExtension) {
            kind = .code
            destination = "Code"
        } else if ["pdf", "doc", "docx", "txt", "rtf"].contains(pathExtension) {
            kind = .document
            destination = "Documents"
        } else {
            kind = .other
            destination = "Inbox"
        }

        var tags = Set<String>()
        tags.insert(kind.rawValue)
        if !pathExtension.isEmpty {
            tags.insert(pathExtension)
        }
        if haystack.contains("screenshot") || haystack.contains("capture") {
            tags.insert("screenshot")
        }

        return FileCardClassification(
            kind: kind,
            tags: tags.sorted(),
            fileSize: fileSize,
            originalFolderName: sourceURL.deletingLastPathComponent().lastPathComponent,
            suggestedDestinationName: destination
        )
    }
}
```

- [ ] **Step 5: Run tests and verify pass**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-task-1-green -only-testing:ubarTests/FileCardStoreTests
```

Expected: TEST SUCCEEDED.

- [ ] **Step 6: Commit**

```bash
git add ubar/App/FileCardStore.swift ubar/App/FileCardClassifier.swift ubarTests/FileCardStoreTests.swift
git commit -m "feat: add file card metadata"
```

---

### Task 2: Add Search Ranking And Display Snapshots

**Files:**
- Modify: `ubar/App/FileCardStore.swift`
- Create: `ubar/Island/FileCardSearchSnapshot.swift`
- Test: `ubarTests/FileCardStoreTests.swift`
- Test: `ubarTests/IslandDashboardSnapshotTests.swift`

- [ ] **Step 1: Write failing search and snapshot tests**

Add this test to `FileCardStoreTests`.

```swift
    @Test
    func rankedSearchPrefersExactTitleThenRecentMatches() {
        let olderExact = FileCard(
            title: "Invoice June",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/invoice-june.pdf"),
            tags: ["finance", "pdf"],
            kind: .finance,
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        let recentSummary = FileCard(
            title: "Report",
            summary: "Invoice export",
            sourceURL: URL(filePath: "/tmp/report.pdf"),
            tags: ["finance", "pdf"],
            kind: .finance,
            updatedAt: Date(timeIntervalSince1970: 200)
        )
        let unrelated = FileCard(
            title: "Screenshot",
            summary: "Image",
            sourceURL: URL(filePath: "/tmp/capture.png"),
            tags: ["image", "png"],
            kind: .image,
            updatedAt: Date(timeIntervalSince1970: 300)
        )

        #expect([recentSummary, unrelated, olderExact].searched(by: "invoice").map(\.id) == [olderExact.id, recentSummary.id])
    }
```

Add this test to `IslandDashboardSnapshotTests`.

```swift
    @Test
    func fileCardSearchSnapshotFormatsRowsAndEmptyState() {
        let updatedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let card = FileCard(
            title: "Invoice June",
            summary: "Finance document",
            sourceURL: URL(filePath: "/Users/me/Downloads/invoice-june.pdf"),
            tags: ["finance", "pdf"],
            kind: .finance,
            fileSize: 144_000,
            originalFolderName: "Downloads",
            suggestedDestinationName: "Finance",
            updatedAt: updatedAt
        )

        let snapshot = FileCardSearchSnapshot(
            cards: [card],
            query: "bill",
            now: updatedAt.addingTimeInterval(120)
        )

        #expect(snapshot.title == "1 file card")
        #expect(snapshot.emptyMessage == nil)
        #expect(snapshot.rows.first?.kindText == "Finance")
        #expect(snapshot.rows.first?.sizeText == "144 KB")
        #expect(snapshot.rows.first?.locationText == "Downloads")
        #expect(snapshot.rows.first?.suggestionText == "Move to Finance")
        #expect(snapshot.rows.first?.ageText == "2m")

        let empty = FileCardSearchSnapshot(cards: [], query: "receipt", now: updatedAt)
        #expect(empty.title == "No file cards")
        #expect(empty.emptyMessage == "No saved cards match receipt.")
    }
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-task-2-red -only-testing:ubarTests/FileCardStoreTests/rankedSearchPrefersExactTitleThenRecentMatches -only-testing:ubarTests/IslandDashboardSnapshotTests/fileCardSearchSnapshotFormatsRowsAndEmptyState
```

Expected: FAIL because search ranking is still unscored and `FileCardSearchSnapshot` does not exist.

- [ ] **Step 3: Replace search sorting with scored ranking**

In `FileCardStore.swift`, update `searched(by:)` and add helper scoring methods inside `extension Array where Element == FileCard`.

```swift
    func searched(by query: String) -> [FileCard] {
        let rawTerms = query
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
        let termGroups = Self.expandedSearchTermGroups(rawTerms)

        guard !termGroups.isEmpty else {
            return sortedByRecentUpdate()
        }

        return compactMap { card -> (card: FileCard, score: Int)? in
            guard termGroups.allSatisfy({ group in
                group.contains { card.searchableText.contains($0) }
            }) else {
                return nil
            }

            return (card, Self.searchScore(for: card, termGroups: termGroups))
        }
        .sorted { lhs, rhs in
            if lhs.score != rhs.score {
                return lhs.score > rhs.score
            }
            return lhs.card.updatedAt > rhs.card.updatedAt
        }
        .map(\.card)
    }

    private static func searchScore(for card: FileCard, termGroups: [[String]]) -> Int {
        termGroups.reduce(0) { score, group in
            let title = card.title.lowercased()
            let tags = card.tags.map(\.lowercased)
            let best = group.map { term -> Int in
                if title.contains(term) {
                    return 30
                }
                if tags.contains(term) || card.kind.rawValue == term {
                    return 20
                }
                if card.summary.lowercased().contains(term) {
                    return 10
                }
                return 1
            }.max() ?? 0
            return score + best
        }
    }
```

- [ ] **Step 4: Add file-card display snapshot**

Create `ubar/Island/FileCardSearchSnapshot.swift`.

```swift
import Foundation

struct FileCardSearchSnapshot: Equatable {
    let title: String
    let emptyMessage: String?
    let rows: [Row]

    init(cards: [FileCard], query: String, now: Date = .now) {
        let searchedCards = cards.searched(by: query)
        rows = searchedCards.map { Row(card: $0, now: now) }

        if rows.isEmpty {
            title = "No file cards"
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            emptyMessage = trimmed.isEmpty ? "Saved cards from watched folders will appear here." : "No saved cards match \(trimmed)."
        } else {
            title = rows.count == 1 ? "1 file card" : "\(rows.count) file cards"
            emptyMessage = nil
        }
    }

    struct Row: Identifiable, Equatable {
        let id: UUID
        let title: String
        let summary: String
        let kindText: String
        let sizeText: String
        let locationText: String
        let suggestionText: String
        let tagText: String
        let ageText: String

        init(card: FileCard, now: Date) {
            id = card.id
            title = card.title
            summary = card.summary
            kindText = card.kind.displayName
            sizeText = card.fileSize.map {
                ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file)
            } ?? "Unknown size"
            locationText = card.originalFolderName
            suggestionText = "Move to \(card.suggestedDestinationName)"
            tagText = card.tags.prefix(3).joined(separator: " · ")
            ageText = Self.ageText(from: card.updatedAt, to: now)
        }

        private static func ageText(from start: Date, to end: Date) -> String {
            let seconds = max(0, Int(end.timeIntervalSince(start)))
            if seconds < 60 {
                return "\(seconds)s"
            }
            let minutes = seconds / 60
            if minutes < 60 {
                return "\(minutes)m"
            }
            let hours = minutes / 60
            if hours < 24 {
                return "\(hours)h"
            }
            return "\(hours / 24)d"
        }
    }
}
```

- [ ] **Step 5: Run tests and verify pass**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-task-2-green -only-testing:ubarTests/FileCardStoreTests -only-testing:ubarTests/IslandDashboardSnapshotTests
```

Expected: TEST SUCCEEDED.

- [ ] **Step 6: Commit**

```bash
git add ubar/App/FileCardStore.swift ubar/Island/FileCardSearchSnapshot.swift ubarTests/FileCardStoreTests.swift ubarTests/IslandDashboardSnapshotTests.swift
git commit -m "feat: rank file card search"
```

---

### Task 3: Save Rich Cards And Add File-Card Actions

**Files:**
- Modify: `ubar/App/UBarModel.swift`
- Modify: `ubar/Workflow/WorkflowAction.swift`
- Test: `ubarTests/UBarModelTests.swift`
- Test: `ubarTests/WorkflowActionTests.swift`

- [ ] **Step 1: Write failing model and action tests**

Add this test to `UBarModelTests`.

```swift
    @Test
    func saveFileCardStoresClassificationMetadata() throws {
        let event = IslandEvent(
            source: .fileWatcher,
            kind: .file,
            title: "Finance document",
            summary: "Review or archive invoice.pdf · Downloads: 144 KB",
            resourceURL: URL(filePath: "/tmp/Downloads/invoice.pdf")
        )
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: InMemoryFileCardStore(),
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            )
        )

        try model.saveFileCard(for: event)

        let card = try #require(model.fileCards.first)
        #expect(card.kind == .finance)
        #expect(card.originalFolderName == "Downloads")
        #expect(card.suggestedDestinationName == "Finance")
        #expect(card.tags.contains("finance"))
    }
```

Add this test to `WorkflowActionTests`.

```swift
    @Test
    func plannerCreatesFileCardRecoveryActions() throws {
        let card = FileCard(
            title: "Invoice",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/invoice.pdf"),
            tags: ["finance"],
            kind: .finance
        )

        let actions = WorkflowActionPlanner().actions(for: card)

        #expect(actions.map(\.kind) == [.openFileCard, .revealFileCard, .moveFileCardToInbox, .removeFileCard])
        #expect(actions.first(where: { $0.kind == .moveFileCardToInbox })?.destinationURL == WorkflowActionPlanner.defaultFileInboxURL())
    }
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-task-3-red -only-testing:ubarTests/UBarModelTests/saveFileCardStoresClassificationMetadata -only-testing:ubarTests/WorkflowActionTests/plannerCreatesFileCardRecoveryActions
```

Expected: FAIL because cards are saved with minimal metadata and card-specific actions do not exist.

- [ ] **Step 3: Add card action kinds**

In `WorkflowAction.Kind`, add cases.

```swift
        case openFileCard
        case revealFileCard
        case moveFileCardToInbox
        case removeFileCard
```

In `WorkflowAction.Kind.symbolName`, add mappings.

```swift
        case .openFileCard:
            "arrow.up.forward.app"
        case .revealFileCard:
            "folder"
        case .moveFileCardToInbox:
            "tray.and.arrow.down"
        case .removeFileCard:
            "trash"
```

Add this overload to `WorkflowActionPlanner`.

```swift
    func actions(for card: FileCard) -> [WorkflowAction] {
        [
            WorkflowAction(kind: .openFileCard, title: "Open file"),
            WorkflowAction(
                kind: .revealFileCard,
                title: "Reveal in Finder",
                requiresConfirmation: policy.requiresConfirmation(for: card.sourceURL)
            ),
            WorkflowAction(
                kind: .moveFileCardToInbox,
                title: "Move to UBar Inbox",
                requiresConfirmation: policy.requiresConfirmationForFileMove(url: card.sourceURL),
                destinationURL: fileInboxURL
            ),
            WorkflowAction(kind: .removeFileCard, title: "Remove card")
        ]
    }
```

- [ ] **Step 4: Save classified metadata in UBarModel**

In `UBarModel.saveFileCard(for:)`, compute classification before updating or appending.

```swift
        let fileSize = (try? sourceURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize
        let classification = FileCardClassifier().classify(
            sourceURL: standardizedURL,
            title: event.title,
            summary: event.summary,
            fileSize: fileSize
        )
```

Then update both existing and new cards with:

```swift
            fileCards[index].tags = classification.tags
            fileCards[index].kind = classification.kind
            fileCards[index].fileSize = classification.fileSize
            fileCards[index].originalFolderName = classification.originalFolderName
            fileCards[index].suggestedDestinationName = classification.suggestedDestinationName
```

And create new cards with:

```swift
                FileCard(
                    title: event.title,
                    summary: event.summary,
                    sourceURL: standardizedURL,
                    tags: classification.tags,
                    kind: classification.kind,
                    fileSize: classification.fileSize,
                    originalFolderName: classification.originalFolderName,
                    suggestedDestinationName: classification.suggestedDestinationName
                )
```

- [ ] **Step 5: Expose file-card actions in UBarModel**

Add these methods to `UBarModel`.

```swift
    func actions(for card: FileCard) -> [WorkflowAction] {
        WorkflowActionPlanner(
            policy: WorkflowSafetyPolicy(
                sensitiveFolders: settings.sensitiveFolders,
                requireConfirmationBeforeMovingFiles: settings.requireConfirmationBeforeMovingFiles
            ),
            fileInboxURL: settings.fileInboxFolder
        )
        .actions(for: card)
    }
```

Do not implement `perform(_:for card:)` in this task; Task 5 wires the UI and card actions together.

- [ ] **Step 6: Run tests and verify pass**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-task-3-green -only-testing:ubarTests/UBarModelTests/saveFileCardStoresClassificationMetadata -only-testing:ubarTests/WorkflowActionTests/plannerCreatesFileCardRecoveryActions
```

Expected: TEST SUCCEEDED.

- [ ] **Step 7: Commit**

```bash
git add ubar/App/UBarModel.swift ubar/Workflow/WorkflowAction.swift ubarTests/UBarModelTests.swift ubarTests/WorkflowActionTests.swift
git commit -m "feat: add file card recovery actions"
```

---

### Task 4: Add File Cards Tab To The Expanded Island

**Files:**
- Create: `ubar/Island/FileCardDashboardView.swift`
- Modify: `ubar/Island/IslandDashboardTabs.swift`
- Modify: `ubar/Island/IslandExpandedView.swift`
- Test: `ubarTests/IslandDashboardSnapshotTests.swift`

- [ ] **Step 1: Write failing tab visibility test**

Add this test to `IslandDashboardSnapshotTests`.

```swift
    @Test
    func dashboardTabsIncludeFileCardsWhenCardsExist() {
        let settings = AppSettings()

        #expect(IslandDashboardTab.visibleTabs(for: settings, fileCardCount: 2).contains(.fileCards))
        #expect(!IslandDashboardTab.visibleTabs(for: settings, fileCardCount: 0).contains(.fileCards))
    }
```

- [ ] **Step 2: Run test and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-task-4-red -only-testing:ubarTests/IslandDashboardSnapshotTests/dashboardTabsIncludeFileCardsWhenCardsExist
```

Expected: FAIL because `.fileCards` and the `fileCardCount` overload do not exist.

- [ ] **Step 3: Add file-card tab**

In `IslandDashboardTab`, add:

```swift
    case fileCards
```

Map it in `symbolName`:

```swift
        case .fileCards:
            "rectangle.stack.fill"
```

Map it in `help`:

```swift
        case .fileCards:
            "File Cards"
```

Replace `visibleTabs(for:)` with:

```swift
    static func visibleTabs(for settings: AppSettings, fileCardCount: Int = 0) -> [IslandDashboardTab] {
        var tabs: [IslandDashboardTab] = [.events]
        if fileCardCount > 0 {
            tabs.append(.fileCards)
        }
        if settings.islandPanels.showsCalendarCard {
            tabs.append(.calendar)
        }
        if settings.islandPanels.showsTerminalStatsCard {
            tabs.append(.stats)
        }
        if settings.islandPanels.showsGitHubCard || settings.islandPanels.showsTerminalCard {
            tabs.append(.modules)
        }
        return tabs
    }
```

- [ ] **Step 4: Add dashboard view**

Create `ubar/Island/FileCardDashboardView.swift`.

```swift
import SwiftUI

struct FileCardDashboardView: View {
    @ObservedObject var model: UBarModel
    @State private var query = ""

    private var snapshot: FileCardSearchSnapshot {
        FileCardSearchSnapshot(cards: model.fileCards, query: query)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.white.opacity(0.55))
                TextField("Search file cards", text: $query)
                    .textFieldStyle(.plain)
                    .foregroundStyle(.white)
            }
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .padding(.horizontal, 14)
            .frame(height: 42)
            .background(BooBarTheme.islandCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            Text(snapshot.title)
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
                        ForEach(model.searchFileCards(query: query)) { card in
                            FileCardDashboardRow(
                                card: card,
                                row: snapshot.rows.first { $0.id == card.id },
                                actions: model.actions(for: card),
                                onAction: { action in
                                    model.performAction(action, for: card)
                                }
                            )
                        }
                    }
                }
            }
        }
    }
}

private struct FileCardDashboardRow: View {
    let card: FileCard
    let row: FileCardSearchSnapshot.Row?
    let actions: [WorkflowAction]
    let onAction: (WorkflowAction) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbolName)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(BooBarTheme.islandGreen)
                .frame(width: 42, height: 42)
                .background(BooBarTheme.islandGreen.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 5) {
                Text(row?.title ?? card.title)
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(row?.summary ?? card.summary)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(1)
                Text([row?.kindText, row?.sizeText, row?.locationText, row?.suggestionText].compactMap(\.self).joined(separator: " · "))
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.42))
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 6) {
                ForEach(actions) { action in
                    Button {
                        onAction(action)
                    } label: {
                        Image(systemName: action.kind.symbolName)
                    }
                    .buttonStyle(IslandIconButtonStyle())
                    .help(action.title)
                }
            }
        }
        .padding(10)
        .background(BooBarTheme.islandCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private var symbolName: String {
        switch card.kind {
        case .finance:
            "doc.text.magnifyingglass"
        case .image:
            "photo"
        case .archive:
            "shippingbox"
        case .code:
            "chevron.left.forwardslash.chevron.right"
        case .document:
            "doc.text"
        case .other:
            "doc"
        }
    }
}
```

- [ ] **Step 5: Route the new tab**

In `IslandExpandedView.visibleTabs`, pass `model.fileCards.count`.

```swift
        IslandDashboardTab.visibleTabs(for: model.settings, fileCardCount: model.fileCards.count)
```

In the `switch selectedTab`, add:

```swift
                case .fileCards:
                    FileCardDashboardView(model: model)
```

- [ ] **Step 6: Run tests and build**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-task-4-green -only-testing:ubarTests/IslandDashboardSnapshotTests
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-task-4-build CODE_SIGNING_ALLOWED=NO
```

Expected: TEST SUCCEEDED and BUILD SUCCEEDED.

- [ ] **Step 7: Commit**

```bash
git add ubar/Island/FileCardDashboardView.swift ubar/Island/IslandDashboardTabs.swift ubar/Island/IslandExpandedView.swift ubarTests/IslandDashboardSnapshotTests.swift
git commit -m "feat: show file cards in island"
```

---

### Task 5: Perform File-Card Actions

**Files:**
- Modify: `ubar/App/UBarModel.swift`
- Modify: `ubar/Workflow/WorkflowAction.swift`
- Test: `ubarTests/WorkflowActionTests.swift`
- Test: `ubarTests/UBarModelTests.swift`

- [ ] **Step 1: Write failing action execution tests**

Add this test to `UBarModelTests`.

```swift
    @Test
    func modelRemovesFileCardAction() throws {
        let card = FileCard(
            title: "Invoice",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/invoice.pdf"),
            tags: ["finance"],
            kind: .finance
        )
        let store = InMemoryFileCardStore(cards: [card])
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: store,
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            )
        )

        try model.perform(WorkflowAction(kind: .removeFileCard, title: "Remove card"), for: card)

        #expect(model.fileCards.isEmpty)
        #expect(store.cards.isEmpty)
        #expect(model.runtimeStatus?.title == "File card removed")
    }
```

Add this test to `WorkflowActionTests`.

```swift
    @Test
    func systemRunnerMovesFileCardAndReturnsDestination() throws {
        let folder = try TemporaryFolder()
        let sourceURL = folder.url.appending(path: "invoice.pdf")
        let inboxURL = folder.url.appending(path: "Inbox", directoryHint: .isDirectory)
        try Data("invoice".utf8).write(to: sourceURL)
        let card = FileCard(
            title: "Invoice",
            summary: "Finance document",
            sourceURL: sourceURL,
            tags: ["finance"],
            kind: .finance
        )
        let action = WorkflowAction(
            kind: .moveFileCardToInbox,
            title: "Move to UBar Inbox",
            destinationURL: inboxURL
        )

        let movedURL = try SystemWorkflowActionRunner().run(action, for: card)

        #expect(movedURL == inboxURL.appending(path: "invoice.pdf"))
        #expect(FileManager.default.fileExists(atPath: movedURL.path))
        #expect(!FileManager.default.fileExists(atPath: sourceURL.path))
    }
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-task-5-red -only-testing:ubarTests/UBarModelTests/modelRemovesFileCardAction -only-testing:ubarTests/WorkflowActionTests/systemRunnerMovesFileCardAndReturnsDestination
```

Expected: FAIL because card action execution APIs do not exist.

- [ ] **Step 3: Add card runner method**

In `WorkflowActionRunning`, add:

```swift
    func run(_ action: WorkflowAction, for card: FileCard) throws -> URL?
```

Update the private helpers in `ubarTests/WorkflowActionTests.swift`.

For `RecordingWorkflowActionRunner`, add:

```swift
    func run(_ action: WorkflowAction, for card: FileCard) throws -> URL? {
        performedActions.append(action)
        return nil
    }
```

For `FailingWorkflowActionRunner`, add:

```swift
    func run(_ action: WorkflowAction, for card: FileCard) throws -> URL? {
        throw ActionFailure.failed
    }
```

In `SystemWorkflowActionRunner`, add:

```swift
    func run(_ action: WorkflowAction, for card: FileCard) throws -> URL? {
        switch action.kind {
        case .openFileCard:
            NSWorkspace.shared.open(card.sourceURL)
            return nil
        case .revealFileCard:
            NSWorkspace.shared.activateFileViewerSelecting([card.sourceURL])
            return nil
        case .moveFileCardToInbox:
            guard let destinationFolder = action.destinationURL else {
                return nil
            }
            let movedURL = try moveFile(card.sourceURL, toFolder: destinationFolder)
            NSWorkspace.shared.activateFileViewerSelecting([movedURL])
            return movedURL
        case .removeFileCard:
            return nil
        default:
            return nil
        }
    }
```

- [ ] **Step 4: Add UBarModel card execution**

Add this method to `UBarModel`.

```swift
    func perform(_ action: WorkflowAction, for card: FileCard, confirmed: Bool = false) throws {
        guard !action.requiresConfirmation || confirmed else {
            runtimeStatus = .warning("Confirmation required", message: "\(action.title) needs another click before running.")
            return
        }

        if action.kind == .removeFileCard {
            removeFileCard(card)
            return
        }

        let movedURL = try actionRunner.run(action, for: card)
        if let movedURL, action.kind == .moveFileCardToInbox {
            try updateFileCard(card, movedTo: movedURL)
        }
        runtimeStatus = .info("Action complete", message: action.title)
    }

    func performAction(_ action: WorkflowAction, for card: FileCard, confirmed: Bool = false) {
        do {
            try perform(action, for: card, confirmed: confirmed)
        } catch {
            runtimeStatus = .error("Action failed", message: error.localizedDescription)
        }
    }

    private func updateFileCard(_ card: FileCard, movedTo movedURL: URL) throws {
        guard let index = fileCards.firstIndex(where: { $0.id == card.id }) else {
            return
        }

        fileCards[index].sourceURL = movedURL.standardizedFileURL
        fileCards[index].originalFolderName = movedURL.deletingLastPathComponent().lastPathComponent
        fileCards[index].updatedAt = .now
        fileCards = fileCards.sortedByRecentUpdate()
        try persistFileCards()
    }
```

- [ ] **Step 5: Run focused tests**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-task-5-green -only-testing:ubarTests/UBarModelTests -only-testing:ubarTests/WorkflowActionTests
```

Expected: TEST SUCCEEDED.

- [ ] **Step 6: Commit**

```bash
git add ubar/App/UBarModel.swift ubar/Workflow/WorkflowAction.swift ubarTests/UBarModelTests.swift ubarTests/WorkflowActionTests.swift
git commit -m "feat: perform file card actions"
```

---

### Task 6: Surface File-Card Status In Settings And Verify

**Files:**
- Modify: `ubar/Settings/FileOrganizationSettingsPane.swift`
- Test: `ubarTests/UBarModelTests.swift`

- [ ] **Step 1: Add settings status helper test**

Add this test to `UBarModelTests`.

```swift
    @Test
    func fileCardStatusSummarizesIndexedCards() {
        let card = FileCard(
            title: "Invoice",
            summary: "Finance document",
            sourceURL: URL(filePath: "/tmp/invoice.pdf"),
            tags: ["finance"],
            kind: .finance,
            updatedAt: Date(timeIntervalSince1970: 200)
        )
        let model = UBarModel(
            settings: AppSettings(watchedFolders: []),
            settingsStore: nil,
            eventHistoryStore: nil,
            fileCardStore: InMemoryFileCardStore(cards: [card]),
            registry: SourceRegistry(
                fileWatcher: FileWatcherSource(folders: []),
                clipboard: ClipboardSource(entries: []),
                codex: CodexTaskSource(statusFileURL: nil),
                webMonitor: WebMonitorSource(pages: [])
            )
        )

        #expect(model.fileCardStatusTitle == "1 indexed file")
        #expect(model.fileCardStatusDetail == "Newest: Invoice")
    }
```

- [ ] **Step 2: Run test and verify failure**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-task-6-red -only-testing:ubarTests/UBarModelTests/fileCardStatusSummarizesIndexedCards
```

Expected: FAIL because the status helpers do not exist.

- [ ] **Step 3: Add model status helpers**

Add to `UBarModel`.

```swift
    var fileCardStatusTitle: String {
        switch fileCards.count {
        case 0:
            "No indexed files"
        case 1:
            "1 indexed file"
        default:
            "\(fileCards.count) indexed files"
        }
    }

    var fileCardStatusDetail: String {
        guard let newest = fileCards.sortedByRecentUpdate().first else {
            return "Cards appear after watched folders detect files."
        }
        return "Newest: \(newest.title)"
    }
```

- [ ] **Step 4: Update settings pane**

In `FileOrganizationSettingsPane`, inside `SettingsSectionCard(title: "File cards")`, after the auto-create row, add:

```swift
                SettingsFeatureRow(
                    title: model.fileCardStatusTitle,
                    subtitle: model.fileCardStatusDetail,
                    systemImage: "rectangle.stack.fill",
                    tint: .green
                ) {
                    Text(model.fileCards.isEmpty ? "Waiting" : "Indexed")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 18)
                        .frame(height: 42)
                        .background(Color.black.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                }
```

- [ ] **Step 5: Run full verification**

Run:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-phase-2-tests -skip-testing:ubarUITests
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-phase-2-build CODE_SIGNING_ALLOWED=NO
```

Expected: TEST SUCCEEDED and BUILD SUCCEEDED.

- [ ] **Step 6: Commit**

```bash
git add ubar/App/UBarModel.swift ubar/Settings/FileOrganizationSettingsPane.swift ubarTests/UBarModelTests.swift
git commit -m "feat: summarize file card status"
```

---

## Final Verification

- [ ] Run the non-UI test suite:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-final-tests -skip-testing:ubarUITests
```

Expected: TEST SUCCEEDED.

- [ ] Build without signing:

```bash
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-final-build CODE_SIGNING_ALLOWED=NO
```

Expected: BUILD SUCCEEDED.

- [ ] Check for unintentional changes:

```bash
git status --short
```

Expected: only intentional files from this phase plus unrelated pre-existing worktree changes.

## Self-Review Notes

Spec coverage:
- Visible file-card island tab: Task 4.
- Local search/recovery workflow: Tasks 2, 4, and 5.
- Rich metadata and destination suggestion: Tasks 1 and 3.
- Settings status: Task 6.
- Backward-compatible persistence: Task 1.
- Verification commands: Final Verification.

Known follow-up tracks:
- Live weather/account/Codex usage.
- Chrome bridge and resource ingestion.
- POP3 relay.
- Smart notes.
