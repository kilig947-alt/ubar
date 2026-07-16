//
//  AppSettings.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

enum IslandExpandMode: String, CaseIterable, Codable, Equatable, Identifiable {
    case hover
    case click

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .hover:
            "Hover"
        case .click:
            "Click"
        }
    }
}

enum IslandTextDisplayMode: String, CaseIterable, Codable, Equatable, Identifiable {
    case compact
    case full

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .compact:
            "Compact"
        case .full:
            "Full"
        }
    }
}

struct IslandBehaviorPreferences: Codable, Equatable {
    var expandMode: IslandExpandMode
    var hoverDelay: Double
    var hideInFullscreen: Bool
    var hideWhenNoActiveSession: Bool
    var collapseOnMouseExit: Bool

    private enum CodingKeys: String, CodingKey {
        case expandMode
        case hoverDelay
        case hideInFullscreen
        case hideWhenNoActiveSession
        case collapseOnMouseExit
    }

    init(
        expandMode: IslandExpandMode = .hover,
        hoverDelay: Double = 0.15,
        hideInFullscreen: Bool = true,
        hideWhenNoActiveSession: Bool = false,
        collapseOnMouseExit: Bool = true
    ) {
        self.expandMode = expandMode
        self.hoverDelay = hoverDelay
        self.hideInFullscreen = hideInFullscreen
        self.hideWhenNoActiveSession = hideWhenNoActiveSession
        self.collapseOnMouseExit = collapseOnMouseExit
    }

    init(from decoder: Decoder) throws {
        let defaults = IslandBehaviorPreferences()
        let container = try decoder.container(keyedBy: CodingKeys.self)

        expandMode = try container.decodeIfPresent(IslandExpandMode.self, forKey: .expandMode) ?? defaults.expandMode
        hoverDelay = try container.decodeIfPresent(Double.self, forKey: .hoverDelay) ?? defaults.hoverDelay
        hideInFullscreen = try container.decodeIfPresent(Bool.self, forKey: .hideInFullscreen) ?? defaults.hideInFullscreen
        hideWhenNoActiveSession = try container.decodeIfPresent(Bool.self, forKey: .hideWhenNoActiveSession) ?? defaults.hideWhenNoActiveSession
        collapseOnMouseExit = try container.decodeIfPresent(Bool.self, forKey: .collapseOnMouseExit) ?? defaults.collapseOnMouseExit
    }
}

struct IslandAppearancePreferences: Codable, Equatable {
    var notchHeightAdjustment: Double
    var topIslandWidth: Double
    var contentFontSize: Double
    var maximumPanelHeight: Double
    var maximumPanelWidth: Double
    var lottieScale: Double
    var textDisplayMode: IslandTextDisplayMode
    var mascotName: String
    var accentColorHex: String
    var tokenBalance: Int

    private enum CodingKeys: String, CodingKey {
        case notchHeightAdjustment
        case topIslandWidth
        case contentFontSize
        case maximumPanelHeight
        case maximumPanelWidth
        case lottieScale
        case textDisplayMode
        case mascotName
        case accentColorHex
        case tokenBalance
    }

    init(
        notchHeightAdjustment: Double = 2,
        topIslandWidth: Double = 377,
        contentFontSize: Double = 11,
        maximumPanelHeight: Double = 640,
        maximumPanelWidth: Double = 620,
        lottieScale: Double = 0.8,
        textDisplayMode: IslandTextDisplayMode = .compact,
        mascotName: String = "Frog",
        accentColorHex: String = "#30EF6F",
        tokenBalance: Int = 37_736
    ) {
        self.notchHeightAdjustment = notchHeightAdjustment
        self.topIslandWidth = topIslandWidth
        self.contentFontSize = contentFontSize
        self.maximumPanelHeight = maximumPanelHeight
        self.maximumPanelWidth = maximumPanelWidth
        self.lottieScale = lottieScale
        self.textDisplayMode = textDisplayMode
        self.mascotName = mascotName
        self.accentColorHex = accentColorHex
        self.tokenBalance = tokenBalance
    }

