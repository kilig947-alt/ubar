import SwiftUI

// MARK: - Semantic Island Theme Tokens

enum IslandTheme {
    // Chrome
    static let background   = Color(hex: "0A0A0B")
    static let overlay      = Color(hex: "111113")
    static let border       = Color.white.opacity(0.08)

    // Text
    static let textPrimary   = Color(hex: "EDEDEE")
    static let textSecondary = Color.white.opacity(0.58)
    static let textMuted     = Color.white.opacity(0.36)

    // Accent
    static let accent      = Color(hex: "30F06E")
    static let accentMuted = Color(hex: "147330")

    // Status
    static let statusActive  = Color(hex: "30F06E")
    static let statusIdle    = Color.white.opacity(0.28)
    static let statusWarning = Color(hex: "FB923C")
    static let statusError   = Color(hex: "F87171")

    // Badge
    static let badgeFill   = Color.white.opacity(0.10)
    static let badgeStroke = Color.white.opacity(0.06)
    static let badgeText   = Color.white.opacity(0.82)
}

// MARK: - Legacy Theme (kept for settings & non-island surfaces)

enum BooBarTheme {
    static let islandGreen = IslandTheme.accent
    static let islandGreenMuted = IslandTheme.accentMuted
    static let islandBlack = IslandTheme.background
    static let islandPanel = IslandTheme.overlay
    static let islandCard = Color(hex: "121214")
    static let settingsBackground = Color(red: 0.98, green: 0.98, blue: 0.96)
    static let settingsCard = Color.white.opacity(0.88)
    static let subtleStroke = Color.black.opacity(0.08)
    static let islandStroke = IslandTheme.accent.opacity(0.52)
    static let inactivePill = Color.white.opacity(0.13)

    static func color(hex: String) -> Color {
        Color(hex: hex)
    }
}

// MARK: - Color Hex Initializer

extension Color {
    init(hex: String) {
        let value = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard value.count == 6, let intValue = Int(value, radix: 16) else {
            self = .white
            return
        }
        let red = Double((intValue >> 16) & 0xFF) / 255
        let green = Double((intValue >> 8) & 0xFF) / 255
        let blue = Double(intValue & 0xFF) / 255
        self = Color(red: red, green: green, blue: blue)
    }
}

// MARK: - Mascot

struct BooMascotView: View {
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            Circle()
                .fill(IslandTheme.accent)
            Circle()
                .fill(Color.white.opacity(0.95))
                .frame(width: size * 0.62, height: size * 0.62)
                .offset(y: size * 0.06)
            HStack(spacing: size * 0.28) {
                eye
                eye
            }
            .offset(y: -size * 0.06)
            Capsule()
                .fill(Color.black.opacity(0.22))
                .frame(width: size * 0.20, height: size * 0.045)
                .offset(y: size * 0.14)
        }
        .frame(width: size, height: size)
        .shadow(color: IslandTheme.accent.opacity(0.35), radius: 6)
        .accessibilityLabel("Boo mascot")
    }

    private var eye: some View {
        ZStack {
            Circle()
                .fill(IslandTheme.accent.opacity(0.3))
            Circle()
                .fill(Color.black.opacity(0.82))
                .frame(width: size * 0.08, height: size * 0.08)
        }
        .frame(width: size * 0.22, height: size * 0.22)
    }
}

// MARK: - Icon Button Style

struct IslandIconButtonStyle: ButtonStyle {
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(IslandTheme.textPrimary)
            .frame(width: 28, height: 28)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(backgroundFill(pressed: configuration.isPressed))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(IslandTheme.border, lineWidth: 0.5)
            )
            .onHover { isHovered = $0 }
    }

    private func backgroundFill(pressed: Bool) -> Color {
        if pressed {
            return IslandTheme.accent.opacity(0.22)
        } else if isHovered {
            return IslandTheme.accent.opacity(0.12)
        } else {
            return IslandTheme.overlay
        }
    }
}
