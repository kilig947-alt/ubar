//
//  RuntimeStatus.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation

struct RuntimeStatus: Equatable {
    enum Level: String, Codable {
        case info
        case warning
        case error
    }

    var level: Level
    var title: String
    var message: String
    var occurredAt: Date

    static func info(_ title: String, message: String, occurredAt: Date = .now) -> RuntimeStatus {
        RuntimeStatus(level: .info, title: title, message: message, occurredAt: occurredAt)
    }

    static func warning(_ title: String, message: String, occurredAt: Date = .now) -> RuntimeStatus {
        RuntimeStatus(level: .warning, title: title, message: message, occurredAt: occurredAt)
    }

    static func error(_ title: String, message: String, occurredAt: Date = .now) -> RuntimeStatus {
        RuntimeStatus(level: .error, title: title, message: message, occurredAt: occurredAt)
    }
}

struct SourceRuntimeStatus: Equatable {
    var source: IslandEvent.Source
    var isEnabled: Bool
    var lastScannedAt: Date?
    var lastEventCount: Int
    var errorMessage: String?

    var displayState: String {
        if !isEnabled {
            return "Off"
        }

        if errorMessage != nil {
            return "Error"
        }

        guard lastScannedAt != nil else {
            return "Ready"
        }

        return "\(lastEventCount) events"
    }
}
