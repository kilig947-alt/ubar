import AppKit
import SwiftUI

struct AboutSettingsPane: View {
    @ObservedObject var model: UBarModel

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            SettingsSectionCard(title: "UBar") {
                HStack(spacing: 24) {
                    BooMascotView(size: 116)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("UBar")
                            .font(.system(size: 54, weight: .black, design: .rounded))
                        Text("A local-first desktop island for files, events, and lightweight AI help.")
                            .font(.system(size: 21, weight: .heavy, design: .rounded))
                            .foregroundStyle(.black.opacity(0.52))
                    }

                    Spacer()
                }
                .padding(10)
            }

            SettingsSectionCard(title: "Status") {
                SettingsFeatureRow(
                    title: "Active events",
                    subtitle: "Events currently waiting in the island.",
                    systemImage: "bolt.badge.clock",
                    tint: BooBarTheme.islandGreen
                ) {
                    Text("\(model.eventStore.pendingCount)")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .monospacedDigit()
                }

                SettingsFeatureRow(
                    title: aiStatusTitle,
                    subtitle: model.settings.aiProvider.readinessDescription,
                    systemImage: "sparkles",
                    tint: model.settings.aiProvider.isReady ? .green : .orange
                ) {
                    Text(model.settings.aiProvider.provider.displayName)
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 20)
                        .frame(height: 46)
                        .background(Color.black.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                }
            }

            SettingsSectionCard(title: "App") {
                Button {
                    NSApp.terminate(nil)
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "power")
                            .font(.system(size: 22, weight: .bold))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Quit UBar")
                                .font(.system(size: 20, weight: .heavy, design: .rounded))
                            Text("Close the app and stop all monitoring.")
                                .font(.system(size: 15, weight: .medium, design: .rounded))
                                .foregroundStyle(.black.opacity(0.5))
                        }
                        Spacer()
                    }
                    .foregroundStyle(.red)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 18)
                    .frame(maxWidth: .infinity)
                    .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var aiStatusTitle: String {
        model.settings.aiProvider.isReady ? "AI ready" : "AI local rules"
    }
}
