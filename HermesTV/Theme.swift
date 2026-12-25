import SwiftUI

enum Theme {
    // Цвета тёмной темы для 10-foot UI
    static let background = Color(red: 0.051, green: 0.067, blue: 0.090)
    static let surface = Color(red: 0.086, green: 0.106, blue: 0.133)
    static let elevatedSurface = Color(red: 0.122, green: 0.149, blue: 0.188)
    static let assistantBubble = Color(red: 0.133, green: 0.157, blue: 0.204)
    static let userBubble = Color(red: 0.094, green: 0.416, blue: 0.388)
    static let errorBubble = Color(red: 0.290, green: 0.114, blue: 0.141)
    static let errorBorder = Color(red: 0.878, green: 0.322, blue: 0.388)
    static let warningBackground = Color(red: 0.275, green: 0.204, blue: 0.063)
    static let warningBorder = Color(red: 0.898, green: 0.647, blue: 0.188)
    static let codeBackground = Color(red: 0.043, green: 0.055, blue: 0.075)

    static let accent = Color("AccentColor")
    static let accentInk = Color(red: 0.027, green: 0.090, blue: 0.082)
    static let danger = Color(red: 0.851, green: 0.220, blue: 0.282)
    static let statusConnected = Color(red: 0.247, green: 0.808, blue: 0.569)
    static let statusPending = Color(red: 0.941, green: 0.678, blue: 0.231)
    static let statusOffline = Color(red: 0.878, green: 0.322, blue: 0.388)
    static let statusIdle = Color(red: 0.529, green: 0.569, blue: 0.624)

    static let textPrimary = Color.white
    static let textSecondary = Color(white: 0.72)
    static let textMuted = Color(white: 0.55)
    static let borderSubtle = Color.white.opacity(0.14)

    // Типографика
    static let headerTitleFont = Font.system(size: 38, weight: .bold)
    static let sectionTitleFont = Font.system(size: 30, weight: .semibold)
    static let messageFont = Font.system(size: 30, weight: .regular)
    static let promptTitleFont = Font.system(size: 32, weight: .semibold)
    static let buttonFont = Font.system(size: 26, weight: .semibold)
    static let statusFont = Font.system(size: 24, weight: .medium)
    static let codeFont = Font.system(size: 26, weight: .medium, design: .monospaced)
    static let captionFont = Font.system(size: 22, weight: .regular)

    // Отступы и радиусы
    static let screenHorizontalPadding: CGFloat = 64
    static let screenVerticalPadding: CGFloat = 36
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
    }

    let variant: Variant

    func makeBody(configuration: Configuration) -> some View {
        HermesButtonBody(
            configuration: configuration,
            variant: variant
        )
    }
}

private struct HermesButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let variant: HermesButtonStyle.Variant

    @Environment(\.isFocused) private var isFocused
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(Theme.buttonFont)
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(
                RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: isFocused ? 4 : 1.5)
            )
            .shadow(
                color: isFocused ? focusShadowColor : .clear,
                radius: isFocused ? 18 : 0,
                x: 0,
                y: isFocused ? 8 : 0
            )
            .scaleEffect(scale)
            .opacity(isEnabled ? 1.0 : 0.45)
            .animation(.easeOut(duration: 0.16), value: isFocused)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
    }

    private var horizontalPadding: CGFloat {
        switch variant {
        case .quickCommand:
            return 24
        case .primary, .secondary, .danger:
            return 30
        }
    }

    private var verticalPadding: CGFloat {
        switch variant {
        case .quickCommand:
            return 16
        case .primary, .secondary, .danger:
            return 18
        }
    }

    private var scale: CGFloat {
        if configuration.isPressed {
            return 0.97
        }
        return isFocused ? 1.05 : 1.0
    }

    private var backgroundColor: Color {
        switch variant {
        case .primary:
            return isFocused ? Color.white : Theme.accent
        case .danger:
            return isFocused ? Color(red: 0.94, green: 0.31, blue: 0.37) : Theme.danger
        case .secondary:
            return isFocused ? Color.white.opacity(0.24) : Theme.elevatedSurface
        case .quickCommand:
            return isFocused ? Theme.accent : Theme.surface
        }
    }

    private var foregroundColor: Color {
        switch variant {
        case .primary:
            return Theme.accentInk
        case .danger:
            return .white
        case .secondary:
            return .white
        case .quickCommand:
            return isFocused ? Theme.accentInk : .white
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
        case .secondary, .quickCommand:
            return Theme.borderSubtle
        }
    }

    private var focusShadowColor: Color {
        switch variant {
        case .primary, .quickCommand:
            return Theme.accent.opacity(0.45)
        case .danger:
            return Theme.danger.opacity(0.45)
        case .secondary:
            return Color.black.opacity(0.55)
        }
    }
}
