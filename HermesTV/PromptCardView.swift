import SwiftUI

struct PromptCardView: View {
    let card: PromptCard
    let isSubmitting: Bool
    let onSelectOption: (PromptOption) -> Void
    let onCustomAnswer: () -> Void

    @FocusState private var focusedActionId: String?

    private let customAnswerId = "__custom_answer__"

    var body: some View {
        GeometryReader { geo in
            let cardWidth = min(1000, max(560, geo.size.width - 120))

            ZStack {
                Color.black.opacity(0.78)
                    .ignoresSafeArea()

                VStack(alignment: .leading, spacing: 26) {
                    headerRow

                    Text(card.text)
                        .font(Theme.promptTitleFont)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let command = card.command {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Команда")
                                .font(Theme.captionFont.weight(.semibold))
                                .foregroundStyle(Theme.textSecondary)

                            Text(command)
                                .font(Theme.codeFont)
                                .foregroundStyle(Theme.accent)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(20)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(Theme.codeBackground)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(Theme.borderSubtle, lineWidth: 1.5)
                                )
                        }
                    }

                    if let description = card.description {
                        Text(description)
                            .font(Theme.statusFont)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if isSubmitting {
                        HStack(spacing: 14) {
                            ProgressView()
                            Text("Отправка ответа…")
                                .font(Theme.statusFont)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        .padding(.top, 4)
                    }

                    buttonsGrid
                }
                .padding(44)
                .frame(width: cardWidth, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                        .fill(Theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                        .strokeBorder(Theme.accent.opacity(0.5), lineWidth: 2)
                )
                .shadow(color: .black.opacity(0.65), radius: 36, x: 0, y: 18)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            focusFirstButton()
        }
        .onChange(of: card.id) { _, _ in
            focusFirstButton()
        }
    }

    private var headerRow: some View {
        HStack {
            Text(card.kind.title)
                .font(Theme.captionFont.weight(.semibold))
                .foregroundStyle(Theme.accentInk)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .fill(Theme.accent)
                )

            Spacer()

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remaining = card.remainingSeconds(at: context.date)
                Text("Осталось: \(remaining) с")
                    .font(Theme.statusFont)
                    .foregroundStyle(remaining <= 15 ? Theme.errorBorder : Theme.textSecondary)
                    .monospacedDigit()
            }
        }
    }

    private var shouldAppendCustomAnswerButton: Bool {
        card.kind == .clarify && !card.options.contains { $0.id.lowercased() == "other" }
    }

    private var buttonsGrid: some View {
        VStack(alignment: .leading, spacing: 16) {
            if card.options.count <= 4 && !shouldAppendCustomAnswerButton {
                HStack(spacing: 18) {
                    ForEach(card.options) { option in
                        optionButton(for: option)
                    }
                }
            } else {
                ForEach(card.options) { option in
                    optionButton(for: option)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if shouldAppendCustomAnswerButton {
                    Button {
                        onCustomAnswer()
                    } label: {
                        Text("Свой ответ")
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .buttonStyle(HermesButtonStyle(variant: .secondary))
                    .focused($focusedActionId, equals: customAnswerId)
                    .disabled(isSubmitting)
                }
            }
        }
    }

    private func optionButton(for option: PromptOption) -> some View {
        Button {
            onSelectOption(option)
        } label: {
            Text(optionDisplayLabel(for: option))
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .buttonStyle(HermesButtonStyle(variant: buttonVariant(for: option.style)))
        .focused($focusedActionId, equals: option.id)
        .disabled(isSubmitting)
    }

    private func optionDisplayLabel(for option: PromptOption) -> String {
        if option.id.lowercased() == "other" {
            return "Свой ответ"
        }
        return option.label
            .replacingOccurrences(of: " (Recommended)", with: "")
            .replacingOccurrences(of: " (рекомендуется)", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func buttonVariant(for style: PromptOptionStyle) -> HermesButtonStyle.Variant {
        switch style {
        case .primary:
            return .primary
        case .danger:
            return .danger
        case .normal:
            return .secondary
        }
    }

    private func focusFirstButton() {
        if let first = card.options.first {
            focusedActionId = first.id
        } else if shouldAppendCustomAnswerButton {
            focusedActionId = customAnswerId
        }
    }
}
