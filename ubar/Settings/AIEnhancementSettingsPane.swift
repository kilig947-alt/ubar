import SwiftUI

struct AIEnhancementSettingsPane: View {
    @ObservedObject var model: UBarModel

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            SettingsSectionCard(title: "AI engine") {
                SettingsFeatureRow(
                    title: "Enable AI",
                    subtitle: "Use cloud, local, or custom providers for summaries.",
                    systemImage: "sparkles",
                    tint: .purple
                ) {
                    Toggle("", isOn: $model.settings.aiProvider.isEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                Picker("Provider", selection: $model.settings.aiProvider.provider) {
                    ForEach(AIProviderConfiguration.Provider.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                .pickerStyle(.segmented)

                TextField("Model", text: $model.settings.aiProvider.modelName)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 18, weight: .bold, design: .rounded))

                TextField("API key environment name", text: $model.settings.aiProvider.apiKeyName)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 18, weight: .bold, design: .rounded))

                TextField("Endpoint URL", text: endpointText)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
            }

            SettingsSectionCard(title: "Local first") {
                SettingsFeatureRow(
                    title: "Run local rules before AI",
                    subtitle: "Let deterministic rules handle easy decisions first.",
                    systemImage: "checklist.checked",
                    tint: .green
                ) {
                    Toggle("", isOn: $model.settings.runLocalRulesBeforeAI)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsFeatureRow(
                    title: "Send only snippets",
                    subtitle: "Limit cloud requests to shortened event text.",
                    systemImage: "text.badge.checkmark",
                    tint: .blue
                ) {
                    Toggle("", isOn: $model.settings.sendOnlySnippetsToCloudAI)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            SettingsSectionCard(title: "Readiness") {
                SettingsFeatureRow(
                    title: readinessTitle,
                    subtitle: model.settings.aiProvider.readinessDescription,
                    systemImage: model.settings.aiProvider.isReady ? "checkmark.seal.fill" : "exclamationmark.triangle.fill",
                    tint: model.settings.aiProvider.isReady ? .green : .orange
                ) {
                    Text(model.settings.aiProvider.isReady ? "Ready" : "Review")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 22)
                        .frame(height: 46)
                        .background(Color.black.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    private var endpointText: Binding<String> {
        Binding(
            get: {
                model.settings.aiProvider.endpointURL?.absoluteString ?? ""
            },
            set: { value in
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                model.settings.aiProvider.endpointURL = trimmed.isEmpty ? nil : URL(string: trimmed)
            }
        )
    }

    private var readinessTitle: String {
        model.settings.aiProvider.isReady ? "AI is ready" : "AI needs setup"
    }
}
