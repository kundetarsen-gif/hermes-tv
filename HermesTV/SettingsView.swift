import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: ChatViewModel

    @State private var draftURL: String = ""
    @State private var draftToken: String = ""
    @State private var historyClearedNotice: Bool = false

    @FocusState private var focusedField: SettingsField?

    private enum SettingsField: Hashable {
        case url
        case token
        case reconnect
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    var body: some View {
        ZStack {
            Theme.background.opacity(0.97)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header

                    if let hint = viewModel.settingsHint, !hint.isEmpty {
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

                    VStack(alignment: .leading, spacing: 12) {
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

                    VStack(alignment: .leading, spacing: 12) {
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

                    Toggle("Озвучивать ответы", isOn: $viewModel.speakResponses)
                        .font(Theme.sectionTitleFont)
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                                .fill(Theme.surface)
                        )

                    HStack(spacing: 22) {
                        Button("Переподключиться") {
                            historyClearedNotice = false
                            viewModel.saveSettingsAndReconnect(url: draftURL, token: draftToken)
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
                            viewModel.closeSettings()
                        }
                        .buttonStyle(HermesButtonStyle(variant: .secondary))
                    }

                    if historyClearedNotice {
                        Text("История очищена")
                            .font(Theme.captionFont)
                            .foregroundStyle(Theme.statusConnected)
                    }

                    diagnosticsSection
                }
                .padding(.horizontal, Theme.screenHorizontalPadding)
                .padding(.vertical, Theme.screenVerticalPadding)
                .frame(maxWidth: 1200, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            draftURL = viewModel.serverURL
            draftToken = viewModel.token
            if draftToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                focusedField = .token
            } else {
                focusedField = .reconnect
            }
        }
        .onExitCommand {
            viewModel.closeSettings()
        }
    }

    private var header: some View {
        HStack {
            Text("Настройки")
                .font(Theme.headerTitleFont)
                .foregroundStyle(Theme.textPrimary)

            Spacer()

            Button("Закрыть") {
                viewModel.closeSettings()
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
}
