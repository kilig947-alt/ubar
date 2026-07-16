import SwiftUI

enum IslandDashboardTab: String, CaseIterable, Identifiable {
    case events
    case fileCards
    case smartNotes
    case calendar
    case stats
    case modules
    case settings

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .events:
            "checklist"
        case .fileCards:
            "rectangle.stack.fill"
        case .smartNotes:
            "note.text"
        case .calendar:
            "calendar"
        case .stats:
            "chart.bar.fill"
        case .modules:
            "circle.grid.2x2.fill"
        case .settings:
            "gearshape.fill"
        }
    }

    var help: String {
        switch self {
        case .events:
            "Events"
        case .fileCards:
            "File Cards"
        case .smartNotes:
            "Smart Notes"
        case .calendar:
            "Calendar"
        case .stats:
            "Statistics"
        case .modules:
            "Modules"
        case .settings:
            "Settings"
        }
    }

    static func visibleTabs(for settings: AppSettings, fileCardCount: Int = 0, smartNoteCount: Int = 0) -> [IslandDashboardTab] {
        var tabs: [IslandDashboardTab] = [.events]
        if fileCardCount > 0 {
            tabs.append(.fileCards)
        }
        if settings.developerFeatures.smartNotes || smartNoteCount > 0 {
            tabs.append(.smartNotes)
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
}

struct IslandDashboardTabBar: View {
    @Binding var selectedTab: IslandDashboardTab
    let tabs: [IslandDashboardTab]
    let shellSnapshot: IslandShellSnapshot
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            BooMascotView(size: 28)

            Rectangle()
                .fill(IslandTheme.border)
                .frame(width: 1, height: 22)

            ForEach(tabs) { tab in
                Button {
                    selectedTab = tab
                } label: {
                    Image(systemName: tab.symbolName)
                }
                .buttonStyle(IslandIconButtonStyle())
                .opacity(selectedTab == tab ? 1 : 0.62)
                .help(tab.help)
            }

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(shellSnapshot.isLive ? IslandTheme.statusActive : IslandTheme.statusIdle)
                    .frame(width: 6, height: 6)
                    .shadow(color: shellSnapshot.isLive ? IslandTheme.statusActive.opacity(0.5) : .clear, radius: 3)

                Text(shellSnapshot.batteryText)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(IslandTheme.textSecondary)
                    .monospacedDigit()
            }

            Image(systemName: "battery.100.bolt")
                .font(.system(size: 12))
                .foregroundStyle(IslandTheme.textMuted)

            Button(action: onOpenSettings) {
                Image(systemName: IslandDashboardTab.settings.symbolName)
            }
            .buttonStyle(IslandIconButtonStyle())
            .help(IslandDashboardTab.settings.help)
        }
    }
}

struct IslandShellActivityStrip: View {
    let snapshot: IslandShellSnapshot

    static let layout = Layout()

    struct Layout: Equatable {
        let segmentWidth: CGFloat = 282
        let segmentSpacing: CGFloat = 10
        let maxContentWidth: CGFloat = 574

        var contentWidth: CGFloat {
            maxContentWidth
        }

        func contentWidth(forAvailableWidth availableWidth: CGFloat) -> CGFloat {
            min(maxContentWidth, max(0, availableWidth))
        }

        func segmentWidth(forAvailableWidth availableWidth: CGFloat) -> CGFloat {
            max(0, (contentWidth(forAvailableWidth: availableWidth) - segmentSpacing) / 2)
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let availableWidth = proxy.size.width
            let contentWidth = Self.layout.contentWidth(forAvailableWidth: availableWidth)
            let segmentWidth = Self.layout.segmentWidth(forAvailableWidth: availableWidth)

            HStack(spacing: Self.layout.segmentSpacing) {
                ForEach(snapshot.statusSegments) { segment in
                    Text(segment.text)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(IslandTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 12)
                        .frame(width: segmentWidth, height: 31, alignment: .leading)
                        .background(IslandTheme.overlay, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(IslandTheme.border, lineWidth: 0.5))
                }
            }
            .frame(width: contentWidth)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 31)
    }
}
