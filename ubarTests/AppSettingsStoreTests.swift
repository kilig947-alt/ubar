//
//  AppSettingsStoreTests.swift
//  ubarTests
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import Testing
@testable import ubar

struct AppSettingsStoreTests {
    @Test
    func jsonStoreRoundTripsSettings() throws {
        let folder = try TemporaryFolder()
        let store = JSONAppSettingsStore(
            fileURL: folder.url.appending(path: "settings.json")
        )
        let settings = AppSettings(
            startAtLogin: true,
            showCompletedEventHistory: false,
            watchDownloads: false,
            watchDownloadProgress: false,
            watchClipboard: true,
            showCodexStatus: false,
            monitorGitHub: true,
            monitorMail: true,
            monitorWebPages: true,
            autoCreateFileCards: false,
            runLocalRulesBeforeAI: true,
            requireConfirmationBeforeMovingFiles: false,
            sendOnlySnippetsToCloudAI: true,
            aiProvider: AIProviderConfiguration(
                provider: .openAI,
                modelName: "gpt-4.1-mini",
                endpointURL: URL(string: "https://api.openai.com/v1"),
                apiKeyName: "OPENAI_API_KEY",
                isEnabled: true
            ),
            watchedFolders: [
                URL(filePath: "/tmp/ubar-a"),
                URL(filePath: "/tmp/ubar-b")
            ],
            monitoredPages: [
                URL(string: "https://boobar.app/")!,
                URL(string: "https://example.com/")!
            ],
            githubRepositories: ["fguby/BooBar"],
            githubTokenName: "GH_TOKEN",
            mailFeedURL: URL(filePath: "/tmp/ubar-mail-feed.json"),
            fileInboxFolder: URL(filePath: "/tmp/ubar-inbox", directoryHint: .isDirectory)
        )

        try store.save(settings)
        let loaded = try #require(try store.load())

        #expect(loaded.startAtLogin == settings.startAtLogin)
        #expect(loaded.showCompletedEventHistory == settings.showCompletedEventHistory)
        #expect(loaded.watchDownloadProgress == settings.watchDownloadProgress)
        #expect(loaded.watchedFolders == settings.watchedFolders)
        #expect(loaded.monitoredPages == settings.monitoredPages)
        #expect(loaded.githubRepositories == settings.githubRepositories)
        #expect(loaded.githubTokenName == settings.githubTokenName)
        #expect(loaded.monitorMail == settings.monitorMail)
        #expect(loaded.autoCreateFileCards == settings.autoCreateFileCards)
        #expect(loaded.mailFeedURL == settings.mailFeedURL)
        #expect(loaded.fileInboxFolder == settings.fileInboxFolder)
        #expect(loaded.aiProvider == settings.aiProvider)
    }

    @Test
    func jsonStoreRoundTripsIslandPanelAndDeveloperPreferences() throws {
        let folder = try TemporaryFolder()
        let store = JSONAppSettingsStore(
            fileURL: folder.url.appending(path: "boobar-preferences.json")
        )
        let settings = AppSettings(
            islandBehavior: IslandBehaviorPreferences(
                expandMode: .click,
                hoverDelay: 0.4,
                hideInFullscreen: false,
                hideWhenNoActiveSession: true,
                collapseOnMouseExit: false
            ),
            islandAppearance: IslandAppearancePreferences(
                notchHeightAdjustment: 4,
                topIslandWidth: 420,
                contentFontSize: 13,
                maximumPanelHeight: 720,
                maximumPanelWidth: 700,
                lottieScale: 1.2,
                textDisplayMode: .full,
                mascotName: "Axolotl",
                accentColorHex: "#4455AA",
                tokenBalance: 9001
            ),
            islandPanels: IslandPanelPreferences(
                showsCalendarCard: false,
                showsTerminalStatsCard: false,
                showsGitHubCard: true,
                showsTerminalCard: false,
                musicPanelColorHex: "#223344",
                usesMinimalMusicBar: true,
                scrollsLyricsInIsland: true,
                showsAudioBars: false
            ),
            developerFeatures: DeveloperFeaturePreferences(
                mailRelay: true,
                codingActivity: false,
                chromeEnhancement: false,
                resourceDownload: true,
                smartNotes: true
            )
        )

        try store.save(settings)
        let loaded = try #require(try store.load())

        #expect(loaded.islandBehavior == settings.islandBehavior)
        #expect(loaded.islandAppearance == settings.islandAppearance)
        #expect(loaded.islandPanels == settings.islandPanels)
        #expect(loaded.developerFeatures == settings.developerFeatures)
    }

