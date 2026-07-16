import SwiftUI

struct SmartNotesDashboardView: View {
    @ObservedObject var model: UBarModel
    @State private var query = ""

    static let layout = Layout()

    struct Layout: Equatable {
        let contentWidth: CGFloat = 584
        let rowMinimumHeight: CGFloat = 72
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
                            SmartNoteDashboardRow(row: row) {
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

private struct SmartNoteDashboardRow: View {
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

            Spacer(minLength: 0)

            Button(action: onRemove) {
                Image(systemName: "trash")
            }
            .buttonStyle(IslandIconButtonStyle())
            .help("Remove note")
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
