import SwiftUI

struct IslandEventListView: View {
    let snapshot: IslandDashboardSnapshot
    let events: [IslandEvent]
    let model: UBarModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(snapshot.codexUsageTitle)
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .foregroundStyle(BooBarTheme.islandGreen)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .frame(height: 49)
                .background(BooBarTheme.islandCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )

            ForEach(events) { event in
                IslandDashboardEventRow(
                    event: event,
                    row: snapshot.taskRows.first { $0.id == event.id },
                    actions: model.actions(for: event),
                    onAction: { action in
                        model.performAction(action, for: event, confirmed: event.status == .waitingForConfirmation)
                    }
                )
            }
        }
    }
}

private struct IslandDashboardEventRow: View {
    let event: IslandEvent
    let row: IslandDashboardSnapshot.TaskRow?
    let actions: [WorkflowAction]
    let onAction: (WorkflowAction) -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(iconColor.opacity(0.18))
                Image(systemName: event.kind.symbolName)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(iconColor)
            }
            .frame(width: 50, height: 50)

            VStack(alignment: .leading, spacing: 5) {
                Text(event.title)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Text(row?.statusText ?? event.status.displayName)
                        .foregroundStyle(.yellow)
                    Text("-")
                        .foregroundStyle(.white.opacity(0.45))
                    Text(row?.ageText ?? "")
                        .foregroundStyle(.white.opacity(0.68))
                }
                .font(.system(size: 11, weight: .bold, design: .rounded))

                Text(event.summary)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(1)
            }

            Spacer()

            if let action = actions.first {
                Button {
                    onAction(action)
                } label: {
                    Image(systemName: action.kind.symbolName)
                }
                .buttonStyle(IslandIconButtonStyle())
                .help(action.title)
            }
        }
        .padding(12)
        .background(BooBarTheme.islandCard, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private var iconColor: Color {
        switch event.priority {
        case .urgent:
            .red
        case .high:
            .orange
        case .normal:
            BooBarTheme.islandGreen
        case .low:
            .white.opacity(0.55)
        }
    }
}
