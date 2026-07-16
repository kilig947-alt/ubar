import Foundation

struct IslandDashboardSnapshot: Equatable {
    let tokenText: String
    let codexUsageTitle: String
    let codexUsageDetail: String
    let taskRows: [TaskRow]
    let calendar: CalendarSnapshot
    let weatherText: String

    init(
        events: [IslandEvent],
        settings: AppSettings,
        calendar: Calendar = .current,
        now: Date = .now,
        weatherText: String = "☁ Hangzhou 30°C H65% W2"
    ) {
        tokenText = "\(settings.islandAppearance.tokenBalance) Token"
        codexUsageTitle = "Codex usage unavailable"
        codexUsageDetail = "Usage will appear when Codex exposes local session usage."
        taskRows = events
            .enumerated()
            .sorted { lhs, rhs in
                if lhs.element.priority == rhs.element.priority {
                    if lhs.element.createdAt == rhs.element.createdAt {
                        return lhs.offset < rhs.offset
                    }
                    return lhs.element.createdAt > rhs.element.createdAt
                }
                return lhs.element.priority > rhs.element.priority
            }
            .map { TaskRow(event: $0.element, now: now) }
        self.calendar = CalendarSnapshot(events: events, calendar: calendar, now: now)
        self.weatherText = weatherText
    }

    static func relativeAgeText(from start: Date, to end: Date) -> String {
        let seconds = max(0, Int(end.timeIntervalSince(start)))
        if seconds < 60 {
            return "\(seconds)s"
        }
        let minutes = seconds / 60
        if minutes < 60 {
            return "\(minutes)m"
        }
        let hours = minutes / 60
        if hours < 24 {
            return "\(hours)h"
        }
        return "\(hours / 24)d"
    }

    struct TaskRow: Identifiable, Equatable {
        let id: UUID
        let iconName: String
        let title: String
        let summary: String
        let statusText: String
        let eventCountText: String
        let ageText: String
        let priority: IslandEvent.Priority

        init(event: IslandEvent, now: Date) {
            id = event.id
            iconName = event.kind.symbolName
            title = event.title
            summary = event.summary
            statusText = event.status.dashboardDisplayName
            eventCountText = event.source == .codex ? "events" : event.source.displayName
            ageText = IslandDashboardSnapshot.relativeAgeText(from: event.createdAt, to: now)
            priority = event.priority
        }
    }

    struct CalendarSnapshot: Equatable {
        let monthTitle: String
        let yearTitle: String
        let dayTitle: String
        let dateTitle: String
        let days: [Day]
        let selectedDayEventCount: Int
        let selectedDayRows: [SelectedDayRow]

        init(events: [IslandEvent], calendar: Calendar, now: Date) {
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "MMMM"
            monthTitle = formatter.string(from: now)
            formatter.dateFormat = "yyyy"
            yearTitle = formatter.string(from: now)
            formatter.dateFormat = "EEEE"
            dayTitle = formatter.string(from: now)
            formatter.dateFormat = "yyyy-MM-dd"
            dateTitle = formatter.string(from: now)

            let eventDays = Set(events.map { calendar.startOfDay(for: $0.createdAt) })
            let range = calendar.range(of: .day, in: .month, for: now) ?? 1..<31
            let components = calendar.dateComponents([.year, .month], from: now)
            days = range.compactMap { day in
                var dayComponents = components
                dayComponents.day = day
                guard let date = calendar.date(from: dayComponents) else {
                    return nil
                }
                let start = calendar.startOfDay(for: date)
                return Day(
                    day: day,
                    isToday: calendar.isDate(date, inSameDayAs: now),
                    hasEvents: eventDays.contains(start)
                )
            }

            let todayEvents = events
                .filter { calendar.isDate($0.createdAt, inSameDayAs: now) }
                .enumerated()
                .sorted { lhs, rhs in
                    if lhs.element.createdAt == rhs.element.createdAt {
                        return lhs.offset < rhs.offset
                    }
                    return lhs.element.createdAt > rhs.element.createdAt
                }
                .map(\.element)
            selectedDayEventCount = todayEvents.count
            selectedDayRows = todayEvents.prefix(3).map { SelectedDayRow(event: $0, now: now) }
        }

        struct Day: Identifiable, Equatable {
            var id: Int { day }
            let day: Int
            let isToday: Bool
            let hasEvents: Bool
        }

        struct SelectedDayRow: Identifiable, Equatable {
            let id: UUID
            let iconName: String
            let title: String
            let statusText: String
            let ageText: String

            init(event: IslandEvent, now: Date) {
                id = event.id
                iconName = event.kind.symbolName
                title = event.title
                statusText = event.status.dashboardDisplayName
                ageText = IslandDashboardSnapshot.relativeAgeText(from: event.createdAt, to: now)
            }
        }
    }
}

private extension IslandEvent.Status {
    var dashboardDisplayName: String {
        switch self {
        case .pending:
            "Running"
        case .waitingForConfirmation:
            "Waiting"
        case .completed:
            "Done"
        case .dismissed:
            "Dismissed"
        }
    }
}
