# BooBar Smart Notes Phase 5 Design

## Purpose

Phase 1 added the BooBar-style island shell, Phase 2 made file cards visible, Phase 3 replaced calendar/system placeholders with local snapshots, and Phase 4 made the Modules tab a real local module dashboard. The next BooBar parity gap is that the Smart Notes toggle and module card still have no durable product loop.

Phase 5 should turn Smart Notes into a local, searchable notes surface that captures useful clipboard, file, and web signals without adding a cloud account, browser extension, external sync, or window-pinning integration.

## Scope

This phase builds a local Smart Notes loop:

- Add a durable `SmartNote` model and JSON-backed note store.
- Let `UBarModel` load, search, save, auto-create, and remove smart notes.
- Auto-create notes from clipboard, file, and web monitor events only when `settings.developerFeatures.smartNotes` is enabled.
- Add a dedicated Smart Notes island tab with search, note rows, source badges, and remove actions.
- Show the Smart Notes tab when the Smart Notes feature is enabled or when notes already exist.
- Keep all note classification deterministic and local.

This phase does not add cloud note sync, browser extension bridging, account state, billing, token purchase, rich text editing, manual note authoring, OCR, window pinning, or paste-onto-window behavior. Those remain separate BooBar parity tracks.

## Current Starting Points

- `DeveloperFeaturePreferences.smartNotes` already exists and is shown in Developer settings.
- `IslandModulesSnapshot` already maps Smart Notes to clipboard and file watcher events.
- `UBarModel` already has durable local patterns for event history and file cards.
- `FileCardDashboardView` already provides a compact searchable island surface pattern.
- `IslandDashboardTabs.visibleTabs` already gates optional island tabs from settings and local state.

## User Experience

The Smart Notes tab should feel like a compact local memory drawer:

- The top row has a search field.
- A small status line shows total or filtered note count.
- Notes appear newest first by `updatedAt`.
- Each row shows a source icon, title, body preview, tags, source label, and relative age.
- Rows support a remove action through an icon button.
- Empty state text should be operational:
  - No notes yet: `Smart notes appear after clipboard, file, or web signals.`
  - No search matches: `No notes match <query>.`

No marketing copy should be added inside the panel. The design should remain dense, dark, and green-accented like the other island tabs.

## Data Model

Add pure note models under `ubar/App/`:

- `SmartNote`
- `SmartNote.SourceKind`
- `SmartNoteStoring`
- `JSONSmartNoteStore`

Each note should contain:

- `id`: stable UUID.
- `title`: display title.
- `body`: display body or captured snippet.
- `sourceKind`: `clipboard`, `file`, or `web`.
- `sourceURL`: optional URL for file/web notes.
- `tags`: deterministic local tags.
- `createdAt`: note creation date.
- `updatedAt`: last update date.

Search should match title, body, source URL/path, source kind display name, and tags. Empty search returns notes sorted newest first by `updatedAt`, then title, then id.

## Event Mapping

`UBarModel` should auto-create smart notes from scanned events only when `settings.developerFeatures.smartNotes` is true.

Mapping:

- Clipboard events:
  - `sourceKind`: `.clipboard`
  - title: event title
  - body: event summary
  - tags: include `clipboard`; include `link`, `json`, or `secret` when the title/summary indicates those local classifications.
- File watcher events:
  - `sourceKind`: `.file`
  - title: event title
  - body: event summary
  - `sourceURL`: event resource URL
  - tags: include `file`; include extension and simple category tags derived from filename/extension.
- Web monitor events:
  - `sourceKind`: `.web`
  - title: event title
  - body: event summary
  - `sourceURL`: event resource URL when present
  - tags: include `web` and host when available.

Deduplication should update an existing note when source kind, title, body, and source URL match. Updating should refresh `updatedAt` and preserve `createdAt`.

## Snapshot And Rendering

Add a pure display snapshot under `ubar/Island/`:

- `SmartNotesSnapshot`
- `SmartNotesSnapshot.Row`

The snapshot should:

- Accept notes, query, and `now`.
- Apply search through the same deterministic search behavior as the model.
- Produce display-ready row fields.
- Produce title text:
  - `No smart notes`
  - `1 smart note`
  - `<n> smart notes`
- Produce filtered title text when query is non-empty:
  - `No matches`
  - `1 matching note`
  - `<n> matching notes`
- Produce empty messages matching the User Experience section.

Add a SwiftUI panel under `ubar/Island/`:

- `SmartNotesDashboardView`

The panel should render only model/snapshot data and call model actions for remove.

## Architecture

Keep persistence, transformation, and rendering separate:

- `SmartNoteStore` persists notes.
- `UBarModel` owns the mutable note collection and creates notes from events.
- `SmartNotesSnapshot` formats notes for display.
- `SmartNotesDashboardView` renders notes and dispatches remove actions.
- `IslandExpandedView` routes the Smart Notes tab to the new panel.

`UBarModel.refresh()` should add source events first, then auto-create file cards and smart notes from each scanned event. Smart note failures should not block event ingestion; failures surface as `runtimeStatus` warnings.

## Error Handling

There should be no throwing code in the Smart Notes view path. Store load failures should surface a runtime warning and start with an empty note list. Save failures should surface runtime errors or warnings depending on whether the user explicitly removed a note or auto-creation failed.

Disabled Smart Notes should not delete existing notes. Existing notes remain searchable and visible so the user can review or remove them.

## Testing

Unit tests should cover:

- JSON store round-trips notes and returns empty for missing files.
- Search matches title, body, source URL/path, kind display name, and tags.
- Search ordering is deterministic.
- `UBarModel` loads notes from store.
- `UBarModel` auto-creates notes from clipboard, file, and web events only when Smart Notes is enabled.
- Auto-creation deduplicates repeated events by updating existing notes.
- Removing a note persists the updated list.
- Smart Notes tab is visible when Smart Notes is enabled or notes exist.
- Smart Notes snapshot formats counts, rows, tags, ages, and empty states.
- Smart Notes panel layout fits the default expanded island width.

Build/test verification should use unique DerivedData paths:

```bash
xcodebuild test -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-smart-notes-phase-5 -skip-testing:ubarUITests
xcodebuild build -project ubar.xcodeproj -scheme ubar -destination 'platform=macOS' -derivedDataPath .derivedData-smart-notes-phase-5-build CODE_SIGNING_ALLOWED=NO
```

## Completion Criteria

Phase 5 is complete when enabling Smart Notes causes local clipboard, file, and web events to create durable searchable notes; the expanded island exposes a Smart Notes tab for enabled/existing notes; notes can be searched and removed; disabled Smart Notes does not destroy existing notes; the app builds; and the non-UI test suite passes.
