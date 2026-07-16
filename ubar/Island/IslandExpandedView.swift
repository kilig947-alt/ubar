import SwiftUI

struct IslandExpandedView: View {
    @ObservedObject var model: UBarModel
    var onOpenSettings: (() -> Void)?
    @State private var selectedTab: IslandDashboardTab = .events
    @State private var cachedSystemSnapshot = IslandSystemSnapshot(metrics: .empty(), events: [])

    private var store: IslandEventStore { model.eventStore }

    private var displayedEvents: [IslandEvent] {
        store.displayEvents(includeHistory: model.settings.showCompletedEventHistory)
    }

    private var snapshot: IslandDashboardSnapshot {
        IslandDashboardSnapshot(events: displayedEvents, settings: model.settings)
    }

    private var modulesSnapshot: IslandModulesSnapshot {
        IslandModulesSnapshot(events: displayedEvents, settings: model.settings)
    }

    private var shellSnapshot: IslandShellSnapshot {
        IslandShellSnapshot(events: store.activityEvents, settings: model.settings)
    }

    private var visibleTabs: [IslandDashboardTab] {
        IslandDashboardTab.visibleTabs(
            for: model.settings,
            fileCardCount: model.fileCards.count,
            smartNoteCount: model.smartNotes.count
        )
    }

    private var systemSnapshot: IslandSystemSnapshot {
        cachedSystemSnapshot
    }

    private var systemSnapshotRefreshID: String {
        displayedEvents.map { event in
            [
                event.id.uuidString,
                event.source.rawValue,
                "\(event.createdAt.timeIntervalSince1970)"
            ]
            .joined(separator: ":")
        }
        .joined(separator: "|")
    }

    var body: some View {
        VStack(spacing: 16) {
            IslandDashboardTabBar(
                selectedTab: $selectedTab,
                tabs: visibleTabs,
                shellSnapshot: shellSnapshot,
                onOpenSettings: { onOpenSettings?() }
            )

            IslandShellActivityStrip(snapshot: shellSnapshot)

            LinearGradient(
                colors: [.clear, IslandTheme.border, .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 1)

            Group {
                switch selectedTab {
                case .events:
                    ScrollView {
                        IslandEventListView(snapshot: snapshot, events: displayedEvents, model: model)
                    }
                case .fileCards:
                    FileCardDashboardView(model: model)
                case .smartNotes:
                    SmartNotesDashboardView(model: model)
                case .calendar:
                    IslandCalendarPanel(snapshot: snapshot.calendar)
                case .stats:
                    IslandSystemPanel(snapshot: systemSnapshot)
                case .modules:
                    IslandModulesPanel(snapshot: modulesSnapshot)
                case .settings:
                    IslandEventListView(snapshot: snapshot, events: displayedEvents, model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onChange(of: visibleTabs) { _, tabs in
            if !tabs.contains(selectedTab) {
                selectedTab = .events
            }
        }
        .task(id: systemSnapshotRefreshID) {
            cachedSystemSnapshot = IslandSystemSnapshot.current(events: displayedEvents)
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 18)
        .frame(
            width: model.settings.islandAppearance.maximumPanelWidth,
            height: min(model.settings.islandAppearance.maximumPanelHeight, 560)
        )
        .foregroundStyle(IslandTheme.textPrimary)
    }
}
