import SwiftUI

struct MessageBubble: View {
    let message: ChatMessage
    let maxWidth: CGFloat
    var isSpoken: Bool = false
    var showRepeatButton: Bool = false
    var onRepeat: (() -> Void)?

    @Environment(\.isFocused) private var isFocused

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            if message.role == .user {
                Spacer(minLength: 60)
                userContent
                    .frame(maxWidth: maxWidth, alignment: .trailing)
            } else if message.role == .assistant {
                HermesLogoMark(size: 44)
                    .padding(.top, 4)

                VStack(alignment: .leading, spacing: 8) {
                    MessageBubbleCard(
                        message: message,
                        isFocusedOverride: false
                    )
                    .frame(maxWidth: maxWidth, alignment: .leading)

                    if message.isFinal {
                        assistantMetaRow
                    }
                }
                Spacer(minLength: 40)
            } else {
                MessageBubbleCard(
                    message: message,
                    isFocusedOverride: isFocused
                )
                .frame(maxWidth: maxWidth, alignment: .leading)
                Spacer(minLength: 40)
            }
        }
    }

    private var userContent: some View {
        MessageBubbleCard(
            message: message,
            isFocusedOverride: isFocused
        )
    }

    private var assistantMetaRow: some View {
        HStack(spacing: 16) {
            Text(metaText)
                .font(Theme.metaFont)
                .foregroundStyle(Theme.textMuted)

            if showRepeatButton, let onRepeat {
                Button {
                    onRepeat()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "speaker.wave.2.fill")
                        Text("Повторить")
                    }
                }
                .buttonStyle(HermesButtonStyle(variant: .ghost))
            }
        }
        .padding(.leading, 6)
    }

    private var metaText: String {
        let timeString = Self.timeFormatter.string(from: message.date)
        if isSpoken {
            return "Hermes · \(timeString) · озвучено"
        }
        return "Hermes · \(timeString)"
    }
}

private struct MessageBubbleCard: View {
    let message: ChatMessage
    let isFocusedOverride: Bool

    @Environment(\.isFocused) private var isFocused

    private var effectiveFocused: Bool {
        isFocused || isFocusedOverride
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if message.role == .error {
                Label("Ошибка", systemImage: "exclamationmark.triangle.fill")
                    .font(Theme.captionFont.weight(.semibold))
                    .foregroundStyle(Theme.errorBorder)
            }

            Text(message.text)
                .font(Theme.messageFont)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            if message.role == .assistant && !message.isFinal {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("печатает…")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 20)
        .background(
            bubbleShape
                .fill(backgroundColor)
        )
        .overlay(
            bubbleShape
                .strokeBorder(borderColor, lineWidth: effectiveFocused ? 3.5 : 1.5)
        )
        .scaleEffect(effectiveFocused ? 1.015 : 1.0)
        .animation(.easeOut(duration: 0.14), value: effectiveFocused)
        .focusable(true)
    }

    private var bubbleShape: UnevenRoundedRectangle {
        switch message.role {
        case .user:
            return UnevenRoundedRectangle(
                cornerRadii: .init(
                    topLeading: 26,
                    bottomLeading: 26,
                    bottomTrailing: 8,
                    topTrailing: 26
                ),
                style: .continuous
            )
        case .assistant, .error:
            return UnevenRoundedRectangle(
                cornerRadii: .init(
                    topLeading: 26,
                    bottomLeading: 8,
                    bottomTrailing: 26,
                    topTrailing: 26
                ),
                style: .continuous
            )
        }
    }

    private var backgroundColor: Color {
        switch message.role {
        case .user:
            return Theme.userBubble
        case .assistant:
            return Theme.assistantBubble
        case .error:
            return Theme.errorBubble
        }
    }

    private var borderColor: Color {
        if effectiveFocused {
            return .white.opacity(0.90)
        }
        switch message.role {
        case .user:
            return Theme.accent.opacity(0.50)
        case .assistant:
            return Theme.borderSubtle
        case .error:
            return Theme.errorBorder.opacity(0.85)
        }
    }
}
