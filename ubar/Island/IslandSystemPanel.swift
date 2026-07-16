import Foundation
import SwiftUI

struct IslandSystemPanel: View {
    let snapshot: IslandSystemSnapshot

    static let layout = Layout()

    struct Layout: Equatable {
        let spacing: CGFloat = 10
        let leadingColumnWidth: CGFloat = 232
        let diskCardWidth: CGFloat = 328

        var contentWidth: CGFloat {
            leadingColumnWidth + spacing + diskCardWidth
        }
    }

    var body: some View {
        HStack(spacing: Self.layout.spacing) {
            VStack(spacing: 10) {
                statCard(title: "Most Used", systemImage: "terminal.fill") {
                    HStack(spacing: 14) {
                        ForEach(snapshot.usageRows) { row in
                            appIcon(row.systemImage, label: row.title, detail: row.detailText)
                        }
                    }
                }

                statCard(title: "Network", systemImage: "terminal.fill") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Download")
                            Spacer()
                            Text(snapshot.network.downloadText).foregroundStyle(.cyan)
                        }
                        HStack {
                            Text("Upload")
                            Spacer()
                            Text(snapshot.network.uploadText).foregroundStyle(.purple)
                        }
                        HStack(spacing: 4) {
                            ForEach(Array(snapshot.network.history.enumerated()), id: \.offset) { pair in
                                RoundedRectangle(cornerRadius: 1)
                                    .fill(pair.offset.isMultiple(of: 2) ? Color.cyan : Color.purple)
                                    .frame(width: 10, height: CGFloat(3 + pair.element * 16))
                            }
                        }
                    }
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.74))
                }
            }
            .frame(width: Self.layout.leadingColumnWidth)

            statCard(title: "Disk Space", systemImage: "terminal.fill") {
                VStack(alignment: .leading, spacing: 11) {
                    Text(snapshot.storage.usedPercentText)
                        .font(.system(size: 31, weight: .heavy, design: .rounded))
                        .foregroundStyle(BooBarTheme.islandGreen)
                    progressBar(value: Double(snapshot.storage.usedPercent) / 100)
                    metricRow("Used", snapshot.storage.usedText, .green)
                    metricRow("Available", snapshot.storage.availableText, .cyan)
                    metricRow("Total", snapshot.storage.totalText, .white.opacity(0.72))
                    metricRow("UBar", snapshot.storage.appFootprintText, BooBarTheme.islandGreen)
                }
            }
            .frame(width: Self.layout.diskCardWidth)
        }
    }

    private func statCard<Content: View>(
        title: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(BooBarTheme.islandGreen)
            content()
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .background(BooBarTheme.islandPanel, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(BooBarTheme.islandStroke, lineWidth: 1))
    }

    private func appIcon(_ systemImage: String, label: String, detail: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 23, weight: .bold))
                .frame(width: 34, height: 34)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 8))
            Text(detail)
                .foregroundStyle(BooBarTheme.islandGreen)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(label)
                .foregroundStyle(.white.opacity(0.65))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .font(.system(size: 9, weight: .bold, design: .rounded))
        .frame(width: 54)
    }

    private func progressBar(value: Double) -> some View {
        let clampedValue = min(1, max(0, value))
        return GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                Capsule()
                    .fill(BooBarTheme.islandGreen)
                    .frame(width: proxy.size.width * clampedValue)
            }
        }
        .frame(height: 10)
    }

    private func metricRow(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.white.opacity(0.58))
            Spacer()
            Text(value)
                .foregroundStyle(color)
        }
        .font(.system(size: 12, weight: .heavy, design: .rounded))
    }
}
