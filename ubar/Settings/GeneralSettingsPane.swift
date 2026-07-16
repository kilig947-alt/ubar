import AppKit
import SwiftUI

struct GeneralSettingsPane: View {
    @ObservedObject var model: UBarModel

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            SettingsSectionCard(title: "System") {
                SettingsFeatureRow(
                    title: "Watch folders",
                    subtitle: "Disable this to stop detecting new files.",
                    systemImage: "folder",
                    tint: .green
                ) {
                    Toggle("", isOn: $model.settings.watchDownloads)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsFeatureRow(
                    title: "Download progress",
                    subtitle: "Create events for active partial downloads.",
                    systemImage: "arrow.down.circle",
                    tint: .cyan
                ) {
                    Toggle("", isOn: $model.settings.watchDownloadProgress)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsFeatureRow(
                    title: "Clipboard",
                    subtitle: "Create local events from newly copied text and links.",
                    systemImage: "doc.on.clipboard",
                    tint: .purple
                ) {
                    Toggle("", isOn: $model.settings.watchClipboard)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsFeatureRow(
                    title: "Codex status",
                    subtitle: "Show local coding task status in the island.",
                    systemImage: "terminal",
                    tint: .black
                ) {
                    Toggle("", isOn: $model.settings.showCodexStatus)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsFeatureRow(
                    title: "Completed history",
                    subtitle: "Keep completed and dismissed events visible in lists.",
                    systemImage: "clock.arrow.circlepath",
                    tint: .blue
                ) {
                    Toggle("", isOn: $model.settings.showCompletedEventHistory)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            SettingsSectionCard(title: "Language") {
                SettingsFeatureRow(
                    title: "Interface language",
                    subtitle: "Uses the macOS language for now.",
                    systemImage: "globe",
                    tint: .blue
                ) {
                    Text("Follow System")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 24)
                        .frame(height: 48)
                        .background(Color.black.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                }
            }

            SettingsSectionCard(title: "Expand") {
                Picker("Expand mode", selection: $model.settings.islandBehavior.expandMode) {
                    ForEach(IslandExpandMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text("Hover delay")
                        .font(.system(size: 18, weight: .bold))
                    Slider(value: $model.settings.islandBehavior.hoverDelay, in: 0.05...0.6, step: 0.05)
                    Text(String(format: "%.2fs", model.settings.islandBehavior.hoverDelay))
                        .monospacedDigit()
                        .font(.system(size: 18, weight: .bold))
                }
            }

            SettingsSectionCard(title: "Hide") {
                VStack(spacing: 14) {
                    Toggle("Hide in fullscreen", isOn: $model.settings.islandBehavior.hideInFullscreen)
                    Toggle("Hide when no active session", isOn: $model.settings.islandBehavior.hideWhenNoActiveSession)
                    Toggle("Collapse when mouse exits", isOn: $model.settings.islandBehavior.collapseOnMouseExit)
                }
                .toggleStyle(.switch)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
            }
        }
    }
}