    init(from decoder: Decoder) throws {
        let defaults = IslandAppearancePreferences()
        let container = try decoder.container(keyedBy: CodingKeys.self)

        notchHeightAdjustment = try container.decodeIfPresent(Double.self, forKey: .notchHeightAdjustment) ?? defaults.notchHeightAdjustment
        topIslandWidth = try container.decodeIfPresent(Double.self, forKey: .topIslandWidth) ?? defaults.topIslandWidth
        contentFontSize = try container.decodeIfPresent(Double.self, forKey: .contentFontSize) ?? defaults.contentFontSize
        maximumPanelHeight = try container.decodeIfPresent(Double.self, forKey: .maximumPanelHeight) ?? defaults.maximumPanelHeight
        maximumPanelWidth = try container.decodeIfPresent(Double.self, forKey: .maximumPanelWidth) ?? defaults.maximumPanelWidth
        lottieScale = try container.decodeIfPresent(Double.self, forKey: .lottieScale) ?? defaults.lottieScale
        textDisplayMode = try container.decodeIfPresent(IslandTextDisplayMode.self, forKey: .textDisplayMode) ?? defaults.textDisplayMode
        mascotName = try container.decodeIfPresent(String.self, forKey: .mascotName) ?? defaults.mascotName
        accentColorHex = try container.decodeIfPresent(String.self, forKey: .accentColorHex) ?? defaults.accentColorHex
        tokenBalance = try container.decodeIfPresent(Int.self, forKey: .tokenBalance) ?? defaults.tokenBalance
    }
}

struct IslandPanelPreferences: Codable, Equatable {
    var showsCalendarCard: Bool
    var showsTerminalStatsCard: Bool
    var showsGitHubCard: Bool
    var showsTerminalCard: Bool
    var musicPanelColorHex: String
    var usesMinimalMusicBar: Bool
    var scrollsLyricsInIsland: Bool
    var showsAudioBars: Bool

    private enum CodingKeys: String, CodingKey {
        case showsCalendarCard
        case showsTerminalStatsCard
        case showsGitHubCard
        case showsTerminalCard
        case musicPanelColorHex
        case usesMinimalMusicBar
        case scrollsLyricsInIsland
        case showsAudioBars
    }

    init(
        showsCalendarCard: Bool = true,
        showsTerminalStatsCard: Bool = true,
        showsGitHubCard: Bool = false,
        showsTerminalCard: Bool = true,
        musicPanelColorHex: String = "#EF3030",
        usesMinimalMusicBar: Bool = false,
        scrollsLyricsInIsland: Bool = false,
        showsAudioBars: Bool = true
    ) {
        self.showsCalendarCard = showsCalendarCard
        self.showsTerminalStatsCard = showsTerminalStatsCard
        self.showsGitHubCard = showsGitHubCard
        self.showsTerminalCard = showsTerminalCard
        self.musicPanelColorHex = musicPanelColorHex
        self.usesMinimalMusicBar = usesMinimalMusicBar
        self.scrollsLyricsInIsland = scrollsLyricsInIsland
        self.showsAudioBars = showsAudioBars
    }

    init(from decoder: Decoder) throws {
        let defaults = IslandPanelPreferences()
        let container = try decoder.container(keyedBy: CodingKeys.self)

        showsCalendarCard = try container.decodeIfPresent(Bool.self, forKey: .showsCalendarCard) ?? defaults.showsCalendarCard
        showsTerminalStatsCard = try container.decodeIfPresent(Bool.self, forKey: .showsTerminalStatsCard) ?? defaults.showsTerminalStatsCard
        showsGitHubCard = try container.decodeIfPresent(Bool.self, forKey: .showsGitHubCard) ?? defaults.showsGitHubCard
        showsTerminalCard = try container.decodeIfPresent(Bool.self, forKey: .showsTerminalCard) ?? defaults.showsTerminalCard
        musicPanelColorHex = try container.decodeIfPresent(String.self, forKey: .musicPanelColorHex) ?? defaults.musicPanelColorHex
        usesMinimalMusicBar = try container.decodeIfPresent(Bool.self, forKey: .usesMinimalMusicBar) ?? defaults.usesMinimalMusicBar
        scrollsLyricsInIsland = try container.decodeIfPresent(Bool.self, forKey: .scrollsLyricsInIsland) ?? defaults.scrollsLyricsInIsland
        showsAudioBars = try container.decodeIfPresent(Bool.self, forKey: .showsAudioBars) ?? defaults.showsAudioBars
    }
}

struct DeveloperFeaturePreferences: Codable, Equatable {
    var mailRelay: Bool
    var codingActivity: Bool
    var chromeEnhancement: Bool
    var resourceDownload: Bool
    var smartNotes: Bool

    private enum CodingKeys: String, CodingKey {
        case mailRelay
        case codingActivity
        case chromeEnhancement
        case resourceDownload
        case smartNotes
    }

    init(
        mailRelay: Bool = false,
        codingActivity: Bool = true,
        chromeEnhancement: Bool = true,
        resourceDownload: Bool = false,
        smartNotes: Bool = false
    ) {
        self.mailRelay = mailRelay
        self.codingActivity = codingActivity
        self.chromeEnhancement = chromeEnhancement
        self.resourceDownload = resourceDownload
        self.smartNotes = smartNotes
    }

