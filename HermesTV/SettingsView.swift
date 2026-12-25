import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: ChatViewModel

    @State private var draftURL: String = ""
    @State private var draftToken: String = ""
    @State private var draftTTSURL: String = ""
    @State private var draftTTSVoice: TTSVoice = AppConfig.defaultTTSVoice
    @State private var draftInterfaceMode: InterfaceMode = AppConfig.defaultInterfaceMode
    @State private var historyClearedNotice: Bool = false

    @FocusState private var focusedField: SettingsField?

    private enum SettingsField: Hashable {
        case url
        case token
        case ttsURL
        case reconnect
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    var body: some View {
        ZStack {
            Theme.backgroundGradient
                .opacity(0.98)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    header

                    if let hint = viewModel.settingsHint, !hint.isEmpty {
                        hintBanner(hint)
                    }

                    interfaceSection

                    ttsSection

                    connectionSection

                    actionsRow

                    if historyClearedNotice {
                        Text("История очищена")
                            .font(Theme.captionFont)
                            .foregroundStyle(Theme.statusConnected)
                    }

                    diagnosticsSection
                }
                .padding(.horizontal, Theme.screenHorizontalPadding)
                .padding(.vertical, Theme.screenVerticalPadding)
                .frame(maxWidth: 1280, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            draftURL = viewModel.serverURL
            draftToken = viewModel.token
            draftTTSURL = viewModel.ttsURL
            draftTTSVoice = viewModel.ttsVoice
            draftInterfaceMode = viewModel.interfaceMode

            if draftToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                focusedField = .token
            } else {
                focusedField = .reconnect
            }
        }
        .onExitCommand {
            saveAndClose()
        }
    }

    private var header: some View {
        HStack {
            Text("Настройки")
                .font(Theme.headerTitleFont)
                .foregroundStyle(Theme.textPrimary)

            Spacer()

            Button("Закрыть") {
                saveAndClose()
            }
            .buttonStyle(HermesButtonStyle(variant: .secondary))
        }
    }

    private func hintBanner(_ hint: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.warningBorder)
            Text(hint)
                .font(Theme.statusFont)
                .foregroundStyle(Theme.textPrimary)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.warningBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.warningBorder, lineWidth: 2)
        )
    }

    private var interfaceSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Интерфейс")
                .font(Theme.sectionTitleFont)
                .foregroundStyle(Theme.textPrimary)

            HStack(spacing: 18) {
                ForEach(InterfaceMode.allCases) { mode in
                    Button {
                        draftInterfaceMode = mode
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 10) {
                                Image(systemName: draftInterfaceMode == mode ? "checkmark.circle.fill" : "circle")
                                Text(mode.displayTitle)
                                    .font(Theme.buttonFont)
                            }
                            Text(mode.subtitle)
                                .font(Theme.captionFont)
                                .opacity(0.85)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    .buttonStyle(HermesSelectableButtonStyle(isSelected: draftInterfaceMode == mode))
                }
            }
        }
    }

    private var ttsSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Озвучка")
                .font(Theme.sectionTitleFont)
                .foregroundStyle(Theme.textPrimary)

            Toggle("Озвучивать ответы", isOn: $viewModel.speakResponses)
                .font(Theme.buttonFont)
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .background(
                    RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                        .fill(Theme.surface)
                )

            VStack(alignment: .leading, spacing: 10) {
                Text("Сервер озвучки")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.textSecondary)

                TextField(AppConfig.defaultTTSURL, text: $draftTTSURL)
                    .textFieldStyle(.plain)
                    .font(Theme.codeFont)
                    .foregroundStyle(Theme.textPrimary)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 18)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                            .fill(Theme.elevatedSurface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                            .strokeBorder(
                                focusedField == .ttsURL ? Theme.accent : Theme.borderSubtle,
                                lineWidth: focusedField == .ttsURL ? 3.5 : 1.5
                            )
                    )
                    .focused($focusedField, equals: .ttsURL)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Голос")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.textSecondary)

                HStack(spacing: 18) {
                    ForEach(TTSVoice.allCases) { voice in
                        Button {
                            draftTTSVoice = voice
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: draftTTSVoice == voice ? "checkmark.circle.fill" : "circle")
                                Text(voice.displayTitle)
                                    .font(Theme.buttonFont)
                            }
                        }
                        .buttonStyle(HermesSelectableButtonStyle(isSelected: draftTTSVoice == voice))
                    }
                }
            }
        }
    }

    private var connectionSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Подключение")
                .font(Theme.sectionTitleFont)
                .foregroundStyle(Theme.textPrimary)

            VStack(alignment: .leading, spacing: 10) {
                Text("Адрес сервера")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.textSecondary)

                TextField(AppConfig.defaultServerURL, text: $draftURL)
                    .textFieldStyle(.plain)
                    .font(Theme.messageFont)
                    .foregroundStyle(Theme.textPrimary)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 18)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                            .fill(Theme.elevatedSurface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                            .strokeBorder(
                                focusedField == .url ? Theme.accent : Theme.borderSubtle,
                                lineWidth: focusedField == .url ? 3.5 : 1.5
                            )
                    )
                    .focused($focusedField, equals: .url)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Токен")
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.textSecondary)

                TextField("Вставьте 64-символьный токен", text: $draftToken)
                    .textFieldStyle(.plain)
                    .font(Theme.codeFont)
                    .foregroundStyle(Theme.textPrimary)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 18)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                            .fill(Theme.elevatedSurface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                            .strokeBorder(
                                focusedField == .token ? Theme.accent : Theme.borderSubtle,
                                lineWidth: focusedField == .token ? 3.5 : 1.5
                            )
                    )
                    .focused($focusedField, equals: .token)
            }
        }
    }

    private var actionsRow: some View {
        HStack(spacing: 22) {
            Button("Переподключиться") {
                historyClearedNotice = false
                viewModel.applySettings(
                    serverURL: draftURL,
                    token: draftToken,
                    ttsURL: draftTTSURL,
                    ttsVoice: draftTTSVoice,
                    interfaceMode: draftInterfaceMode,
                    reconnect: true
                )
            }
            .buttonStyle(HermesButtonStyle(variant: .primary))
            .focused($focusedField, equals: .reconnect)

            Button("Очистить историю") {
                viewModel.clearHistory()
                historyClearedNotice = true
            }
            .buttonStyle(HermesButtonStyle(variant: .danger))

            Spacer()

            Button("Закрыть") {
                saveAndClose()
            }
            .buttonStyle(HermesButtonStyle(variant: .secondary))
        }
    }

    private var diagnosticsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Диагностика")
                .font(Theme.sectionTitleFont)
                .foregroundStyle(Theme.textPrimary)

            diagnosticRow(label: "Адрес", value: viewModel.serverURL)
            diagnosticRow(label: "Статус", value: viewModel.connectionState.displayTitle)
            diagnosticRow(label: "Сессия", value: viewModel.readyInfo?.session ?? "—")
            diagnosticRow(
                label: "Версия протокола",
                value: viewModel.readyInfo.map { String($0.version) } ?? "—"
            )
            diagnosticRow(
                label: "Последний ответ сервера",
                value: viewModel.lastPongDate.map { Self.timeFormatter.string(from: $0) } ?? "—"
            )
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                .strokeBorder(Theme.borderSubtle, lineWidth: 1.5)
        )
    }

    private func diagnosticRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 20) {
            Text(label)
                .font(Theme.statusFont)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 300, alignment: .leading)

            Text(value)
                .font(Theme.codeFont)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
        }
    }

    private func saveAndClose() {
        viewModel.applySettings(
            serverURL: draftURL,
            token: draftToken,
            ttsURL: draftTTSURL,
            ttsVoice: draftTTSVoice,
            interfaceMode: draftInterfaceMode,
            reconnect: false
        )
    }
}
