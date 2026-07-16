import SwiftUI

struct FileCardDashboardView: View {
    @ObservedObject var model: UBarModel
    @State private var query = ""
    @State private var pendingConfirmation: PendingFileCardConfirmation?

    private var displayState: DisplayState {
        let cards = model.searchFileCards(query: query)
        let rows = cards.map { card in
            DisplayRow(
                card: card,
                row: FileCardSearchSnapshot.Row(card: card, now: .now),
                actions: model.actions(for: card)
            )
        }
        let emptyMessage = rows.isEmpty ? Self.emptyMessage(for: query) : nil
        let title = rows.isEmpty
            ? "No file cards"
            : rows.count == 1 ? "1 file card" : "\(rows.count) file cards"

        return DisplayState(title: title, emptyMessage: emptyMessage, rows: rows)
    }

    var body: some View {
        let state = displayState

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

            Text(state.title)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(BooBarTheme.islandGreen)

            if let emptyMessage = state.emptyMessage {
                Text(emptyMessage)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.58))
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .background(BooBarTheme.islandCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(state.rows) { displayRow in
                            FileCardDashboardRow(
                                displayRow: displayRow,
                                onAction: handleAction
                            )
                        }
                    }
                }
            }
        }
    }

    private func handleAction(_ action: WorkflowAction, for card: FileCard) {
        let pending = PendingFileCardConfirmation(cardID: card.id, actionKind: action.kind)
        let confirmed = pendingConfirmation == pending
        model.performAction(action, for: card, confirmed: confirmed)
        pendingConfirmation = action.requiresConfirmation && !confirmed ? pending : nil
    }

    private static func emptyMessage(for query: String) -> String {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Saved cards from watched folders will appear here." : "No saved cards match \(trimmed)."
    }
}

private struct DisplayState {
    let title: String
    let emptyMessage: String?
    let rows: [DisplayRow]
}

private struct DisplayRow: Identifiable {
    let card: FileCard
    let row: FileCardSearchSnapshot.Row?
    let actions: [WorkflowAction]

    var id: UUID { card.id }
}

private struct PendingFileCardConfirmation: Equatable {
    let cardID: UUID
    let actionKind: WorkflowAction.Kind
}

private struct FileCardDashboardRow: View {
    let displayRow: DisplayRow
    let onAction: (WorkflowAction, FileCard) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbolName)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(BooBarTheme.islandGreen)
                .frame(width: 42, height: 42)
                .background(BooBarTheme.islandGreen.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 5) {
                Text(displayRow.row?.title ?? displayRow.card.title)
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(displayRow.row?.summary ?? displayRow.card.summary)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(1)
                Text(metadataText)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.42))
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 6) {
                ForEach(displayRow.actions) { action in
                    Button {
                        onAction(action, displayRow.card)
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
        switch displayRow.card.kind {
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

    private var metadataText: String {
        [
            displayRow.row?.kindText,
            displayRow.row?.sizeText,
            displayRow.row?.locationText,
            displayRow.row?.suggestionText,
            displayRow.row?.tagText.isEmpty == false ? displayRow.row?.tagText : nil,
            displayRow.row?.ageText
        ]
        .compactMap(\.self)
        .joined(separator: " · ")
    }
}
