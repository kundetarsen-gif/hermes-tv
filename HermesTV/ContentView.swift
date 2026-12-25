import SwiftUI

struct ContentView: View {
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

    var body: some View {
        ZStack {
            Theme.background
                .ignoresSafeArea()

            VStack(spacing: 18) {
                headerBar
                agentStatusBar
                messagesFeed
                quickCommandsRow
                if viewModel.pendingClarifyPromptId != nil {
                    clarifyBanner
                }
                inputBar
            }
            .padding(.horizontal, Theme.screenHorizontalPadding)
            .padding(.vertical, Theme.screenVerticalPadding)
            .disabled(isModalPresented)

            if let card = viewModel.activePrompt {
                PromptCardView(
                    card: card,
                    isSubmitting: viewModel.isSubmittingPrompt,
                    onSelectOption: { option in
                        viewModel.selectPromptOption(option)
                    },
                    onCustomAnswer: {
                        viewModel.beginClarifyCustomAnswer()
                    }
                )
                .transition(.opacity)
                .zIndex(10)
            }

            if viewModel.isSettingsPresented {
                SettingsView(viewModel: viewModel)
                    .transition(.opacity)
                    .zIndex(20)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: viewModel.activePrompt != nil)
        .animation(.easeInOut(duration: 0.2), value: viewModel.isSettingsPresented)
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
    }

    // MARK: - Шапка и статус агента

    private var headerBar: some View {
        HStack(spacing: 24) {
            Text("Hermes TV")
                .font(Theme.headerTitleFont)
                .foregroundStyle(Theme.textPrimary)

            Spacer()

            HStack(spacing: 12) {
                Circle()
                    .fill(Theme.statusColor(for: viewModel.connectionState))
                    .frame(width: 14, height: 14)

                Text(viewModel.connectionState.displayTitle)
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Theme.borderSubtle, lineWidth: 1)
            )

            Button {
                viewModel.openSettings()
            } label: {
                Label("Настройки", systemImage: "gearshape.fill")
            }
            .buttonStyle(HermesButtonStyle(variant: .secondary))
        }
    }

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
                    .controlSize(.small)
                Text("Hermes думает…")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.accent)
            } else if viewModel.isAgentTyping {
                ProgressView()
                    .controlSize(.small)
                Text("Hermes печатает…")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.accent)
            } else if viewModel.avatarState == .speaking {
                Image(systemName: "waveform")
                    .foregroundStyle(Theme.statusConnected)
                Text("Hermes говорит")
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
                        .padding(.top, 120)
                    } else {
                        LazyVStack(spacing: 18) {
                            ForEach(viewModel.messages) { message in
                                MessageBubble(
                                    message: message,
                                    maxWidth: geo.size.width * 0.75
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
        HStack(spacing: 18) {
            ForEach(AppConfig.quickCommands) { command in
                Button {
                    viewModel.triggerQuickCommand(command)
                } label: {
                    Text(command.title)
                        .frame(maxWidth: .infinity)
                        .lineLimit(1)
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
        HStack(spacing: 20) {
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
                .padding(.horizontal, 26)
                .padding(.vertical, 18)
                .background(
                    RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                        .fill(Theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                        .strokeBorder(
                            focusedField == .input ? Theme.accent : Theme.borderSubtle,
                            lineWidth: focusedField == .input ? 3.5 : 1.5
                        )
                )

            Button("Отправить") {
                viewModel.sendCurrentInput()
            }
            .buttonStyle(HermesButtonStyle(variant: .primary))
            .disabled(isSendDisabled)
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
