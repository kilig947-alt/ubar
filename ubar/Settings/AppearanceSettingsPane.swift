import SwiftUI

struct AppearanceSettingsPane: View {
    @ObservedObject var model: UBarModel

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            SettingsSectionCard(title: "Island shape") {
                SettingsValueSlider(
                    "Notch height",
                    value: $model.settings.islandAppearance.notchHeightAdjustment,
                    in: -8...16,
                    step: 1,
                    suffix: " pt"
                )
                SettingsValueSlider(
                    "Top island width",
                    value: $model.settings.islandAppearance.topIslandWidth,
                    in: 280...560,
                    step: 1,
                    suffix: " pt"
                )
            }

            SettingsSectionCard(title: "Typography") {
                SettingsValueSlider(
                    "Content font size",
                    value: $model.settings.islandAppearance.contentFontSize,
                    in: 9...18,
                    step: 1,
                    suffix: " pt"
                )

                Picker("Text display", selection: $model.settings.islandAppearance.textDisplayMode) {
                    ForEach(IslandTextDisplayMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            SettingsSectionCard(title: "Expanded panel") {
                SettingsValueSlider(
                    "Maximum panel height",
                    value: $model.settings.islandAppearance.maximumPanelHeight,
                    in: 420...900,
                    step: 10,
                    suffix: " pt"
                )
                SettingsValueSlider(
                    "Maximum panel width",
                    value: $model.settings.islandAppearance.maximumPanelWidth,
                    in: 460...980,
                    step: 10,
                    suffix: " pt"
                )
            }

            SettingsSectionCard(title: "Mascot") {
                SettingsFeatureRow(
                    title: model.settings.islandAppearance.mascotName,
                    subtitle: "Controls the island animation scale.",
                    systemImage: "face.smiling",
                    tint: BooBarTheme.islandGreen
                ) {
                    BooMascotView(size: 64)
                }

                SettingsValueSlider(
                    "Lottie animation size",
                    value: $model.settings.islandAppearance.lottieScale,
                    in: 0.5...1.4,
                    step: 0.05,
                    suffix: "x"
                )
            }
        }
    }
}
