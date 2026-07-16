//
//  AIProviderConfiguration.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

struct AIProviderConfiguration: Codable, Equatable {
    enum Provider: String, CaseIterable, Codable, Identifiable {
        case disabled
        case openAI
        case anthropic
        case localServer
        case custom

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .disabled:
                "Disabled"
            case .openAI:
                "OpenAI"
            case .anthropic:
                "Anthropic"
            case .localServer:
                "Local Server"
            case .custom:
                "Custom"
            }
        }
    }

    var provider: Provider
    var modelName: String
    var endpointURL: URL?
    var apiKeyName: String
    var isEnabled: Bool

    init(
        provider: Provider = .disabled,
        modelName: String = "",
        endpointURL: URL? = nil,
        apiKeyName: String = "",
        isEnabled: Bool = false
    ) {
        self.provider = provider
        self.modelName = modelName
        self.endpointURL = endpointURL
        self.apiKeyName = apiKeyName
        self.isEnabled = isEnabled
    }

    var isReady: Bool {
        guard isEnabled, provider != .disabled else {
            return false
        }

        switch provider {
        case .disabled:
            return false
        case .localServer, .custom:
            return endpointURL != nil && !modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .openAI, .anthropic:
            return !modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !apiKeyName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    var readinessDescription: String {
        guard isEnabled, provider != .disabled else {
            return "Local rules only"
        }

        if isReady {
            return "\(provider.displayName) configured"
        }

        switch provider {
        case .disabled:
            return "Local rules only"
        case .localServer, .custom:
            return "Endpoint and model required"
        case .openAI, .anthropic:
            return "Model and API key name required"
        }
    }
}
