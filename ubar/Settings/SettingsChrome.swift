import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case appearance
    case panels
    case fileOrganization
    case aiEnhancement
    case developer
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .appearance: "Appearance"
        case .panels: "Panel"
        case .fileOrganization: "Files"
        case .aiEnhancement: "AI"
        case .developer: "Developer"
        case .about: "About"
        }
    }

    var symbolName: String {
        switch self {
        case .general: "gearshape.fill"
        case .appearance: "capsule"
        case .panels: "rectangle.on.rectangle.badge.person.crop"
        case .fileOrganization: "folder.badge.gearshape"
        case .aiEnhancement: "sparkles"
        case .developer: "hammer.fill"
        case .about: "info.circle.fill"
        }
    }
}

struct SettingsTabBar: View {
    @Binding var selectedTab: SettingsTab

    var body: some View {
        HStack(spacing: 16) {
            ForEach(SettingsTab.allCases) { tab in
                Button {
                    selectedTab = tab
                } label: {
                    VStack(spacing: 12) {
                        Image(systemName: tab.symbolName)
                            .font(.system(size: 42, weight: .bold))
                        Text(tab.title)
                            .font(.system(size: 22, weight: .heavy, design: .rounded))
                    }
                    .foregroundStyle(selectedTab == tab ? Color.blue : Color.black.opacity(0.72))
                    .frame(width: 132, height: 132)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(selectedTab == tab ? Color.white : Color.clear)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityValue(selectedTab == tab ? "Selected" : "")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(BooBarTheme.subtleStroke, lineWidth: 1)
        )
    }
}

struct SettingsSectionCard<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(.black.opacity(0.66))
            VStack(spacing: 14) {
                content
            }
            .padding(20)
            .background(BooBarTheme.settingsCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(BooBarTheme.subtleStroke, lineWidth: 1)
            )
        }
    }
}

struct SettingsFeatureRow<Accessory: View>: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color
    let accessory: Accessory

    init(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.tint = tint
        self.accessory = accessory()
    }

    var body: some View {
        HStack(spacing: 18) {
            Image(systemName: systemImage)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 56, height: 56)
                .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 21, weight: .heavy, design: .rounded))
                Text(subtitle)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.48))
                    .lineLimit(2)
                    .truncationMode(.middle)
            }
            Spacer()
            accessory
        }
        .padding(14)
        .background(Color.black.opacity(0.035), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct SettingsValueSlider: View {
    let title: String
    let value: Binding<Double>
    let range: ClosedRange<Double>
    let step: Double
    let suffix: String

    init(
        _ title: String,
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double,
        suffix: String = ""
    ) {
        self.title = title
        self.value = value
        self.range = range
        self.step = step
        self.suffix = suffix
    }

    var body: some View {
        HStack(spacing: 18) {
            Text(title)
                .font(.system(size: 18, weight: .bold))
                .frame(width: 220, alignment: .leading)
            Slider(value: value, in: range, step: step)
            Text(formattedValue)
                .monospacedDigit()
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.black.opacity(0.58))
                .frame(width: 90, alignment: .trailing)
        }
        .padding(.vertical, 4)
    }

    private var formattedValue: String {
        if step < 1 {
            return String(format: "%.2f%@", value.wrappedValue, suffix)
        }

        return String(format: "%.0f%@", value.wrappedValue, suffix)
    }
}
