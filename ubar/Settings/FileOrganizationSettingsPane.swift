import AppKit
import SwiftUI

struct FileOrganizationSettingsPane: View {
    @ObservedObject var model: UBarModel

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            SettingsSectionCard(title: "File cards") {
                SettingsFeatureRow(
                    title: "Auto-create file cards",
                    subtitle: "Create searchable local cards when new files are detected.",
                    systemImage: "rectangle.stack.badge.plus",
                    tint: .blue
                ) {
                    Toggle("", isOn: $model.settings.autoCreateFileCards)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsFeatureRow(
                    title: model.fileCardStatusTitle,
                    subtitle: model.fileCardStatusDetail,
                    systemImage: "rectangle.stack.fill",
                    tint: .green
                ) {
                    Text(model.fileCards.isEmpty ? "Waiting" : "Indexed")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 18)
                        .frame(height: 42)
                        .background(Color.black.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                }
            }

            SettingsSectionCard(title: "Watched folders") {
                if model.settings.watchedFolders.isEmpty {
                    Text("No watched folders")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.42))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                } else {
                    ForEach(model.settings.watchedFolders, id: \.self) { folder in
                        SettingsFeatureRow(
                            title: folder.lastPathComponent,
                            subtitle: folder.path,
                            systemImage: "folder",
                            tint: .blue
                        ) {
                            Button {
                                model.removeWatchedFolder(folder)
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)
                            .font(.system(size: 24, weight: .bold))
                            .help("Remove watched folder")
                        }
                    }
                }

                Button {
                    chooseWatchedFolder()
                } label: {
                    Label("Add Watched Folder", systemImage: "folder.badge.plus")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                }
                .buttonStyle(.borderedProminent)
            }

            SettingsSectionCard(title: "Inbox") {
                SettingsFeatureRow(
                    title: model.settings.fileInboxFolder.lastPathComponent,
                    subtitle: model.settings.fileInboxFolder.path,
                    systemImage: "tray.full",
                    tint: .green
                ) {
                    HStack(spacing: 10) {
                        Button {
                            chooseFileInboxFolder()
                        } label: {
                            Image(systemName: "folder")
                        }
                        .buttonStyle(.borderless)
                        .help("Choose inbox folder")

                        Button {
                            model.resetFileInboxFolder()
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                        }
                        .buttonStyle(.borderless)
                        .help("Reset inbox folder")
                    }
                    .font(.system(size: 22, weight: .bold))
                }
            }

            SettingsSectionCard(title: "Sensitive folders") {
                SettingsFeatureRow(
                    title: "Require confirmation",
                    subtitle: "Ask before moving files in sensitive locations.",
                    systemImage: "hand.raised.fill",
                    tint: .orange
                ) {
                    Toggle("", isOn: $model.settings.requireConfirmationBeforeMovingFiles)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                if model.settings.sensitiveFolders.isEmpty {
                    Text("No sensitive folders")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.42))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                } else {
                    ForEach(model.settings.sensitiveFolders, id: \.self) { folder in
                        SettingsFeatureRow(
                            title: folder.lastPathComponent,
                            subtitle: folder.path,
                            systemImage: "folder.badge.questionmark",
                            tint: .red
                        ) {
                            Button {
                                model.removeSensitiveFolder(folder)
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)
                            .font(.system(size: 24, weight: .bold))
                            .help("Remove sensitive folder")
                        }
                    }
                }

                Button {
                    chooseSensitiveFolder()
                } label: {
                    Label("Add Sensitive Folder", systemImage: "folder.badge.plus")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func chooseWatchedFolder() {
#if os(macOS)
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.canCreateDirectories = false

        if panel.runModal() == .OK {
            for url in panel.urls {
                model.addWatchedFolder(url)
            }
        }
#endif
    }

    private func chooseFileInboxFolder() {
#if os(macOS)
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true

        if panel.runModal() == .OK, let url = panel.url {
            model.setFileInboxFolder(url)
        }
#endif
    }

    private func chooseSensitiveFolder() {
#if os(macOS)
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.canCreateDirectories = false

        if panel.runModal() == .OK {
            for url in panel.urls {
                model.addSensitiveFolder(url)
            }
        }
#endif
    }
}
