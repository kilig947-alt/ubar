# BooBar File Cards Phase 2 Design

## Purpose

UBar Phase 1 made the app look much closer to the BooBar screenshots, but the largest remaining product gap is that BooBar presents file management as a searchable recovery workflow, while UBar currently stores file cards invisibly. Phase 2 should turn file cards into a visible, useful island surface: recent files become cards, cards can be searched with natural language, and each card offers direct recovery actions.

## Scope

This phase builds the first complete file-card loop:

- Detect file events through the existing watched-folder source.
- Extract richer local metadata for each file card.
- Recommend an inbox/archive destination without moving the file automatically.
- Add a file-card tab in the expanded island.
- Let the user search cards from the island.
- Let the user reveal, open, remove, or move a card to the configured inbox.

This phase does not build a Chrome extension, remote account system, billing/token purchase, POP3 relay, weather provider, or smart notes. Those remain separate BooBar parity tracks.

## Current Starting Points

- `ubar/App/FileCardStore.swift` already defines `FileCard`, JSON persistence, and alias search.
- `ubar/App/UBarModel.swift` already loads file cards, saves cards from file events, removes cards, and searches cards.
- `ubar/Workflow/WorkflowAction.swift` already supports reveal and move actions for file events.
- `ubar/Settings/FileOrganizationSettingsPane.swift` already exposes watched folders, file cards, inbox, and sensitive folders.
- `ubar/Island/IslandDashboardTabs.swift` and `ubar/Island/IslandExpandedView.swift` already provide a tabbed island shell.

## User Experience

The expanded island gets a file-card tab using the existing square icon slot in the top tab bar. It shows a compact search field, recent cards, and an empty state when no cards exist. A card row displays the file title, kind, size, location, tags, updated time, and recommended destination.

Search accepts plain keywords and natural phrasing. Existing aliases such as "show my bills" and "find screenshots" continue to work. The UI sorts exact/recent matches first and keeps stable ordering for equal scores.

Each card exposes icon actions:

- Reveal in Finder.
- Open file.
- Move to inbox.
- Remove card from the local index.

Move actions respect the existing sensitive-folder confirmation rules and avoid overwriting existing inbox files.

## Data Model

`FileCard` should gain local metadata fields:

- `kind`: a stable enum such as `document`, `image`, `archive`, `code`, `finance`, `other`.
- `fileSize`: optional byte count.
- `originalFolderName`: the folder where UBar first saw the file.
- `suggestedDestinationName`: a human-readable destination such as `Finance`, `Images`, `Code`, or `Inbox`.

The JSON decoder must preserve backward compatibility with existing cards by filling defaults when these fields are absent.

## Architecture

Add a pure `FileCardClassifier` responsible for metadata extraction and destination suggestions. Keep filesystem reads at the edge: the classifier accepts a URL, optional size, title, and summary, then returns deterministic metadata. This keeps most tests fast and independent of the UI.

Add an island-facing `FileCardSearchSnapshot` so the SwiftUI view receives display-ready rows rather than duplicating ranking, date, and byte-format logic. `UBarModel` remains the coordinator for persistence and actions.

Add `FileCardDashboardView` under `ubar/Island/`. It should be a focused view for the file-card tab only.

## Error Handling

If a file no longer exists, the card remains searchable, but actions that need the file surface a runtime error instead of deleting the card silently. Removing a card is explicit. Moving a file updates the card `sourceURL`, `originalFolderName`, and `updatedAt` after the filesystem operation succeeds.

## Testing

Unit tests should cover:

- Metadata classification for finance, image, archive, code, document, and other files.
- JSON backward compatibility for old file-card records.
- Search ranking and alias behavior.
- `UBarModel` card save/update behavior with metadata.
- File-card action behavior: open/reveal/move/remove routing and moved URL update.
- Dashboard tab visibility and snapshot row formatting.

Build/test verification should use the same macOS Xcode commands used in Phase 1:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-phase-2 -skip-testing:ubarUITests
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-file-cards-phase-2-build CODE_SIGNING_ALLOWED=NO
```

## Completion Criteria

Phase 2 is complete when a user can open the expanded island, switch to file cards, search locally saved cards, understand where a file came from and where UBar recommends it should go, and run the basic recovery actions without leaving the island.
