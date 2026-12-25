import SwiftUI

enum Theme {
    // Цвета тёмной темы для 10-foot UI (по макету Hermes TV)
    static let background = Color(red: 0.031, green: 0.043, blue: 0.059)
    static let panel = Color(red: 0.071, green: 0.094, blue: 0.129)
    static let panel2 = Color(red: 0.090, green: 0.125, blue: 0.169)
    static let surface = panel
    static let elevatedSurface = panel2
    static let assistantBubble = panel2
    static let userBubble = Color(red: 0.208, green: 0.780, blue: 0.710).opacity(0.18)
    static let errorBubble = Color(red: 0.290, green: 0.114, blue: 0.141)
    static let errorBorder = Color(red: 0.855, green: 0.322, blue: 0.388)
    static let warningBackground = Color(red: 0.275, green: 0.204, blue: 0.063)
    static let warningBorder = Color(red: 0.937, green: 0.694, blue: 0.227)
    static let codeBackground = Color(red: 0.043, green: 0.055, blue: 0.075)
    static let inputBackground = Color(red: 0.055, green: 0.078, blue: 0.110)

    static let accent = Color("AccentColor")
    static let accentInk = Color(red: 0.024, green: 0.082, blue: 0.071)
    static let accentGlow = accent.opacity(0.32)
    static let danger = Color(red: 0.855, green: 0.322, blue: 0.388)
    static let statusConnected = Color(red: 0.243, green: 0.827, blue: 0.569)
    static let statusPending = Color(red: 0.937, green: 0.694, blue: 0.227)
    static let statusOffline = Color(red: 0.855, green: 0.322, blue: 0.388)
    static let statusIdle = Color(red: 0.576, green: 0.631, blue: 0.678)

    static let textPrimary = Color(red: 0.953, green: 0.969, blue: 0.980)
    static let textSecondary = Color(red: 0.769, green: 0.820, blue: 0.863)
    static let textMuted = Color(red: 0.576, green: 0.631, blue: 0.678)
    static let borderSubtle = Color.white.opacity(0.13)

    static let backgroundGradient = RadialGradient(
        gradient: Gradient(stops: [
            .init(color: Color(red: 0.086, green: 0.133, blue: 0.176), location: 0.0),
            .init(color: Color(red: 0.039, green: 0.059, blue: 0.082), location: 0.55),
            .init(color: Color(red: 0.027, green: 0.039, blue: 0.059), location: 1.0)
        ]),
        center: UnitPoint(x: 0.10, y: 0.0),
        startRadius: 20,
        endRadius: 1500
    )

    static let answerCardGradient = LinearGradient(
        colors: [
            Color(red: 0.094, green: 0.137, blue: 0.184),
            Color(red: 0.063, green: 0.090, blue: 0.125)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let shelfCardGradient = LinearGradient(
        colors: [
            Color(red: 0.090, green: 0.133, blue: 0.173),
            Color(red: 0.051, green: 0.075, blue: 0.106)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Типографика (минимум 22 pt для подписей)
    static let heroTitleFont = Font.system(size: 54, weight: .bold)
    static let answerHeadlineFont = Font.system(size: 38, weight: .bold)
    static let headerTitleFont = Font.system(size: 36, weight: .bold)
    static let cardTitleFont = Font.system(size: 30, weight: .bold)
    static let sectionTitleFont = Font.system(size: 28, weight: .semibold)
    static let messageFont = Font.system(size: 29, weight: .regular)
    static let promptTitleFont = Font.system(size: 32, weight: .semibold)
    static let buttonFont = Font.system(size: 25, weight: .semibold)
    static let statusFont = Font.system(size: 24, weight: .medium)
    static let codeFont = Font.system(size: 24, weight: .medium, design: .monospaced)
    static let captionFont = Font.system(size: 22, weight: .regular)
    static let metaFont = Font.system(size: 22, weight: .medium)

    // Отступы и радиусы
    static let screenHorizontalPadding: CGFloat = 68
    static let screenVerticalPadding: CGFloat = 40
    static let bubbleCornerRadius: CGFloat = 24
    static let cardCornerRadius: CGFloat = 28
    static let controlCornerRadius: CGFloat = 18

    static func statusColor(for state: ConnectionState) -> Color {
        switch state {
        case .connected:
            return statusConnected
        case .connecting, .reconnecting:
            return statusPending
        case .failed:
            return statusOffline
        case .idle:
            return statusIdle
        }
    }
}

struct HermesButtonStyle: ButtonStyle {
    enum Variant {
        case primary
        case secondary
        case danger
        case quickCommand
        case ghost
        case iconCircle
    }

    let variant: Variant

    func makeBody(configuration: Configuration) -> some View {
        HermesButtonBody(configuration: configuration, variant: variant)
    }
}

private struct HermesButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let variant: HermesButtonStyle.Variant

    @Environment(\.isFocused) private var isFocused
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Group {
            if variant == .iconCircle {
                configuration.label
                    .font(Theme.buttonFont)
                    .foregroundStyle(foregroundColor)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(backgroundColor))
                    .overlay(Circle().strokeBorder(borderColor, lineWidth: isFocused ? 4 : 1.5))
            } else {
                configuration.label
                    .font(labelFont)
                    .foregroundStyle(foregroundColor)
                    .padding(.horizontal, horizontalPadding)
                    .padding(.vertical, verticalPadding)
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(backgroundColor)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(borderColor, lineWidth: isFocused ? 4 : 1.5)
                    )
            }
        }
        .shadow(
            color: isFocused ? focusShadowColor : .clear,
            radius: isFocused ? 18 : 0,
            x: 0,
            y: isFocused ? 6 : 0
        )
        .scaleEffect(scale)
        .opacity(isEnabled ? 1.0 : 0.45)
        .animation(.easeOut(duration: 0.16), value: isFocused)
        .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
    }