    @Test
    func jsonStoreLoadsPartialNestedIslandPreferencesWithDefaults() throws {
        let folder = try TemporaryFolder()
        let storeURL = folder.url.appending(path: "partial-nested-island-preferences.json")
        let json = """
        {
          "islandBehavior" : {
            "expandMode" : "click",
            "hideWhenNoActiveSession" : true
          },
          "islandAppearance" : {
            "topIslandWidth" : 420,
            "textDisplayMode" : "full",
            "mascotName" : "Axolotl"
          },
          "islandPanels" : {
            "showsGitHubCard" : true,
            "usesMinimalMusicBar" : true
          },
          "developerFeatures" : {
            "mailRelay" : true,
            "codingActivity" : false
          }
        }
        """
        try Data(json.utf8).write(to: storeURL)
        let store = JSONAppSettingsStore(fileURL: storeURL)

        let loaded = try #require(try store.load())
        let behaviorDefaults = IslandBehaviorPreferences()
        let appearanceDefaults = IslandAppearancePreferences()
        let panelDefaults = IslandPanelPreferences()
        let developerDefaults = DeveloperFeaturePreferences()

        #expect(loaded.islandBehavior.expandMode == .click)
        #expect(loaded.islandBehavior.hoverDelay == behaviorDefaults.hoverDelay)
        #expect(loaded.islandBehavior.hideInFullscreen == behaviorDefaults.hideInFullscreen)
        #expect(loaded.islandBehavior.hideWhenNoActiveSession)
        #expect(loaded.islandBehavior.collapseOnMouseExit == behaviorDefaults.collapseOnMouseExit)

        #expect(loaded.islandAppearance.notchHeightAdjustment == appearanceDefaults.notchHeightAdjustment)
        #expect(loaded.islandAppearance.topIslandWidth == 420)
        #expect(loaded.islandAppearance.contentFontSize == appearanceDefaults.contentFontSize)
        #expect(loaded.islandAppearance.maximumPanelHeight == appearanceDefaults.maximumPanelHeight)
        #expect(loaded.islandAppearance.maximumPanelWidth == appearanceDefaults.maximumPanelWidth)
        #expect(loaded.islandAppearance.lottieScale == appearanceDefaults.lottieScale)
        #expect(loaded.islandAppearance.textDisplayMode == .full)
        #expect(loaded.islandAppearance.mascotName == "Axolotl")
        #expect(loaded.islandAppearance.accentColorHex == appearanceDefaults.accentColorHex)
        #expect(loaded.islandAppearance.tokenBalance == appearanceDefaults.tokenBalance)

        #expect(loaded.islandPanels.showsCalendarCard == panelDefaults.showsCalendarCard)
        #expect(loaded.islandPanels.showsTerminalStatsCard == panelDefaults.showsTerminalStatsCard)
        #expect(loaded.islandPanels.showsGitHubCard)
        #expect(loaded.islandPanels.showsTerminalCard == panelDefaults.showsTerminalCard)
        #expect(loaded.islandPanels.musicPanelColorHex == panelDefaults.musicPanelColorHex)
        #expect(loaded.islandPanels.usesMinimalMusicBar)
        #expect(loaded.islandPanels.scrollsLyricsInIsland == panelDefaults.scrollsLyricsInIsland)
        #expect(loaded.islandPanels.showsAudioBars == panelDefaults.showsAudioBars)

        #expect(loaded.developerFeatures.mailRelay)
        #expect(!loaded.developerFeatures.codingActivity)
        #expect(loaded.developerFeatures.chromeEnhancement == developerDefaults.chromeEnhancement)
        #expect(loaded.developerFeatures.resourceDownload == developerDefaults.resourceDownload)
        #expect(loaded.developerFeatures.smartNotes == developerDefaults.smartNotes)
    }

    @Test
    func jsonStoreLoadsSettingsWrittenBeforeSensitiveFoldersExisted() throws {
        let folder = try TemporaryFolder()
        let storeURL = folder.url.appending(path: "legacy-settings.json")
        let json = """
        {
          "startAtLogin" : true,
          "showCompletedEventHistory" : false,
          "watchDownloads" : false,
          "watchClipboard" : true,
          "showCodexStatus" : true,
          "monitorWebPages" : false,
          "runLocalRulesBeforeAI" : true,
          "requireConfirmationBeforeMovingFiles" : true,
          "sendOnlySnippetsToCloudAI" : true,
          "watchedFolders" : [],
          "monitoredPages" : []
        }
        """
        try Data(json.utf8).write(to: storeURL)
        let store = JSONAppSettingsStore(fileURL: storeURL)

        let loaded = try #require(try store.load())

        #expect(loaded.startAtLogin)
        #expect(loaded.watchDownloadProgress)
        #expect(!loaded.monitorGitHub)
        #expect(!loaded.monitorMail)
        #expect(loaded.autoCreateFileCards)
        #expect(loaded.githubRepositories.isEmpty)
        #expect(loaded.githubTokenName == "GITHUB_TOKEN")
        #expect(loaded.mailFeedURL == AppSettings.defaultMailFeedURL())
        #expect(loaded.sensitiveFolders.isEmpty)
        #expect(loaded.fileInboxFolder == AppSettings.defaultFileInboxFolder())
        #expect(loaded.aiProvider == AIProviderConfiguration())
        #expect(loaded.islandBehavior == IslandBehaviorPreferences())
        #expect(loaded.islandAppearance == IslandAppearancePreferences())
        #expect(loaded.islandPanels == IslandPanelPreferences())
        #expect(loaded.developerFeatures == DeveloperFeaturePreferences())
    }

    @Test
    func aiProviderReadinessReflectsRequiredFields() {
        let disabled = AIProviderConfiguration()
        let openAI = AIProviderConfiguration(
            provider: .openAI,
            modelName: "gpt-4.1-mini",
            apiKeyName: "OPENAI_API_KEY",
            isEnabled: true
        )
        let localMissingEndpoint = AIProviderConfiguration(
            provider: .localServer,
            modelName: "llama",
            endpointURL: nil,
            isEnabled: true
        )

        #expect(!disabled.isReady)
        #expect(openAI.isReady)
        #expect(!localMissingEndpoint.isReady)
    }
}

private struct TemporaryFolder {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "ubar-settings-store-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
