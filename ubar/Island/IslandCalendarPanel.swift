import SwiftUI

struct IslandCalendarPanel: View {
    let snapshot: IslandDashboardSnapshot.CalendarSnapshot

    static let layout = Layout()

    struct Layout {
        let leftCardWidth: CGFloat = 230
        let leftCardContentWidth: CGFloat = 206
        let dayCellWidth: CGFloat = 24
        let dayColumnSpacing: CGFloat = 6

        let monthGridWidth: CGFloat = 204
    }

    private let columns = Array(
        repeating: GridItem(.fixed(Self.layout.dayCellWidth), spacing: Self.layout.dayColumnSpacing),
        count: 7
    )

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button(action: {}) {
                        Image(systemName: "chevron.left.2")
                    }
                    .buttonStyle(IslandIconButtonStyle())

                    Button(action: {}) {
                        Image(systemName: "chevron.left")
                    }
                    .buttonStyle(IslandIconButtonStyle())

                    Spacer()

                    VStack(spacing: 1) {
                        Text(snapshot.monthTitle)
                            .font(.system(size: 19, weight: .heavy, design: .rounded))
                        Text(snapshot.yearTitle)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.6))
                    }

                    Spacer()

                    Button(action: {}) {
                        Image(systemName: "chevron.right")
                    }
                    .buttonStyle(IslandIconButtonStyle())

                    Button(action: {}) {
                        Image(systemName: "chevron.right.2")
                    }
                    .buttonStyle(IslandIconButtonStyle())
                }

                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(["S", "M", "T", "W", "T", "F", "S"], id: \.self) { label in
                        Text(label)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white.opacity(0.55))
                    }

                    ForEach(snapshot.days) { day in
                        Text("\(day.day)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(day.isToday ? .black : .white)
                            .frame(width: Self.layout.dayCellWidth, height: 24)
                            .background(day.isToday ? BooBarTheme.islandGreen : Color.clear, in: Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(day.hasEvents ? BooBarTheme.islandGreen : Color.clear, lineWidth: 2)
                            )
                    }
                }
            }
            .padding(12)
            .frame(width: Self.layout.leftCardWidth, height: 220)
            .background(BooBarTheme.islandPanel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(BooBarTheme.islandStroke, lineWidth: 1))

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(snapshot.dayTitle)
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                        Text(snapshot.dateTitle)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white.opacity(0.6))
                    }

                    Spacer()

                    Text("\(snapshot.selectedDayEventCount)")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(width: 25, height: 22)
                        .background(BooBarTheme.islandGreen, in: Capsule())
                }

                Spacer()

                if snapshot.selectedDayRows.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "calendar.badge.checkmark")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(.white.opacity(0.45))
                        Text("No schedule today")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                        Text("Calendar events and reminders will appear here.")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    VStack(spacing: 8) {
                        ForEach(snapshot.selectedDayRows) { row in
                            HStack(spacing: 8) {
                                Image(systemName: row.iconName)
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundStyle(.black)
                                    .frame(width: 24, height: 24)
                                    .background(BooBarTheme.islandGreen, in: RoundedRectangle(cornerRadius: 6))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.title)
                                        .lineLimit(1)
                                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                                    Text("\(row.statusText) · \(row.ageText)")
                                        .lineLimit(1)
                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.58))
                                }

                                Spacer(minLength: 0)
                            }
                            .padding(8)
                            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }

                Spacer()
            }
            .padding(14)
            .frame(width: 288, height: 220)
            .background(BooBarTheme.islandPanel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(BooBarTheme.islandStroke, lineWidth: 1))
        }
    }
}
