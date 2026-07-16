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