    init(from decoder: Decoder) throws {
        let defaults = DeveloperFeaturePreferences()
        let container = try decoder.container(keyedBy: CodingKeys.self)

        mailRelay = try container.decodeIfPresent(Bool.self, forKey: .mailRelay) ?? defaults.mailRelay
        codingActivity = try container.decodeIfPresent(Bool.self, forKey: .codingActivity) ?? defaults.codingActivity
        chromeEnhancement = try container.decodeIfPresent(Bool.self, forKey: .chromeEnhancement) ?? defaults.chromeEnhancement
        resourceDownload = try container.decodeIfPresent(Bool.self, forKey: .resourceDownload) ?? defaults.resourceDownload
        smartNotes = try container.decodeIfPresent(Bool.self, forKey: .smartNotes) ?? defaults.smartNotes
    }
}

struct AppSettings: Codable, Equatable {
    var startAtLogin: Bool
    var showCompletedEventHistory: Bool
    var watchDownloads: Bool
    var watchDownloadProgress: Bool
    var watchClipboard: Bool
    var showCodexStatus: Bool
    var monitorGitHub: Bool
    var monitorMail: Bool
    var monitorWebPages: Bool
    var autoCreateFileCards: Bool
    var runLocalRulesBeforeAI: Bool
    var requireConfirmationBeforeMovingFiles: Bool
    var sendOnlySnippetsToCloudAI: Bool
    var aiProvider: AIProviderConfiguration
    var watchedFolders: [URL]
    var monitoredPages: [URL]
    var githubRepositories: [String]
    var githubTokenName: String
    var mailFeedURL: URL
    var sensitiveFolders: [URL]
    var fileInboxFolder: URL
    var islandBehavior: IslandBehaviorPreferences
    var islandAppearance: IslandAppearancePreferences
    var islandPanels: IslandPanelPreferences
    var developerFeatures: DeveloperFeaturePreferences

    private enum CodingKeys: String, CodingKey {
        case startAtLogin
        case showCompletedEventHistory
        case watchDownloads
        case watchDownloadProgress
        case watchClipboard
        case showCodexStatus
        case monitorGitHub
        case monitorMail
        case monitorWebPages
        case autoCreateFileCards
        case runLocalRulesBeforeAI
        case requireConfirmationBeforeMovingFiles
        case sendOnlySnippetsToCloudAI
        case aiProvider
        case watchedFolders
        case monitoredPages
        case githubRepositories
        case githubTokenName
        case mailFeedURL
        case sensitiveFolders
        case fileInboxFolder
        case islandBehavior
        case islandAppearance
        case islandPanels
        case developerFeatures
    }

    init(
        startAtLogin: Bool = false,
        showCompletedEventHistory: Bool = true,
        watchDownloads: Bool = true,
        watchDownloadProgress: Bool = true,
        watchClipboard: Bool = true,
        showCodexStatus: Bool = true,
        monitorGitHub: Bool = false,
        monitorMail: Bool = false,
        monitorWebPages: Bool = false,
        autoCreateFileCards: Bool = true,
        runLocalRulesBeforeAI: Bool = true,
        requireConfirmationBeforeMovingFiles: Bool = true,
        sendOnlySnippetsToCloudAI: Bool = true,
        aiProvider: AIProviderConfiguration = AIProviderConfiguration(),
        watchedFolders: [URL] = AppSettings.defaultWatchedFolders(),
        monitoredPages: [URL] = [],
        githubRepositories: [String] = [],
        githubTokenName: String = "GITHUB_TOKEN",
        mailFeedURL: URL = AppSettings.defaultMailFeedURL(),
        sensitiveFolders: [URL] = [],
        fileInboxFolder: URL = AppSettings.defaultFileInboxFolder(),
        islandBehavior: IslandBehaviorPreferences = IslandBehaviorPreferences(),
        islandAppearance: IslandAppearancePreferences = IslandAppearancePreferences(),
        islandPanels: IslandPanelPreferences = IslandPanelPreferences(),
        developerFeatures: DeveloperFeaturePreferences = DeveloperFeaturePreferences()
    ) {
        self.startAtLogin = startAtLogin
        self.showCompletedEventHistory = showCompletedEventHistory
        self.watchDownloads = watchDownloads
        self.watchDownloadProgress = watchDownloadProgress
        self.watchClipboard = watchClipboard
        self.showCodexStatus = showCodexStatus
        self.monitorGitHub = monitorGitHub
        self.monitorMail = monitorMail
        self.monitorWebPages = monitorWebPages
        self.autoCreateFileCards = autoCreateFileCards
        self.runLocalRulesBeforeAI = runLocalRulesBeforeAI
        self.requireConfirmationBeforeMovingFiles = requireConfirmationBeforeMovingFiles
        self.sendOnlySnippetsToCloudAI = sendOnlySnippetsToCloudAI
        self.aiProvider = aiProvider
        self.watchedFolders = watchedFolders
        self.monitoredPages = monitoredPages
        self.githubRepositories = githubRepositories
        self.githubTokenName = githubTokenName
        self.mailFeedURL = mailFeedURL
        self.sensitiveFolders = sensitiveFolders
        self.fileInboxFolder = fileInboxFolder
        self.islandBehavior = islandBehavior
        self.islandAppearance = islandAppearance
        self.islandPanels = islandPanels
        self.developerFeatures = developerFeatures
    }

