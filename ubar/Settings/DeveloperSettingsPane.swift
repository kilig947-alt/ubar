import SwiftUI

struct DeveloperSettingsPane: View {
    @ObservedObject var model: UBarModel
    @State private var repositoryText = ""
    @State private var mailFeedPathText = ""
    @State private var webPageText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            SettingsSectionCard(title: "Developer features") {
                developerRow(
                    title: "Download progress",
                    subtitle: "Track partial downloads in watched folders.",
                    systemImage: "arrow.down.circle",
                    tint: .cyan,
                    isOn: $model.settings.watchDownloadProgress
                )

                developerRow(
                    title: "GitHub monitor",
                    subtitle: "Scan configured repositories for notification activity.",
                    systemImage: "chevron.left.forwardslash.chevron.right",
                    tint: .black,
                    isOn: $model.settings.monitorGitHub
                )

                developerRow(
                    title: "Mail monitor",
                    subtitle: "Read structured messages from the local mail feed.",
                    systemImage: "envelope",
                    tint: .blue,
                    isOn: $model.settings.monitorMail
                )

                developerRow(
                    title: "Web monitor",
                    subtitle: "Watch configured pages for meaningful content changes.",
                    systemImage: "globe",
                    tint: .orange,
                    isOn: $model.settings.monitorWebPages
                )
            }

            SettingsSectionCard(title: "Source configuration") {
                configRow(
                    title: "GitHub repository",
                    subtitle: model.settings.githubRepositories.isEmpty ? "Use owner/name, for example fguby/BooBar." : model.settings.githubRepositories.joined(separator: "\n"),
                    systemImage: "chevron.left.forwardslash.chevron.right",
                    tint: .black,
                    text: $repositoryText,
                    placeholder: "owner/repository",
                    actionTitle: "Add"
                ) {
                    model.addGitHubRepository(repositoryText)
                    repositoryText = ""
                }

                configRow(
                    title: "Mail feed file",
                    subtitle: model.settings.mailFeedURL.path,
                    systemImage: "envelope.open",
                    tint: .blue,
                    text: $mailFeedPathText,
                    placeholder: "Path to mail-feed.json",
                    actionTitle: "Use"
                ) {
                    let trimmed = mailFeedPathText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else {
                        return
                    }
                    model.setMailFeedURL(URL(filePath: trimmed))
                    mailFeedPathText = ""
                }

                configRow(
                    title: "Web page",
                    subtitle: model.settings.monitoredPages.isEmpty ? "No pages configured" : model.settings.monitoredPages.map(\.absoluteString).joined(separator: "\n"),
                    systemImage: "globe",
                    tint: .orange,
                    text: $webPageText,
                    placeholder: "https://boobar.app/",
                    actionTitle: "Watch"
                ) {
                    let trimmed = webPageText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard let url = URL(string: trimmed) else {
                        return
                    }
                    model.addMonitoredPage(url)
                    webPageText = ""
                }
            }

            SettingsSectionCard(title: "BooBar-style toggles") {
                developerRow(
                    title: "Mail relay",
                    subtitle: "Collect structured mail events from the local relay.",
                    systemImage: "envelope.badge",
                    tint: .blue,
                    isOn: $model.settings.developerFeatures.mailRelay
                )

                developerRow(
                    title: "Coding activity",
                    subtitle: "Show coding sessions and local task activity.",
                    systemImage: "curlybraces",
                    tint: .green,
                    isOn: $model.settings.developerFeatures.codingActivity
                )

                developerRow(
                    title: "Chrome enhancement",
                    subtitle: "Add browser context to active island events.",
                    systemImage: "globe.badge.chevron.backward",
                    tint: .orange,
                    isOn: $model.settings.developerFeatures.chromeEnhancement
                )

                developerRow(
                    title: "Resource download",
                    subtitle: "Track resource fetches as first-class events.",
                    systemImage: "arrow.down.doc",
                    tint: .purple,
                    isOn: $model.settings.developerFeatures.resourceDownload
                )

                developerRow(
                    title: "Smart notes",
                    subtitle: "Suggest local notes from active app context.",
                    systemImage: "note.text.badge.plus",
                    tint: .pink,
                    isOn: $model.settings.developerFeatures.smartNotes
                )
            }
        }
    }

    private func developerRow(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color,
        isOn: Binding<Bool>
    ) -> some View {
        SettingsFeatureRow(
            title: title,
            subtitle: subtitle,
            systemImage: systemImage,
            tint: tint
        ) {
            HStack(spacing: 12) {
                Button {
                    model.refreshNow()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Refresh \(title)")
                .accessibilityLabel("Refresh \(title)")

                Toggle("", isOn: isOn)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .accessibilityLabel(title)
            }
            .font(.system(size: 22, weight: .bold))
        }
    }

    private func configRow(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color,
        text: Binding<String>,
        placeholder: String,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        SettingsFeatureRow(
            title: title,
            subtitle: subtitle,
            systemImage: systemImage,
            tint: tint
        ) {
            HStack(spacing: 10) {
                TextField(placeholder, text: text)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 240)
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}
