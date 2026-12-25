import SwiftUI

struct ChatView: View {
    @ObservedObject var viewModel: ChatViewModel
    @FocusState private var focusedField: FocusTarget?

    private enum FocusTarget: Hashable {
        case input
    }

    private var isModalPresented: Bool {
        viewModel.activePrompt != nil || viewModel.isSettingsPresented
    }

    private var isSendDisabled: Bool {
        viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var inputHint: String {
        viewModel.pendingClarifyPromptId != nil ? "Введите свой ответ…" : "Спросите Hermes…"
    }

    private var lastAssistantId: String? {
        viewModel.lastAssistantMessage?.id
    }

    var body: some View {
        VStack(spacing: 18) {
            TopBar(
                connectionState: viewModel.connectionState,
                showBackButton: viewModel.interfaceMode != .dialog,
                onBack: {
                    viewModel.closeChatToRoot()
                },
                onOpenSettings: {
                    viewModel.openSettings()
                }
            )

            agentStatusBar

            messagesFeed

            VStack(spacing: 14) {
                quickCommandsRow

                if viewModel.pendingClarifyPromptId != nil {
                    clarifyBanner
                }

                inputBar

                HStack {
                    Spacer()
                    Text("удерживайте кнопку Siri на пульте — русская диктовка")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.textMuted)
                }
            }
        }
        .padding(.horizontal, Theme.screenHorizontalPadding)
        .padding(.vertical, Theme.screenVerticalPadding)
        .onChange(of: viewModel.focusRequestToken) { _, _ in
            scheduleInputFocus()
        }
        .onChange(of: viewModel.activePrompt?.id) { oldValue, newValue in
            if oldValue != nil && newValue == nil {
                scheduleInputFocus()
            }
        }
        .onChange(of: viewModel.isSettingsPresented) { oldValue, newValue in
            if oldValue && !newValue {
                scheduleInputFocus()
            }
        }
        .onAppear {
            scheduleInputFocus()
        }
        .onExitCommand {
            if !isModalPresented && viewModel.interfaceMode != .dialog {
                viewModel.closeChatToRoot()
            }
        }
    }

    // MARK: - Статус агента

    private var agentStatusBar: some View {
        HStack(spacing: 12) {
            if let notice = viewModel.noticeText, !notice.isEmpty {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(Theme.warningBorder)
                Text(notice)
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.warningBorder)
            } else if viewModel.avatarState == .thinking {
                ProgressView()
                Text("Hermes думает…")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.accent)
            } else if viewModel.isAgentTyping {
                ProgressView()
                Text("Hermes печатает…")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.accent)
            } else if viewModel.avatarState == .speaking || viewModel.isSpeaking {
                Image(systemName: "waveform")
                    .foregroundStyle(Theme.statusConnected)
                Text("Hermes говорит…")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.statusConnected)
            } else if viewModel.connectionState == .connected {
                Text("на связи")
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.textMuted)
            }

            Spacer()
        }
        .frame(minHeight: 36)
    }

    // MARK: - Лента сообщений

    private var messagesFeed: some View {
        GeometryReader { geo in
            ScrollViewReader { proxy in
                ScrollView {
                    if viewModel.messages.isEmpty {
                        VStack(spacing: 16) {
                            Text("Диалог пока пуст")
                                .font(Theme.sectionTitleFont)
                                .foregroundStyle(Theme.textSecondary)

                            Text("Выберите быструю команду ниже или продиктуйте вопрос с пульта.")
                                .font(Theme.statusFont)
                                .foregroundStyle(Theme.textMuted)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 110)
                    } else {
                        LazyVStack(spacing: 20) {
                            ForEach(viewModel.messages) { message in
                                MessageBubble(
                                    message: message,
                                    maxWidth: geo.size.width * 0.72,
                                    isSpoken: viewModel.wasSpoken(message.id),
                                    showRepeatButton: message.id == lastAssistantId && message.isFinal,
                                    onRepeat: {
                                        viewModel.repeatLastAssistantResponse()
                                    }
                                )
                                .id(message.id)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 12)
                    }
                }
                .onAppear {
                    scrollToBottom(proxy: proxy, animated: false)
                }
                .onChange(of: viewModel.messages.count) { _, _ in
                    scrollToBottom(proxy: proxy, animated: true)
                }
                .onChange(of: viewModel.messages.last?.text) { _, _ in
                    scrollToBottom(proxy: proxy, animated: true)
                }
            }
        }
    }

    // MARK: - Быстрые команды и ввод

    private var quickCommandsRow: some View {
        HStack(spacing: 16) {
            ForEach(AppConfig.quickCommands) { command in
                Button {
                    viewModel.triggerQuickCommand(command)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: command.iconName)
                        Text(command.title)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(HermesButtonStyle(variant: .quickCommand))
            }
        }
    }

    private var clarifyBanner: some View {
        HStack(spacing: 18) {
            Image(systemName: "text.bubble.fill")
                .foregroundStyle(Theme.accent)

            VStack(alignment: .leading, spacing: 2) {
                Text("Свой ответ на вопрос")
                    .font(Theme.captionFont.weight(.semibold))
                    .foregroundStyle(Theme.accent)

                if let question = viewModel.pendingClarifyQuestion, !question.isEmpty {
                    Text(question)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Button("Отмена") {
                viewModel.cancelClarifyCustomAnswer()
            }
            .buttonStyle(HermesButtonStyle(variant: .secondary))
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.accent.opacity(0.6), lineWidth: 2)
        )
    }

    private var inputBar: some View {
        HStack(spacing: 18) {
            HStack(spacing: 16) {
                TextField(inputHint, text: $viewModel.inputText)
                    .textFieldStyle(.plain)
                    .font(Theme.messageFont)
                    .foregroundStyle(Theme.textPrimary)
                    .submitLabel(.send)
                    .focused($focusedField, equals: .input)
                    .onSubmit {
                        viewModel.sendCurrentInput()
                    }
                    .onChange(of: viewModel.inputText) { _, newValue in
                        if !newValue.isEmpty {
                            viewModel.notifyUserTyping()
                        }
                    }

                Button {
                    viewModel.sendCurrentInput()
                } label: {
                    Image(systemName: "arrow.right")
                        .accessibilityLabel("Отправить")
                }
                .buttonStyle(HermesButtonStyle(variant: .iconCircle))
                .disabled(isSendDisabled)
            }
            .padding(.leading, 26)
            .padding(.trailing, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Theme.inputBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(
                        focusedField == .input ? Color.white : Theme.accent,
                        lineWidth: focusedField == .input ? 3.5 : 2.5
                    )
            )
            .shadow(
                color: Theme.accent.opacity(focusedField == .input ? 0.30 : 0.14),
                radius: focusedField == .input ? 18 : 10,
                x: 0,
                y: 0
            )
        }
    }

    private func scrollToBottom(proxy: ScrollViewProxy, animated: Bool) {
        guard let lastId = viewModel.messages.last?.id else { return }
        if animated {
            withAnimation(.easeOut(duration: 0.22)) {
                proxy.scrollTo(lastId, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(lastId, anchor: .bottom)
        }
    }

    private func scheduleInputFocus() {
        guard !isModalPresented else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !isModalPresented else { return }
            focusedField = .input
        }
    }
}