    init(from decoder: Decoder) throws {
        let defaults = AppSettings()
        let container = try decoder.container(keyedBy: CodingKeys.self)

        startAtLogin = try container.decodeIfPresent(Bool.self, forKey: .startAtLogin) ?? defaults.startAtLogin
        showCompletedEventHistory = try container.decodeIfPresent(Bool.self, forKey: .showCompletedEventHistory) ?? defaults.showCompletedEventHistory
        watchDownloads = try container.decodeIfPresent(Bool.self, forKey: .watchDownloads) ?? defaults.watchDownloads
        watchDownloadProgress = try container.decodeIfPresent(Bool.self, forKey: .watchDownloadProgress) ?? defaults.watchDownloadProgress
        watchClipboard = try container.decodeIfPresent(Bool.self, forKey: .watchClipboard) ?? defaults.watchClipboard
        showCodexStatus = try container.decodeIfPresent(Bool.self, forKey: .showCodexStatus) ?? defaults.showCodexStatus
        monitorGitHub = try container.decodeIfPresent(Bool.self, forKey: .monitorGitHub) ?? defaults.monitorGitHub
        monitorMail = try container.decodeIfPresent(Bool.self, forKey: .monitorMail) ?? defaults.monitorMail
        monitorWebPages = try container.decodeIfPresent(Bool.self, forKey: .monitorWebPages) ?? defaults.monitorWebPages
        autoCreateFileCards = try container.decodeIfPresent(Bool.self, forKey: .autoCreateFileCards) ?? defaults.autoCreateFileCards
        runLocalRulesBeforeAI = try container.decodeIfPresent(Bool.self, forKey: .runLocalRulesBeforeAI) ?? defaults.runLocalRulesBeforeAI
        requireConfirmationBeforeMovingFiles = try container.decodeIfPresent(Bool.self, forKey: .requireConfirmationBeforeMovingFiles) ?? defaults.requireConfirmationBeforeMovingFiles
        sendOnlySnippetsToCloudAI = try container.decodeIfPresent(Bool.self, forKey: .sendOnlySnippetsToCloudAI) ?? defaults.sendOnlySnippetsToCloudAI
        aiProvider = try container.decodeIfPresent(AIProviderConfiguration.self, forKey: .aiProvider) ?? defaults.aiProvider
        watchedFolders = try container.decodeIfPresent([URL].self, forKey: .watchedFolders) ?? defaults.watchedFolders
        monitoredPages = try container.decodeIfPresent([URL].self, forKey: .monitoredPages) ?? defaults.monitoredPages
        githubRepositories = try container.decodeIfPresent([String].self, forKey: .githubRepositories) ?? defaults.githubRepositories
        githubTokenName = try container.decodeIfPresent(String.self, forKey: .githubTokenName) ?? defaults.githubTokenName
        mailFeedURL = try container.decodeIfPresent(URL.self, forKey: .mailFeedURL) ?? defaults.mailFeedURL
        sensitiveFolders = try container.decodeIfPresent([URL].self, forKey: .sensitiveFolders) ?? defaults.sensitiveFolders
        fileInboxFolder = try container.decodeIfPresent(URL.self, forKey: .fileInboxFolder) ?? defaults.fileInboxFolder
        islandBehavior = try container.decodeIfPresent(IslandBehaviorPreferences.self, forKey: .islandBehavior) ?? defaults.islandBehavior
        islandAppearance = try container.decodeIfPresent(IslandAppearancePreferences.self, forKey: .islandAppearance) ?? defaults.islandAppearance
        islandPanels = try container.decodeIfPresent(IslandPanelPreferences.self, forKey: .islandPanels) ?? defaults.islandPanels
        developerFeatures = try container.decodeIfPresent(DeveloperFeaturePreferences.self, forKey: .developerFeatures) ?? defaults.developerFeatures
    }

    static func defaultWatchedFolders() -> [URL] {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)
        return downloads
    }

    static func defaultFileInboxFolder() -> URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
            .first ?? FileManager.default.homeDirectoryForCurrentUser
        return documents
            .appending(path: "UBar", directoryHint: .isDirectory)
            .appending(path: "Inbox", directoryHint: .isDirectory)
    }

    static func defaultMailFeedURL() -> URL {
        let supportFolder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.temporaryDirectory
        return supportFolder
            .appending(path: "UBar", directoryHint: .isDirectory)
            .appending(path: "mail-feed.json")
    }
}
