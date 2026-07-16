import SwiftUI

struct PanelSettingsPane: View {
    @ObservedObject var model: UBarModel

    private let musicColors = ["#EF3030", "#30EF6F", "#3088EF", "#F2C94C", "#9B51E0"]

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            SettingsSectionCard(title: "Expanded panel cards") {
                SettingsFeatureRow(
                    title: "Calendar card",
                    subtitle: "Show upcoming calendar moments in the expanded island.",
                    systemImage: "calendar",
                    tint: .orange
                ) {
                    Toggle("", isOn: $model.settings.islandPanels.showsCalendarCard)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsFeatureRow(
                    title: "Terminal stats card",
                    subtitle: "Show memory, battery, and system activity.",
                    systemImage: "chart.bar.xaxis",
                    tint: .purple
                ) {
                    Toggle("", isOn: $model.settings.islandPanels.showsTerminalStatsCard)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsFeatureRow(
                    title: "GitHub card",
                    subtitle: "Surface repository activity when monitoring is enabled.",
                    systemImage: "chevron.left.forwardslash.chevron.right",
                    tint: .black
                ) {
                    Toggle("", isOn: $model.settings.islandPanels.showsGitHubCard)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsFeatureRow(
                    title: "Terminal card",
                    subtitle: "Keep local command activity visible in the island.",
                    systemImage: "terminal",
                    tint: .green
                ) {
                    Toggle("", isOn: $model.settings.islandPanels.showsTerminalCard)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            SettingsSectionCard(title: "Music panel") {
                SettingsFeatureRow(
                    title: "Accent color",
                    subtitle: "Choose the color used for music controls and highlights.",
                    systemImage: "music.note",
                    tint: BooBarTheme.color(hex: model.settings.islandPanels.musicPanelColorHex)
                ) {
                    HStack(spacing: 10) {
                        ForEach(musicColors, id: \.self) { hex in
                            Button {
                                model.settings.islandPanels.musicPanelColorHex = hex
                            } label: {
                                Circle()
                                    .fill(BooBarTheme.color(hex: hex))
                                    .frame(width: 34, height: 34)
                                    .overlay(
                                        Circle()
                                            .stroke(
                                                model.settings.islandPanels.musicPanelColorHex == hex ? Color.black : Color.clear,
                                                lineWidth: 3
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                            .help("Use music color \(hex)")
                            .accessibilityLabel("Use music color \(hex)")
                            .accessibilityValue(model.settings.islandPanels.musicPanelColorHex == hex ? "Selected" : "")
                        }
                    }
                }

                SettingsFeatureRow(
                    title: "Minimal music bar",
                    subtitle: "Use a quieter compact player layout.",
                    systemImage: "rectangle.compress.vertical",
                    tint: .red
                ) {
                    Toggle("", isOn: $model.settings.islandPanels.usesMinimalMusicBar)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsFeatureRow(
                    title: "Scrolling lyrics",
                    subtitle: "Animate lyrics inside the island when available.",
                    systemImage: "text.alignleft",
                    tint: .blue
                ) {
                    Toggle("", isOn: $model.settings.islandPanels.scrollsLyricsInIsland)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsFeatureRow(
                    title: "Audio bars",
                    subtitle: "Show reactive bars around the music panel.",
                    systemImage: "waveform",
                    tint: .mint
                ) {
                    Toggle("", isOn: $model.settings.islandPanels.showsAudioBars)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }
        }
    }
}
