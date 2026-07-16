//
//  AppWindowController.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

#if os(macOS)
import AppKit
import SwiftUI

@MainActor
final class AppWindowController: NSObject, NSWindowDelegate {
    private let model: UBarModel
    private var barPanel: NSPanel?
    private var settingsWindow: NSWindow?
    private var isWorkbenchExpanded = false

    nonisolated static let detailsPanelStyleMask: NSWindow.StyleMask = [.borderless, .nonactivatingPanel]
    nonisolated static let islandPanelLevel = NSWindow.Level.popUpMenu
    nonisolated static let hotZoneWindowHeight: CGFloat = 750

    init(model: UBarModel) {
        self.model = model
    }

    func showBar() {
        guard !model.settings.islandBehavior.hideWhenNoActiveSession || model.eventStore.pendingCount > 0 else {
            barPanel?.orderOut(nil)
            return
        }

        guard barPanel == nil else {
            updateBarCollectionBehavior()
            updateWorkbenchContent()
            positionBarPanel()
            barPanel?.orderFrontRegardless()
            return
        }

        let panel = NSPanel(
            contentRect: Self.workbenchWindowFrame(
                appearance: model.settings.islandAppearance,
                screenFrame: NSScreen.main?.frame ?? .init(x: 0, y: 0, width: 1_680, height: 1_050),
                isExpanded: isWorkbenchExpanded
            ),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = Self.islandPanelLevel
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = false
        panel.acceptsMouseMovedEvents = true

        barPanel = panel
        updateWorkbenchContent()
        updateBarCollectionBehavior()
        positionBarPanel()
        panel.orderFrontRegardless()
    }

    func showDetails() {
        if isWorkbenchExpanded {
            positionBarPanel()
            return
        }
        if barPanel == nil {
            showBar()
        }
        isWorkbenchExpanded = true
        updateWorkbenchContent()
        positionBarPanel()
        barPanel?.orderFrontRegardless()
    }

    func hideDetails() {
        guard isWorkbenchExpanded else {
            return
        }
        isWorkbenchExpanded = false
        updateWorkbenchContent()
        positionBarPanel()
    }

    func showSettings() {
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let windowSize = Self.settingsWindowSize(
            forVisibleFrame: NSScreen.main?.visibleFrame ?? .init(x: 0, y: 0, width: 1_680, height: 1_520)
        )
        let window = NSWindow(
            contentRect: .init(x: 0, y: 0, width: windowSize.width, height: windowSize.height),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "UBar Settings"
        window.minSize = .init(width: 900, height: 700)
        window.contentView = NSHostingView(rootView: SettingsView(model: model))
        window.center()
        window.isReleasedWhenClosed = false
        window.delegate = self
        settingsWindow = window

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow else {
            return
        }

        if closingWindow === settingsWindow {
            settingsWindow = nil
        }
    }

    private func updateWorkbenchContent() {
        guard let barPanel else {
            return
        }

        barPanel.contentView = NSHostingView(
            rootView: IslandWorkbenchView(
                model: model,
                isExpanded: isWorkbenchExpanded,
                onOpenDetails: { [weak self] in
                    self?.showDetails()
                },
                onCloseDetails: { [weak self] in
                    self?.hideDetails()
                },
                onOpenSettings: { [weak self] in
                    self?.showSettings()
                }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        )
    }

    private func positionBarPanel() {
        guard let screen = NSScreen.main, let barPanel else {
            return
        }

        let targetFrame = Self.workbenchWindowFrame(
            appearance: model.settings.islandAppearance,
            screenFrame: screen.frame,
            isExpanded: isWorkbenchExpanded
        )
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.38
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.25, 0.1, 0.25, 1.0)
            barPanel.animator().setFrame(targetFrame, display: true)
        }
    }

    private func updateBarCollectionBehavior() {
        guard let barPanel else {
            return
        }

        var behavior: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .stationary]
        if !model.settings.islandBehavior.hideInFullscreen {
            behavior.insert(.fullScreenAuxiliary)
        }
        barPanel.collectionBehavior = behavior
    }

    nonisolated static func settingsWindowSize(forVisibleFrame visibleFrame: CGRect) -> CGSize {
        let idealSize = CGSize(width: 1_600, height: 1_440)
        let minimumSize = CGSize(width: 900, height: 700)
        let margin = CGSize(width: 80, height: 80)
        let availableSize = CGSize(
            width: max(minimumSize.width, visibleFrame.width - margin.width),
            height: max(minimumSize.height, visibleFrame.height - margin.height)
        )

        return CGSize(
            width: min(idealSize.width, availableSize.width),
            height: min(idealSize.height, availableSize.height)
        )
    }

    nonisolated static func detailsWindowSize(for appearance: IslandAppearancePreferences) -> CGSize {
        CGSize(
            width: appearance.maximumPanelWidth,
            height: min(appearance.maximumPanelHeight, 560)
        )
    }

    nonisolated static func workbenchWindowWidth(for appearance: IslandAppearancePreferences) -> CGFloat {
        max(appearance.topIslandWidth + 64, appearance.maximumPanelWidth)
    }

    nonisolated static func workbenchWindowHeight(
        for appearance: IslandAppearancePreferences,
        isExpanded: Bool
    ) -> CGFloat {
        isExpanded ? 55 + detailsWindowSize(for: appearance).height : 55
    }

    nonisolated static func workbenchWindowFrame(
        appearance: IslandAppearancePreferences,
        screenFrame: CGRect,
        isExpanded: Bool
    ) -> CGRect {
        let size = CGSize(
            width: workbenchWindowWidth(for: appearance),
            height: workbenchWindowHeight(for: appearance, isExpanded: isExpanded)
        )
        return CGRect(
            x: screenFrame.midX - size.width / 2,
            y: screenFrame.maxY - size.height,
            width: size.width,
            height: size.height
        )
    }

    nonisolated static func barPanelFrame(topIslandWidth: CGFloat, screenFrame: CGRect) -> CGRect {
        let size = CGSize(width: topIslandWidth + 64, height: 68)
        return CGRect(
            x: screenFrame.midX - size.width / 2,
            y: screenFrame.maxY - size.height,
            width: size.width,
            height: size.height
        )
    }

    nonisolated static func hotZoneWindowFrame(screenFrame: CGRect) -> CGRect {
        CGRect(
            x: screenFrame.minX,
            y: screenFrame.maxY - hotZoneWindowHeight,
            width: screenFrame.width,
            height: hotZoneWindowHeight
        )
    }

    nonisolated static func isPointInIslandHotZone(
        _ point: CGPoint,
        barFrame: CGRect,
        detailsFrame: CGRect?
    ) -> Bool {
        if barFrame.insetBy(dx: -10, dy: -8).contains(point) {
            return true
        }

        if let detailsFrame, detailsFrame.insetBy(dx: -8, dy: -8).contains(point) {
            return true
        }

        return false
    }

    nonisolated static func detailsPanelFrame(
        barFrame: CGRect,
        appearance: IslandAppearancePreferences,
        screenFrame: CGRect
    ) -> CGRect {
        let size = detailsWindowSize(for: appearance)
        let horizontalMargin: CGFloat = 12
        let minX = screenFrame.minX + horizontalMargin
        let maxX = screenFrame.maxX - horizontalMargin
        let idealX = barFrame.midX - size.width / 2
        let originX = min(max(idealX, minX), maxX - size.width)
        let originY = barFrame.minY - size.height

        return CGRect(origin: CGPoint(x: originX, y: originY), size: size)
    }
}
#endif
