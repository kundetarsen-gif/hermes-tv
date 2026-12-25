import SwiftUI

struct ShelfView: View {
    @ObservedObject var viewModel: ChatViewModel
    @FocusState private var focusedItem: ShelfFocusTarget?

    private struct ShelfCardItem: Identifiable {
        let command: QuickCommand
        let target: ShelfFocusTarget
        var id: String { command.id }
    }

    private var isModalPresented: Bool {
        viewModel.activePrompt != nil || viewModel.isSettingsPresented
    }

    private var shelfCommands: [ShelfCardItem] {
        [
            ShelfCardItem(command: AppConfig.findMovieCommand, target: .findMovie)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            TopBar(
                connectionState: viewModel.connectionState,
                showBackButton: false,
                onOpenSettings: {
                    viewModel.openSettings()
                }
            )

            statusStrip

            VStack(alignment: .leading, spacing: 10) {
                Text("Что смотрим сегодня?")
                    .font(Theme.heroTitleFont)
                    .foregroundStyle(Theme.textPrimary)

                Text("Hermes уже на связи — выберите сценарий или спросите своими словами.")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.top, 6)

            GeometryReader { geo in
                let cardHeight = min(330, max(230, geo.size.height * 0.62))

                VStack {
                    Spacer(minLength: 0)

                    HStack(spacing: 24) {
                        Button {
                            viewModel.openChat(fromShelf: .askBar)
                        } label: {
                            VStack(alignment: .leading, spacing: 18) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                                        .fill(Theme.accent.opacity(0.14))
                                    Image(systemName: "mic.fill")
                                        .font(.system(size: 38, weight: .semibold))
                                        .foregroundStyle(Theme.accent)
                                }
                                .frame(width: 78, height: 78)

                                Spacer(minLength: 0)

                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Спросить Hermes")
                                        .font(Theme.cardTitleFont)
                                        .foregroundStyle(Theme.textPrimary)
                                        .lineLimit(2)

                                    Text("Любая фраза голосом: погода, фильмы, сервер")
                                        .font(Theme.captionFont)
                                        .foregroundStyle(Theme.textSecondary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                }
                            }
                            .padding(28)
                        }
                        .buttonStyle(HermesShelfCardButtonStyle())
                        .focused($focusedItem, equals: .askBar)
                        .frame(height: cardHeight)
                        .frame(maxWidth: .infinity)

                        ForEach(shelfCommands) { item in
                            shelfCard(command: item.command, target: item.target)
                                .frame(height: cardHeight)
                                .frame(maxWidth: .infinity)
                        }
                    }

                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            recentAnswerBar
        }
        .padding(.horizontal, Theme.screenHorizontalPadding)
        .padding(.vertical, Theme.screenVerticalPadding)
        .onAppear {
            restoreFocus()
        }
        .onChange(of: viewModel.shelfFocusToken) { _, _ in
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

    private func shelfCard(command: QuickCommand, target: ShelfFocusTarget) -> some View {
        Button {
            viewModel.openChatWithCommand(command, fromShelf: target)
        } label: {
            VStack(alignment: .leading, spacing: 18) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Theme.accent.opacity(0.14))
                    Image(systemName: command.shelfIconName)
                        .font(.system(size: 38, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }
                .frame(width: 78, height: 78)

                Spacer(minLength: 0)

                VStack(alignment: .leading, spacing: 8) {
                    Text(command.cardTitle)
                        .font(Theme.cardTitleFont)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)

                    Text(command.subtitle)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(28)
        }
        .buttonStyle(HermesShelfCardButtonStyle())
        .focused($focusedItem, equals: target)
    }

    private var recentAnswerBar: some View {
        HStack(spacing: 18) {
            Button {
                viewModel.openChat(fromShelf: .recentAnswer)
            } label: {
                HStack(spacing: 14) {
                    Text("Последний ответ:")
                        .font(Theme.statusFont.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)

                    if let last = viewModel.lastAssistantMessage {
                        Text(SpeechTextBuilder.singleLinePreview(from: last.text, maxLength: 110))
                            .font(Theme.statusFont)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    } else {
                        Text("пока нет ответов")
                            .font(Theme.statusFont)
                            .foregroundStyle(Theme.textMuted)
                            .lineLimit(1)
                    }

                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
            }
            .buttonStyle(HermesAskBarButtonStyle(accentedBorder: false))
            .focused($focusedItem, equals: .recentAnswer)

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
            .disabled(viewModel.lastAssistantMessage == nil)
        }
    }

    private func restoreFocus() {
        guard !isModalPresented else { return }
        let target = viewModel.lastShelfFocus
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !isModalPresented else { return }
            focusedItem = target
        }
    }
}
