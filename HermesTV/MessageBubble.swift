import SwiftUI

struct MessageBubble: View {
    let message: ChatMessage
    let maxWidth: CGFloat

    @Environment(\.isFocused) private var isFocused

    var body: some View {
        HStack {
            if message.role == .user {
                Spacer(minLength: 40)
            }

            bubbleContent
                .frame(maxWidth: maxWidth, alignment: alignment)
                .focusable(true)

            if message.role != .user {
                Spacer(minLength: 40)
            }
        }
    }

    private var bubbleContent: some View {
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
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("печатает…")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: Theme.bubbleCornerRadius, style: .continuous)
                .fill(backgroundColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.bubbleCornerRadius, style: .continuous)
                .strokeBorder(borderColor, lineWidth: isFocused ? 3.5 : 1.5)
        )
        .scaleEffect(isFocused ? 1.015 : 1.0)
        .animation(.easeOut(duration: 0.14), value: isFocused)
    }

    private var alignment: Alignment {
        message.role == .user ? .trailing : .leading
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
        if isFocused {
            return .white.opacity(0.85)
        }
        switch message.role {
        case .user:
            return Theme.accent.opacity(0.45)
        case .assistant:
            return Theme.borderSubtle
        case .error:
            return Theme.errorBorder.opacity(0.85)
        }
    }
}