    private var labelFont: Font {
        switch variant {
        case .ghost, .quickCommand:
            return Theme.statusFont
        default:
            return Theme.buttonFont
        }
    }

    private var cornerRadius: CGFloat {
        switch variant {
        case .ghost:
            return 16
        default:
            return Theme.controlCornerRadius
        }
    }

    private var horizontalPadding: CGFloat {
        switch variant {
        case .quickCommand, .ghost:
            return 22
        case .iconCircle:
            return 0
        default:
            return 28
        }
    }

    private var verticalPadding: CGFloat {
        switch variant {
        case .quickCommand:
            return 15
        case .ghost:
            return 12
        case .iconCircle:
            return 0
        default:
            return 17
        }
    }

    private var scale: CGFloat {
        if configuration.isPressed { return 0.96 }
        return isFocused ? 1.05 : 1.0
    }

    private var backgroundColor: Color {
        switch variant {
        case .primary:
            return isFocused ? Color.white : Theme.accent
        case .danger:
            return isFocused ? Color(red: 0.94, green: 0.36, blue: 0.42) : Theme.danger
        case .secondary:
            return isFocused ? Color.white.opacity(0.24) : Theme.panel2
        case .quickCommand:
            return isFocused ? Theme.accent : Theme.panel.opacity(0.92)
        case .ghost:
            return isFocused ? Theme.accent.opacity(0.25) : Color.black.opacity(0.32)
        case .iconCircle:
            return isFocused ? Theme.accent : Theme.panel.opacity(0.90)
        }
    }

    private var foregroundColor: Color {
        switch variant {
        case .primary:
            return Theme.accentInk
        case .quickCommand, .iconCircle:
            return isFocused ? Theme.accentInk : Theme.textPrimary
        default:
            return Theme.textPrimary
        }
    }

    private var borderColor: Color {
        if isFocused {
            return .white.opacity(0.95)
        }
        switch variant {
        case .primary:
            return Theme.accent.opacity(0.9)
        case .danger:
            return Theme.errorBorder.opacity(0.85)
        default:
            return Theme.borderSubtle
        }
    }

    private var focusShadowColor: Color {
        switch variant {
        case .primary, .quickCommand, .iconCircle, .ghost:
            return Theme.accentGlow
        case .danger:
            return Theme.danger.opacity(0.45)
        case .secondary:
            return Color.black.opacity(0.55)
        }
    }
}

struct HermesTileButtonStyle: ButtonStyle {
    let isPrimary: Bool

    func makeBody(configuration: Configuration) -> some View {
        HermesTileButtonBody(configuration: configuration, isPrimary: isPrimary)
    }
}

