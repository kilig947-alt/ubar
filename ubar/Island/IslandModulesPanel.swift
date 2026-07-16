import SwiftUI

struct IslandModulesPanel: View {
    let snapshot: IslandModulesSnapshot

    static let layout = Layout()

    struct Layout: Equatable {
        let columnSpacing: CGFloat = 10
        let cardWidth: CGFloat = 277
        let rowSpacing: CGFloat = 10

        var contentWidth: CGFloat {
            cardWidth * 2 + columnSpacing
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            summaryStrip

            LazyVGrid(
                columns: [
                    GridItem(.fixed(Self.layout.cardWidth), spacing: Self.layout.columnSpacing),
                    GridItem(.fixed(Self.layout.cardWidth), spacing: Self.layout.columnSpacing)
                ],
                alignment: .leading,
                spacing: Self.layout.rowSpacing
            ) {
                ForEach(snapshot.cards) { card in
                    moduleCard(card)
                }
            }
        }
    }

    private var summaryStrip: some View {
        HStack(spacing: 10) {
            summaryPill(snapshot.summary.enabledCountText)
            summaryPill(snapshot.summary.activeCountText)
            summaryPill(snapshot.summary.eventCountText)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(BooBarTheme.islandCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private func summaryPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundStyle(BooBarTheme.islandGreen)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(BooBarTheme.islandGreen.opacity(0.12), in: Capsule())
    }

    private func moduleCard(_ card: IslandModulesSnapshot.ModuleCard) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                Image(systemName: card.systemImage)
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(card.isEnabled ? BooBarTheme.islandGreen : .white.opacity(0.42))
                    .frame(width: 32, height: 32)
                    .background((card.isEnabled ? BooBarTheme.islandGreen : Color.white).opacity(0.13), in: RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 2) {
                    Text(card.title)
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(card.subtitle)
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.52))
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                Text(card.stateText)
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .foregroundStyle(card.isEnabled ? BooBarTheme.islandGreen : .white.opacity(0.45))
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                Text(card.eventCountText)
                    .foregroundStyle(BooBarTheme.islandGreen)
                Text(card.ageText)
                    .foregroundStyle(.white.opacity(0.56))
            }
            .font(.system(size: 10, weight: .heavy, design: .rounded))

            if card.rows.isEmpty {
                Text("No recent activity")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.42))
                    .frame(
                        minWidth: nil,
                        idealWidth: nil,
                        maxWidth: .infinity,
                        minHeight: 38,
                        idealHeight: nil,
                        maxHeight: nil,
                        alignment: .leading
                    )
            } else {
                VStack(spacing: 6) {
                    ForEach(card.rows) { row in
                        activityRow(row)
                    }
                }
            }
        }
        .padding(10)
        .frame(
            minWidth: Self.layout.cardWidth,
            idealWidth: Self.layout.cardWidth,
            maxWidth: Self.layout.cardWidth,
            minHeight: 132,
            idealHeight: nil,
            maxHeight: nil,
            alignment: .topLeading
        )
        .background(BooBarTheme.islandPanel, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(card.isEnabled ? BooBarTheme.islandGreen.opacity(0.42) : BooBarTheme.islandStroke, lineWidth: 1))
        .opacity(card.isEnabled ? 1 : 0.66)
    }

    private func activityRow(_ row: IslandModulesSnapshot.ActivityRow) -> some View {
        HStack(spacing: 7) {
            Image(systemName: row.iconName)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: 20, height: 20)
                .background(BooBarTheme.islandGreen, in: RoundedRectangle(cornerRadius: 5))

            VStack(alignment: .leading, spacing: 1) {
                Text(row.title)
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(row.detailText)
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Text(row.ageText)
                .font(.system(size: 9, weight: .heavy, design: .rounded))
                .foregroundStyle(.white.opacity(0.42))
                .lineLimit(1)
        }
    }
}
