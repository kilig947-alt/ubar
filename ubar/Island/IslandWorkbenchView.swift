import SwiftUI

struct IslandWorkbenchView: View {
    @ObservedObject var model: UBarModel
    let isExpanded: Bool
    let onOpenDetails: () -> Void
    let onCloseDetails: () -> Void
    let onOpenSettings: () -> Void
    @State private var hoverOpenTask: DispatchWorkItem?
    @State private var hoverCloseTask: DispatchWorkItem?

    private var cornerRadii: (top: CGFloat, bottom: CGFloat) {
        let baseTop: CGFloat = NSScreen.main?.ubar_hasPhysicalNotch == true ? 3 : 6
        return isExpanded ? (top: 16, bottom: 24) : (top: baseTop, bottom: 18)
    }

    var body: some View {
        VStack(spacing: 0) {
            TopIslandBarView(
                model: model,
                onOpenDetails: onOpenDetails,
                onOpenSettings: onOpenSettings
            )

            if isExpanded {
                IslandExpandedView(
                    model: model,
                    onOpenSettings: onOpenSettings
                )
                .transition(.opacity)
            }
        }
        .padding(.leading, isExpanded ? 18 : 20)
        .padding(.trailing, isExpanded ? 18 : 17)
        .frame(
            width: AppWindowController.workbenchWindowWidth(for: model.settings.islandAppearance),
            height: AppWindowController.workbenchWindowHeight(
                for: model.settings.islandAppearance,
                isExpanded: isExpanded
            ),
            alignment: .top
        )
        .background(
            IslandNotchShape(
                topCornerRadius: cornerRadii.top,
                bottomCornerRadius: cornerRadii.bottom
            )
            .fill(IslandTheme.background)
        )
        .animation(.spring(response: 0.42, dampingFraction: 0.82), value: isExpanded)
        .contentShape(Rectangle())
        .onHover(perform: handleHover)
    }

    private func handleHover(_ isHovering: Bool) {
        hoverOpenTask?.cancel()
        hoverOpenTask = nil
        hoverCloseTask?.cancel()
        hoverCloseTask = nil

        if isHovering {
            guard model.settings.islandBehavior.expandMode == .hover, !isExpanded else {
                return
            }
            let task = DispatchWorkItem {
                onOpenDetails()
            }
            hoverOpenTask = task
            DispatchQueue.main.asyncAfter(
                deadline: .now() + model.settings.islandBehavior.hoverDelay,
                execute: task
            )
        } else if isExpanded, model.settings.islandBehavior.collapseOnMouseExit {
            let task = DispatchWorkItem {
                onCloseDetails()
            }
            hoverCloseTask = task
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: task)
        }
    }
}
