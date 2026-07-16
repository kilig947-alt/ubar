import Foundation

struct IslandShellSnapshot: Equatable {
    let weatherText: String
    let compactWeatherText: String
    let displayWeatherText: String
    let tokenText: String
    let batteryText: String
    let liveStatusText: String
    let isLive: Bool
    let statusSegments: [ActivitySegment]

    init(
        events: [IslandEvent],
        settings: AppSettings,
        now: Date = .now,
        weatherText: String = "☁ Hangzhou 30°C H65% W2",
        batteryPercent: Int = 100,
        isLive: Bool = true
    ) {
        self.weatherText = weatherText
        compactWeatherText = Self.compactWeather(from: weatherText)
        switch settings.islandAppearance.textDisplayMode {
        case .compact:
            displayWeatherText = compactWeatherText
        case .full:
            displayWeatherText = weatherText
        }
        tokenText = "\(settings.islandAppearance.tokenBalance) Token"

        let clampedBattery = min(100, max(0, batteryPercent))
        batteryText = "\(clampedBattery)%"
        self.isLive = isLive
        liveStatusText = isLive ? "Live" : "Paused"
        statusSegments = Self.makeStatusSegments(events: events, now: now)
    }

    struct ActivitySegment: Identifiable, Equatable {
        let id: String
        let text: String
    }

    private static func compactWeather(from text: String) -> String {
        let tokens = text.split(separator: " ").map(String.init)
        guard tokens.count >= 3 else {
            return text
        }

        let descriptorIndex = tokens.firstIndex { token in
            token.contains("°C") || token.isWeatherMetricToken(prefix: "H") || token.isWeatherMetricToken(prefix: "W")
        } ?? 0

        guard descriptorIndex > 0 else {
            return text
        }

        let icon = tokens[0]
        let descriptorTokens = tokens[descriptorIndex...]
        return ([icon] + descriptorTokens).joined(separator: " ")
    }

    private static func makeStatusSegments(events: [IslandEvent], now: Date) -> [ActivitySegment] {
        let fiveHoursAgo = now.addingTimeInterval(-5 * 60 * 60)
        let sevenDaysAgo = now.addingTimeInterval(-7 * 24 * 60 * 60)
        let recentActiveCount = events.filter { event in
            event.createdAt >= fiveHoursAgo && event.createdAt <= now && !event.status.isResolvedForShell
        }.count
        let recentEventCount = events.filter { event in
            event.createdAt >= sevenDaysAgo && event.createdAt <= now
        }.count

        return [
            ActivitySegment(id: "5h", text: "5h \(recentActiveCount) active"),
            ActivitySegment(id: "7d", text: "7d \(recentEventCount) events")
        ]
    }
}

private extension IslandEvent.Status {
    var isResolvedForShell: Bool {
        switch self {
        case .completed, .dismissed:
            true
        case .pending, .waitingForConfirmation:
            false
        }
    }
}

private extension String {
    func isWeatherMetricToken(prefix: Character) -> Bool {
        guard first == prefix else {
            return false
        }

        return dropFirst().first?.isNumber == true
    }
}
