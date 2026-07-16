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
