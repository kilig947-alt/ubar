#if os(macOS)
import AppKit

extension NSScreen {
    /// Whether the screen has a physical camera notch (MacBook Pro 2021+).
    var ubar_hasPhysicalNotch: Bool {
        safeAreaInsets.top > 0
    }

    /// The height of the physical notch area. Returns 0 on non-notched displays.
    var ubar_notchHeight: CGFloat {
        safeAreaInsets.top
    }

    /// The width of the physical notch, computed from the auxiliary top areas.
    /// Returns 0 on non-notched displays.
    var ubar_notchWidth: CGFloat {
        guard ubar_hasPhysicalNotch else { return 0 }
        let leftWidth = auxiliaryTopLeftArea?.width ?? 0
        let rightWidth = auxiliaryTopRightArea?.width ?? 0
        if leftWidth > 0 || rightWidth > 0 {
            return frame.width - leftWidth - rightWidth
        }
        // Fallback: estimate notch width
        return 224
    }
}
#endif
