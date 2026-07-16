import CoreGraphics
import Testing
@testable import ubar

#if os(macOS)
import AppKit

struct AppWindowControllerTests {
    @Test
    func settingsWindowSizeKeepsIdealSizeWhenScreenCanFitIt() {
        let size = AppWindowController.settingsWindowSize(
            forVisibleFrame: CGRect(x: 0, y: 0, width: 2_200, height: 1_700)
        )

        #expect(size.width == 1_600)
        #expect(size.height == 1_440)
    }

    @Test
    func settingsWindowSizeClampsToSmallScreenVisibleFrame() {
        let size = AppWindowController.settingsWindowSize(
            forVisibleFrame: CGRect(x: 0, y: 0, width: 1_100, height: 820)
        )

        #expect(size.width == 1_020)
        #expect(size.height == 740)
    }

    @Test
    func detailsWindowSizeCapsHeightAtPlanMaximum() {
        let size = AppWindowController.detailsWindowSize(
            for: IslandAppearancePreferences(
                maximumPanelHeight: 900,
                maximumPanelWidth: 720
            )
        )

        #expect(size.width == 720)
        #expect(size.height == 560)
    }

    @Test
    func detailsPanelFrameAttachesBelowBar() {
        let frame = AppWindowController.detailsPanelFrame(
            barFrame: CGRect(x: 480, y: 790, width: 720, height: 55),
            appearance: IslandAppearancePreferences(maximumPanelHeight: 900, maximumPanelWidth: 720),
            screenFrame: CGRect(x: 0, y: 0, width: 1_680, height: 1_050)
        )

        #expect(frame.width == 720)
        #expect(frame.height == 560)
        #expect(frame.midX == 840)
        #expect(frame.maxY == 790)
    }

    @Test
    func barPanelFramePinsToScreenTopCenter() {
        let frame = AppWindowController.barPanelFrame(
            topIslandWidth: 520,
            screenFrame: CGRect(x: 0, y: 0, width: 1_680, height: 1_050)
        )

        #expect(frame.width == 584)
        #expect(frame.height == 68)
        #expect(frame.midX == 840)
        #expect(frame.maxY == 1_050)
    }

    @Test
    func workbenchWindowFrameGrowsDownwardFromTopBar() {
        let frame = AppWindowController.workbenchWindowFrame(
            appearance: IslandAppearancePreferences(maximumPanelHeight: 900, maximumPanelWidth: 720),
            screenFrame: CGRect(x: 0, y: 0, width: 1_680, height: 1_050),
            isExpanded: true
        )

        #expect(frame.width == 720)
        #expect(frame.height == 615)
        #expect(frame.midX == 840)
        #expect(frame.maxY == 1_050)
    }

    @Test
    func detailsPanelFrameStaysInsideScreenHorizontally() {
        let frame = AppWindowController.detailsPanelFrame(
            barFrame: CGRect(x: 1_330, y: 850, width: 320, height: 68),
            appearance: IslandAppearancePreferences(maximumPanelHeight: 900, maximumPanelWidth: 720),
            screenFrame: CGRect(x: 0, y: 0, width: 1_680, height: 1_050)
        )

        #expect(frame.maxX == 1_668)
        #expect(frame.minX == 948)
    }

    @Test
    func islandPanelsUseOverlayWindowLevel() {
        #expect(AppWindowController.islandPanelLevel.rawValue >= NSWindow.Level.popUpMenu.rawValue)
    }

    @Test
    func detailsPanelStyleIsBorderlessAndNonActivating() {
        let style = AppWindowController.detailsPanelStyleMask

        #expect(style.contains(.borderless))
        #expect(style.contains(.nonactivatingPanel))
        #expect(!style.contains(.titled))
        #expect(!style.contains(.closable))
        #expect(!style.contains(.miniaturizable))
    }
}
#endif