private struct HermesTileButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let isPrimary: Bool

    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .foregroundStyle(Theme.textPrimary)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                    .fill(tileBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: isFocused ? 4 : 1.5)
            )
            .shadow(
                color: isFocused ? Theme.accentGlow : .clear,
                radius: isFocused ? 22 : 0,
                x: 0,
                y: isFocused ? 8 : 0
            )
            .scaleEffect(configuration.isPressed ? 0.97 : (isFocused ? 1.03 : 1.0))
            .animation(.easeOut(duration: 0.16), value: isFocused)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
    }

    private var tileBackground: LinearGradient {
        if isPrimary {
            let startOpacity = isFocused ? 0.34 : 0.24
            let endOpacity = isFocused ? 0.18 : 0.09
            return LinearGradient(
                colors: [
                    Theme.accent.opacity(startOpacity),
                    Theme.accent.opacity(endOpacity)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            colors: [
                isFocused ? Theme.accent.opacity(0.24) : Theme.panel.opacity(0.95),
                isFocused ? Theme.panel2 : Theme.panel.opacity(0.88)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var borderColor: Color {
        if isFocused { return .white }
        return isPrimary ? Theme.accent.opacity(0.75) : Theme.borderSubtle
    }
}

struct HermesShelfCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HermesShelfCardButtonBody(configuration: configuration)
    }
}

private struct HermesShelfCardButtonBody: View {
    let configuration: ButtonStyle.Configuration

    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .foregroundStyle(Theme.textPrimary)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                    .fill(Theme.shelfCardGradient)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                    .strokeBorder(
                        isFocused ? Color.white : Theme.borderSubtle,
                        lineWidth: isFocused ? 4 : 1.5
                    )
            )
            .shadow(
                color: isFocused ? Theme.accentGlow : Color.black.opacity(0.30),
                radius: isFocused ? 28 : 12,
                x: 0,
                y: isFocused ? 14 : 6
            )
            .offset(y: isFocused ? -10 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : (isFocused ? 1.03 : 1.0))
            .animation(.easeOut(duration: 0.18), value: isFocused)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
    }
}

struct HermesAskBarButtonStyle: ButtonStyle {
    let accentedBorder: Bool

    func makeBody(configuration: Configuration) -> some View {
        HermesAskBarButtonBody(configuration: configuration, accentedBorder: accentedBorder)
    }
}

private struct HermesAskBarButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let accentedBorder: Bool

    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Theme.inputBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: isFocused ? 4 : (accentedBorder ? 2.5 : 1.5))
            )
            .shadow(
                color: isFocused ? Theme.accentGlow : (accentedBorder ? Theme.accent.opacity(0.16) : .clear),
                radius: isFocused ? 20 : 10,
                x: 0,
                y: 0
            )
            .scaleEffect(configuration.isPressed ? 0.985 : (isFocused ? 1.015 : 1.0))
            .animation(.easeOut(duration: 0.16), value: isFocused)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
    }

    private var borderColor: Color {
        if isFocused { return .white }
        return accentedBorder ? Theme.accent.opacity(0.85) : Theme.borderSubtle
    }
}

struct HermesSelectableButtonStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        HermesSelectableButtonBody(configuration: configuration, isSelected: isSelected)
    }
}

private struct HermesSelectableButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let isSelected: Bool

    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .foregroundStyle(isSelected ? Theme.accentInk : Theme.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
            .background(
                RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: isFocused ? 4 : 2)
            )
            .shadow(
                color: isFocused ? Theme.accentGlow : .clear,
                radius: isFocused ? 16 : 0,
                x: 0,
                y: isFocused ? 6 : 0
            )
            .scaleEffect(configuration.isPressed ? 0.97 : (isFocused ? 1.03 : 1.0))
            .animation(.easeOut(duration: 0.16), value: isFocused)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
    }

    private var backgroundColor: Color {
        if isSelected {
            return isFocused ? Color.white : Theme.accent
        }
        return isFocused ? Theme.panel2.opacity(0.95) : Theme.panel
    }

    private var borderColor: Color {
        if isFocused { return .white }
        return isSelected ? Theme.accent : Theme.borderSubtle
    }
}
