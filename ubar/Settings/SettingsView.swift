import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: UBarModel
    @State private var selectedTab: SettingsTab = .general

    var body: some View {
        VStack(spacing: 16) {
            SettingsTabBar(selectedTab: $selectedTab)

            ScrollView {
                Group {
                    switch selectedTab {
                    case .general:
                        GeneralSettingsPane(model: model)
                    case .appearance:
                        AppearanceSettingsPane(model: model)
                    case .panels:
                        PanelSettingsPane(model: model)
                    case .fileOrganization:
                        FileOrganizationSettingsPane(model: model)
                    case .aiEnhancement:
                        AIEnhancementSettingsPane(model: model)
                    case .developer:
                        DeveloperSettingsPane(model: model)
                    case .about:
                        AboutSettingsPane(model: model)
                    }
                }
                .padding(.horizontal, 130)
                .padding(.bottom, 36)
            }
        }
        .padding(16)
        .frame(
            minWidth: 900,
            idealWidth: 1_600,
            maxWidth: .infinity,
            minHeight: 700,
            idealHeight: 1_440,
            maxHeight: .infinity
        )
        .background(BooBarTheme.settingsBackground)
    }
}
