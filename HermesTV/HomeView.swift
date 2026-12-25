import SwiftUI

struct HomeView: View {
    @ObservedObject var viewModel: ChatViewModel
    @FocusState private var focusedItem: HomeFocusTarget?

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private var isModalPresented: Bool {
        viewModel.activePrompt != nil || viewModel.isSettingsPresented
    }

    var body: some View {
        VStack(spacing: 24) {
            TopBar(
                connectionState: viewModel.connectionState,
                showBackButton: false,
                onOpenSettings: {
                    viewModel.openSettings()
                }
            )

            statusStrip

            GeometryReader { geo in
                let gap: CGFloat = 34
                let leftWidth = max(480, (geo.size.width - gap) * 0.46)
                let rightWidth = max(520, geo.size.width - gap - leftWidth)

                HStack(spacing: gap) {
                    actionsColumn
                        .frame(width: leftWidth)

                    lastAnswerCard
                        .frame(width: rightWidth)
                }
            }

            bottomAskBar
        }
        .padding(.horizontal, Theme.screenHorizontalPadding)
        .padding(.vertical, Theme.screenVerticalPadding)
        .onAppear {
            restoreFocus()
        }
        .onChange(of: viewModel.homeFocusToken) { _, _ in
            restoreFocus()
        }
        .onChange(of: viewModel.isSettingsPresented) { oldValue, newValue in
            if oldValue && !newValue && viewModel.activePrompt == nil {
                restoreFocus()
            }
        }
        .onChange(of: viewModel.activePrompt?.id) { oldValue, newValue in
            if oldValue != nil && newValue == nil && !viewModel.isSettingsPresented {
                restoreFocus()
            }
        }
    }

    @ViewBuilder
    private var statusStrip: some View {
        if let notice = viewModel.noticeText, !notice.isEmpty {
            HStack(spacing: 12) {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(Theme.warningBorder)
                Text(notice)
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.warningBorder)
                Spacer()
            }
        } else if viewModel.isSpeaking {
            HStack(spacing: 12) {
                Image(systemName: "waveform")
                    .foregroundStyle(Theme.statusConnected)
                Text("Hermes говорит…")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.statusConnected)
                Spacer()
            }
        }
    }

    private var actionsColumn: some View {
        VStack(spacing: 20) {
            Button {
                viewModel.openChat(fromHome: .ask)
            } label: {
                HStack(spacing: 24) {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 42, weight: .semibold))
                        .foregroundStyle(Theme.accent)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Спросить Hermes")
                            .font(Theme.cardTitleFont)
                            .foregroundStyle(Theme.textPrimary)

                        Text("нажмите и говорите")
                            .font(Theme.captionFont)
                            .foregroundStyle(Theme.textSecondary)
                    }

                    Spacer()
                }
                .padding(.horizontal, 30)
                .padding(.vertical, 26)
            }
            .buttonStyle(HermesTileButtonStyle(isPrimary: true))
            .focused($focusedItem, equals: .ask)
            .frame(height: 170)

            HStack(spacing: 20) {
                gridTile(command: AppConfig.downloadingCommand, target: .downloading)
                gridTile(command: AppConfig.findMovieCommand, target: .findMovie)
            }

            HStack(spacing: 20) {
                gridTile(command: AppConfig.shelfCommand, target: .shelf)
                gridTile(command: AppConfig.serverStatusCommand, target: .serverStatus)
            }
        }
    }

    private func gridTile(command: QuickCommand, target: HomeFocusTarget) -> some View {
        Button {
            viewModel.openChatWithCommand(command, fromHome: target)
        } label: {
            VStack(alignment: .leading, spacing: 18) {
                Image(systemName: command.iconName)
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)

                Spacer(minLength: 0)

                Text(command.cardTitle)
                    .font(Theme.sectionTitleFont)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .padding(26)
        }
        .buttonStyle(HermesTileButtonStyle(isPrimary: false))
        .focused($focusedItem, equals: target)
    }

    private var lastAnswerCard: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 14) {
                HermesLogoMark(size: 40)

                Text("ПОСЛЕДНИЙ ОТВЕТ")
                    .font(Theme.captionFont.weight(.bold))
                    .foregroundStyle(Theme.accent)
                    .tracking(1.4)

                Spacer()

                if viewModel.isSpeaking {
                    Image(systemName: "waveform")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(Theme.statusConnected)
                }
            }

            if let message = viewModel.lastAssistantMessage {
                let sections = SpeechTextBuilder.homeCardSections(from: message.text)

                Text(sections.headline)
                    .font(Theme.answerHeadlineFont)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(4)
                    .multilineTextAlignment(.leading)

                if let remainder = sections.remainder {
                    Text(remainder)
                        .font(Theme.messageFont)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(5)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 0)

                HStack(spacing: 16) {
                    Button {
                        viewModel.repeatLastAssistantResponse()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "speaker.wave.2.fill")
                            Text("Повторить")
                        }
                    }
                    .buttonStyle(HermesButtonStyle(variant: .ghost))
                    .focused($focusedItem, equals: .repeatSpeech)

                    Button {
                        viewModel.openChat(fromHome: .openDialog)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "text.bubble.fill")
                            Text("Открыть диалог")
                        }
                    }
                    .buttonStyle(HermesButtonStyle(variant: .ghost))
                    .focused($focusedItem, equals: .openDialog)

                    Spacer()

                    Text(Self.timeFormatter.string(from: message.date))
                        .font(Theme.metaFont)
                        .foregroundStyle(Theme.textMuted)
                }
            } else {
                Spacer(minLength: 0)

                Text("Спросите Hermes — ответ появится здесь")
                    .font(Theme.answerHeadlineFont)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)

                Text("Выберите действие слева или нажмите на строку внизу, чтобы открыть диалог.")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.textMuted)

                Spacer(minLength: 0)

                HStack {
                    Button {
                        viewModel.openChat(fromHome: .openDialog)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "text.bubble.fill")
                            Text("Открыть диалог")
                        }
                    }
                    .buttonStyle(HermesButtonStyle(variant: .ghost))
                    .focused($focusedItem, equals: .openDialog)

                    Spacer()
                }
            }
        }
        .padding(34)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(Theme.answerCardGradient)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .strokeBorder(Theme.accent.opacity(0.45), lineWidth: 1.5)
        )
    }

    private var bottomAskBar: some View {
        Button {
            viewModel.openChat(fromHome: .bottomBar)
        } label: {
            HStack(spacing: 18) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Theme.accent)

                Text("Спросите Hermes или выберите действие с пульта…")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.textSecondary)

                Spacer()

                Image(systemName: "arrow.right")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Theme.accentInk)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(Theme.accent))
            }
            .padding(.leading, 26)
            .padding(.trailing, 14)
            .padding(.vertical, 12)
        }
        .buttonStyle(HermesAskBarButtonStyle(accentedBorder: false))
        .focused($focusedItem, equals: .bottomBar)
    }

    private func restoreFocus() {
        guard !isModalPresented else { return }
        let target = viewModel.lastHomeFocus
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !isModalPresented else { return }
            focusedItem = target
        }
    }
}
