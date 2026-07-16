//
//  TopIslandBarView.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import SwiftUI

struct TopIslandBarView: View {
    @ObservedObject var model: UBarModel
    let onOpenDetails: () -> Void
    let onOpenSettings: () -> Void
    @State private var hoverOpenTask: DispatchWorkItem?

    private var store: IslandEventStore {
        model.eventStore
    }

    var body: some View {
        islandContent
        .frame(height: 55)
        .contentShape(Rectangle())
        .onTapGesture {
            if model.settings.islandBehavior.expandMode == .click {
                onOpenDetails()
            }
        }
        .onHover(perform: handleHover)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Open UBar details")
        .accessibilityHint("Shows the expanded island dashboard.")
        .accessibilityAddTraits(.isButton)
    }

    private var islandContent: some View {
        HStack(spacing: 10) {
            BooMascotView(size: 28 * model.settings.islandAppearance.lottieScale)

            Rectangle()
                .fill(IslandTheme.border)
                .frame(width: 1, height: 20)

            weatherLabel
            Spacer(minLength: 8)
            tokenBadge
            statusDot
        }
    }

    private var weatherLabel: some View {
        Text(shellSnapshot.displayWeatherText)
            .font(.system(size: model.settings.islandAppearance.contentFontSize + 1, weight: .medium, design: .monospaced))
            .foregroundStyle(IslandTheme.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private var tokenBadge: some View {
        Text(shellSnapshot.tokenText)
            .font(.system(size: model.settings.islandAppearance.contentFontSize, weight: .semibold, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(IslandTheme.badgeText)
            .padding(.horizontal, 12)
            .frame(height: 26)
            .background(IslandTheme.badgeFill, in: Capsule())
            .overlay(Capsule().strokeBorder(IslandTheme.badgeStroke, lineWidth: 0.5))
    }

    private var statusDot: some View {
        Circle()
            .fill(shellSnapshot.isLive ? IslandTheme.statusActive : IslandTheme.statusIdle)
            .frame(width: 10, height: 10)
            .shadow(color: shellSnapshot.isLive ? IslandTheme.statusActive.opacity(0.5) : .clear, radius: 4)
            .overlay(
                Circle()
                    .stroke(IslandTheme.statusActive.opacity(shellSnapshot.isLive ? 0.3 : 0), lineWidth: 2)
                    .frame(width: 18, height: 18)
                    .scaleEffect(pulseScale)
                    .opacity(pulseOpacity)
            )
            .onAppear {
                if shellSnapshot.isLive {
                    withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                        pulseScale = 1.4
                        pulseOpacity = 0
                    }
                }
            }
            .help(shellSnapshot.liveStatusText)
    }

    @State private var pulseScale: CGFloat = 1.0
    @State private var pulseOpacity: Double = 0.4

    private var shellSnapshot: IslandShellSnapshot {
        IslandShellSnapshot(
            events: store.activityEvents,
            settings: model.settings
        )
    }

    private func handleHover(_ isHovering: Bool) {
        hoverOpenTask?.cancel()
        hoverOpenTask = nil

        guard model.settings.islandBehavior.expandMode == .hover, isHovering else {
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
    }
}
