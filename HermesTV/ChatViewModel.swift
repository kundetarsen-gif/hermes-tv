import Combine
import Foundation
import SwiftUI

@MainActor
final class ChatViewModel: ObservableObject {
    @Published private(set) var messages: [ChatMessage] = []
    @Published var inputText: String = ""
    @Published private(set) var connectionState: ConnectionState = .idle
    @Published private(set) var avatarState: AvatarState = .idle
    @Published private(set) var isAgentTyping: Bool = false
    @Published private(set) var activePrompt: PromptCard?
    @Published private(set) var isSubmittingPrompt: Bool = false
    @Published private(set) var pendingClarifyPromptId: String?
    @Published private(set) var pendingClarifyQuestion: String?
    @Published var isSettingsPresented: Bool = false
    @Published var settingsHint: String?
    @Published private(set) var noticeText: String?
    @Published private(set) var readyInfo: ReadyInfo?
    @Published private(set) var lastPongDate: Date?

    @Published var isChatPresented: Bool = false
    @Published private(set) var isSpeaking: Bool = false
    @Published private(set) var spokenMessageIds: Set<String> = []

    @Published var focusRequestToken: UUID = UUID()
    @Published var homeFocusToken: UUID = UUID()
    @Published var shelfFocusToken: UUID = UUID()

    var lastHomeFocus: HomeFocusTarget = .ask
    var lastShelfFocus: ShelfFocusTarget = .findMovie

    @Published var serverURL: String
    @Published var token: String
    @Published var ttsURL: String
    @Published var ttsVoice: TTSVoice
    @Published var interfaceMode: InterfaceMode
    @Published var speakResponses: Bool {
        didSet {
            defaults.set(speakResponses, forKey: AppConfig.DefaultsKeys.speakResponses)
            if !speakResponses {
                ttsService.stop()
            }
        }
    }

    var lastAssistantMessage: ChatMessage? {
        messages.last {
            $0.role == .assistant && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private let defaults: UserDefaults
    private let client: HermesClient
    private let historyStore: HistoryStore
    private let ttsService: RemoteTTSService

    private var skipAutoSpeakIds: Set<String> = []
    private var messageChunks: [String: [Int: String]] = [:]
    private var lastTypingSentAt: Date?
    private var noticeDismissTask: Task<Void, Never>?
    private var cancellables: Set<AnyCancellable> = []

    init(
        defaults: UserDefaults = .standard,
        client: HermesClient = HermesClient(),
        historyStore: HistoryStore = HistoryStore(),
        ttsService: RemoteTTSService? = nil
    ) {
        self.defaults = defaults
        self.client = client
        self.historyStore = historyStore
        self.ttsService = ttsService ?? RemoteTTSService()

        let savedURL = defaults.string(forKey: AppConfig.DefaultsKeys.serverURL)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.serverURL = (savedURL?.isEmpty == false) ? savedURL! : AppConfig.defaultServerURL

        let savedToken = defaults.string(forKey: AppConfig.DefaultsKeys.token)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.token = (savedToken?.isEmpty == false) ? savedToken! : Secrets.wsToken

        let savedTTSURL = defaults.string(forKey: AppConfig.DefaultsKeys.ttsURL)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.ttsURL = (savedTTSURL?.isEmpty == false) ? savedTTSURL! : AppConfig.defaultTTSURL

        if let rawVoice = defaults.string(forKey: AppConfig.DefaultsKeys.ttsVoice),
           let parsedVoice = TTSVoice(rawValue: rawVoice) {
            self.ttsVoice = parsedVoice
        } else {
            self.ttsVoice = AppConfig.defaultTTSVoice
        }

        if let rawMode = defaults.string(forKey: AppConfig.DefaultsKeys.interfaceMode),
           let parsedMode = InterfaceMode(rawValue: rawMode) {
            self.interfaceMode = parsedMode
        } else {
            self.interfaceMode = AppConfig.defaultInterfaceMode
        }

        if defaults.object(forKey: AppConfig.DefaultsKeys.speakResponses) == nil {
            self.speakResponses = true
        } else {
            self.speakResponses = defaults.bool(forKey: AppConfig.DefaultsKeys.speakResponses)
        }

        self.isChatPresented = (self.interfaceMode == .dialog)

        let loaded = historyStore.load()
        self.messages = loaded
        self.skipAutoSpeakIds = Set(loaded.map(\.id))

        self.client.delegate = self

        self.ttsService.$isSpeaking
            .receive(on: DispatchQueue.main)
            .sink { [weak self] speaking in
                self?.isSpeaking = speaking
            }
            .store(in: &cancellables)

        self.ttsService.onError = { [weak self] message in
            guard let self else { return }
            if self.noticeText != message {
                self.showNotice(message)
            }
        }

        if self.token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self.settingsHint = "Введите токен Hermes TV"
            self.isSettingsPresented = true
        } else {
            connect()
        }
    }

    // MARK: - Навигация между режимами

    func openChat(fromHome: HomeFocusTarget? = nil, fromShelf: ShelfFocusTarget? = nil) {
        if let fromHome {
            lastHomeFocus = fromHome
        }
        if let fromShelf {
            lastShelfFocus = fromShelf
        }
        isChatPresented = true
        requestInputFocus()
    }

    func openChatWithCommand(
        _ command: QuickCommand,
        fromHome: HomeFocusTarget? = nil,
        fromShelf: ShelfFocusTarget? = nil
    ) {
        if let fromHome {
            lastHomeFocus = fromHome
        }
        if let fromShelf {
            lastShelfFocus = fromShelf
        }
        isChatPresented = true
        triggerQuickCommand(command)
    }

    func closeChatToRoot() {
        guard interfaceMode != .dialog else { return }
        isChatPresented = false
        requestRootFocus()
    }

    // MARK: - Подключение и настройки

    func connect() {
        let trimmedURL = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedToken = token.trimmingCharacters(in: .whitespacesAndNewlines)

        serverURL = trimmedURL.isEmpty ? AppConfig.defaultServerURL : trimmedURL
        token = trimmedToken

        guard !token.isEmpty else {
            settingsHint = "Введите токен Hermes TV"
            isSettingsPresented = true
            connectionState = .idle
            return
        }

        persistSettings()
        client.connect(urlString: serverURL, token: token)
    }

    func applySettings(
        serverURL: String,
        token: String,
        ttsURL: String,
        ttsVoice: TTSVoice,
        interfaceMode: InterfaceMode,
        reconnect: Bool
    ) {
        let trimmedURL = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTTSURL = ttsURL.trimmingCharacters(in: .whitespacesAndNewlines)

        let modeChanged = (self.interfaceMode != interfaceMode)

        self.serverURL = trimmedURL.isEmpty ? AppConfig.defaultServerURL : trimmedURL
        self.token = trimmedToken
        self.ttsURL = trimmedTTSURL.isEmpty ? AppConfig.defaultTTSURL : trimmedTTSURL
        self.ttsVoice = ttsVoice
        self.interfaceMode = interfaceMode

        persistSettings()

        if modeChanged {
            self.isChatPresented = (interfaceMode == .dialog)
        }

        if reconnect {
            guard !self.token.isEmpty else {
                settingsHint = "Введите токен Hermes TV"
                return
            }
            settingsHint = nil
            isSettingsPresented = false
            readyInfo = nil
            client.connect(urlString: self.serverURL, token: self.token)
            requestActiveFocus()
        } else {
            if !self.token.isEmpty {
                settingsHint = nil
            }
            isSettingsPresented = false
            requestActiveFocus()
        }
    }

    func openSettings() {
        ttsService.stop()
        isSettingsPresented = true
    }

    func closeSettings() {
        if !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            settingsHint = nil
        }
        isSettingsPresented = false
        requestActiveFocus()
    }

    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            if !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                client.reconnectIfNeeded()
            }
        case .background, .inactive:
            ttsService.stop()
            client.disconnectForBackground()
        @unknown default:
            break
        }
    }

    // MARK: - Озвучка

    func wasSpoken(_ messageId: String) -> Bool {
        spokenMessageIds.contains(messageId)
    }

    func repeatLastAssistantResponse() {
        guard let message = lastAssistantMessage else { return }
        speakAssistantMessage(message)
    }

    func speakAssistantMessage(_ message: ChatMessage) {
        guard message.role == .assistant else { return }
        guard speakResponses else {
            showNotice("Озвучка выключена в настройках")
            return
        }

        let speechText = SpeechTextBuilder.speechText(from: message.text)
        guard !speechText.isEmpty else { return }

        spokenMessageIds.insert(message.id)
        ttsService.speak(
            text: speechText,
            baseURL: ttsURL,
            token: effectiveToken,
            voice: ttsVoice
        )
    }

    // MARK: - Сообщения и быстрые команды

    func sendCurrentInput() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        ttsService.stop()
        let payload = String(trimmed.prefix(effectiveMaxTextChars))

        if let promptId = pendingClarifyPromptId {
            guard connectionState == .connected else {
                appendErrorMessage("Нет связи с сервером. Ответ не отправлен.")
                return
            }
            client.sendPrompt(promptId: promptId, optionId: nil, text: payload)
            pendingClarifyPromptId = nil
            pendingClarifyQuestion = nil
            inputText = ""
            showNotice("Ответ отправлен")
            requestInputFocus()
            return
        }

        sendUserText(payload, clearInput: true)
    }

    func triggerQuickCommand(_ command: QuickCommand) {
        ttsService.stop()
        if command.sendImmediately {
            sendUserText(command.prompt, clearInput: false)
        } else {
            inputText = command.prompt
            requestInputFocus()
        }
    }

    func notifyUserTyping() {
        guard connectionState == .connected else { return }
        let now = Date()
        if let last = lastTypingSentAt,
           now.timeIntervalSince(last) < AppConfig.typingThrottleSeconds {
            return
        }
        lastTypingSentAt = now
        client.sendTyping()
    }

    func clearHistory() {
        ttsService.stop()
        messages.removeAll()
        messageChunks.removeAll()
        spokenMessageIds.removeAll()
        skipAutoSpeakIds.removeAll()
        historyStore.clear()
        showNotice("История очищена")
    }

    // MARK: - Карточки prompt

    func selectPromptOption(_ option: PromptOption) {
        guard let prompt = activePrompt, !isSubmittingPrompt else { return }
        ttsService.stop()

        if prompt.kind == .clarify && option.id.lowercased() == "other" {
            beginClarifyCustomAnswer()
            return
        }

        guard connectionState == .connected else {
            appendErrorMessage("Нет связи с сервером. Не удалось отправить ответ.")
            return
        }

        isSubmittingPrompt = true
        client.sendPrompt(promptId: prompt.id, optionId: option.id, text: nil)
    }

    func beginClarifyCustomAnswer() {
        guard let prompt = activePrompt else { return }
        ttsService.stop()
        pendingClarifyPromptId = prompt.id
        pendingClarifyQuestion = prompt.text
        activePrompt = nil
        isSubmittingPrompt = false
        isChatPresented = true
        requestInputFocus()
    }

    func cancelClarifyCustomAnswer() {
        pendingClarifyPromptId = nil
        pendingClarifyQuestion = nil
        requestInputFocus()
    }

    // MARK: - Вспомогательные методы

    private var effectiveMaxTextChars: Int {
        readyInfo?.maxTextChars ?? AppConfig.maxTextChars
    }

    private var effectiveToken: String {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Secrets.wsToken : trimmed
    }

    private func persistSettings() {
        defaults.set(serverURL, forKey: AppConfig.DefaultsKeys.serverURL)
        defaults.set(token, forKey: AppConfig.DefaultsKeys.token)
        defaults.set(ttsURL, forKey: AppConfig.DefaultsKeys.ttsURL)
        defaults.set(ttsVoice.rawValue, forKey: AppConfig.DefaultsKeys.ttsVoice)
        defaults.set(interfaceMode.rawValue, forKey: AppConfig.DefaultsKeys.interfaceMode)
    }

    private func sendUserText(_ rawText: String, clearInput: Bool) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let payload = String(trimmed.prefix(effectiveMaxTextChars))
        let message = ChatMessage(
            id: UUID().uuidString,
            role: .user,
            text: payload,
            isFinal: true,
            date: Date()
        )
        messages.append(message)
        trimAndSaveHistory()

        if clearInput {
            inputText = ""
        }
        requestInputFocus()

        guard connectionState == .connected else {
            appendErrorMessage("Нет связи с сервером. Сообщение не отправлено.")
            return
        }

        client.sendText(id: message.id, text: payload)
    }

    private func appendErrorMessage(_ text: String) {
        let errorMessage = ChatMessage(
            id: UUID().uuidString,
            role: .error,
            text: text,
            isFinal: true,
            date: Date()
        )
        messages.append(errorMessage)
        trimAndSaveHistory()
    }

    private func trimAndSaveHistory() {
        if messages.count > AppConfig.maxHistoryCount {
            messages = Array(messages.suffix(AppConfig.maxHistoryCount))
        }
        historyStore.save(messages)
    }

    private func requestInputFocus() {
        focusRequestToken = UUID()
    }

    private func requestRootFocus() {
        switch interfaceMode {
        case .dialog:
            requestInputFocus()
        case .home:
            homeFocusToken = UUID()
        case .shelf:
            shelfFocusToken = UUID()
        }
    }

    private func requestActiveFocus() {
        if interfaceMode == .dialog || isChatPresented {
            requestInputFocus()
        } else {
            requestRootFocus()
        }
    }

    private func showNotice(_ text: String) {
        noticeDismissTask?.cancel()
        noticeText = text
        noticeDismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: AppConfig.noticeDisplaySeconds)
            guard !Task.isCancelled else { return }
            self?.noticeText = nil
        }
    }

    private func applyIncomingMessage(_ frame: IncomingMessageFrame) {
        if frame.isEdit {
            messageChunks[frame.id] = nil
            if let index = messages.firstIndex(where: { $0.id == frame.id }) {
                messages[index].text = frame.text
                if frame.isFinal {
                    messages[index].isFinal = true
                }
            } else {
                messages.append(
                    ChatMessage(
                        id: frame.id,
                        role: .assistant,
                        text: frame.text,
                        isFinal: frame.isFinal,
                        date: Date()
                    )
                )
            }
        } else if let chunk = frame.chunk, chunk.total > 1 {
            var parts = messageChunks[frame.id] ?? [:]
            parts[chunk.index] = frame.text
            messageChunks[frame.id] = parts
            let combined = parts.keys.sorted().compactMap { parts[$0] }.joined()

            if let index = messages.firstIndex(where: { $0.id == frame.id }) {
                messages[index].text = combined
                if frame.isFinal {
                    messages[index].isFinal = true
                }
            } else {
                messages.append(
                    ChatMessage(
                        id: frame.id,
                        role: .assistant,
                        text: combined,
                        isFinal: frame.isFinal,
                        date: Date()
                    )
                )
            }
        } else {
            if let index = messages.firstIndex(where: { $0.id == frame.id }) {
                messages[index].text += frame.text
                if frame.isFinal {
                    messages[index].isFinal = true
                }
            } else {
                messages.append(
                    ChatMessage(
                        id: frame.id,
                        role: .assistant,
                        text: frame.text,
                        isFinal: frame.isFinal,
                        date: Date()
                    )
                )
            }
        }

        if frame.isFinal {
            messageChunks[frame.id] = nil
            if let finalMessage = messages.first(where: { $0.id == frame.id }),
               finalMessage.role == .assistant,
               speakResponses,
               !skipAutoSpeakIds.contains(frame.id) {
                skipAutoSpeakIds.insert(frame.id)
                let speechText = SpeechTextBuilder.speechText(from: finalMessage.text)
                if !speechText.isEmpty {
                    spokenMessageIds.insert(frame.id)
                    ttsService.speak(
                        text: speechText,
                        baseURL: ttsURL,
                        token: effectiveToken,
                        voice: ttsVoice
                    )
                }
            }
        }

        trimAndSaveHistory()
    }
}

// MARK: - HermesClientDelegate

extension ChatViewModel: HermesClientDelegate {
    nonisolated func hermesClient(_ client: HermesClient, didChangeState state: ConnectionState) {
        Task { @MainActor in
            self.connectionState = state
            if state != .connected {
                self.isAgentTyping = false
                self.avatarState = .idle
                self.isSubmittingPrompt = false
            }
        }
    }

    nonisolated func hermesClient(_ client: HermesClient, didReceiveReady info: ReadyInfo) {
        Task { @MainActor in
            self.readyInfo = info
            if self.settingsHint == "Проверьте токен в настройках" {
                self.settingsHint = nil
            }
        }
    }

    nonisolated func hermesClient(_ client: HermesClient, didReceiveMessage frame: IncomingMessageFrame) {
        Task { @MainActor in
            self.applyIncomingMessage(frame)
        }
    }

    nonisolated func hermesClient(_ client: HermesClient, didReceivePrompt card: PromptCard) {
        Task { @MainActor in
            self.ttsService.stop()
            self.isSubmittingPrompt = false
            self.activePrompt = card
        }
    }

    nonisolated func hermesClient(
        _ client: HermesClient,
        didFinishPrompt id: String,
        optionId: String?,
        expired: Bool
    ) {
        Task { @MainActor in
            if self.activePrompt?.id == id {
                self.activePrompt = nil
                self.isSubmittingPrompt = false
                self.requestActiveFocus()
            }
            if self.pendingClarifyPromptId == id {
                self.pendingClarifyPromptId = nil
                self.pendingClarifyQuestion = nil
                self.requestInputFocus()
            }
            if expired {
                self.showNotice("Время ожидания истекло")
            }
        }
    }

    nonisolated func hermesClient(_ client: HermesClient, didChangeAvatar state: AvatarState) {
        Task { @MainActor in
            self.avatarState = state
        }
    }

    nonisolated func hermesClient(_ client: HermesClient, didChangeTyping isTyping: Bool) {
        Task { @MainActor in
            self.isAgentTyping = isTyping
        }
    }

    nonisolated func hermesClient(_ client: HermesClient, didReceivePong date: Date) {
        Task { @MainActor in
            self.lastPongDate = date
        }
    }

    nonisolated func hermesClient(
        _ client: HermesClient,
        didReceiveError code: String,
        message: String,
        fatal: Bool,
        isAuthFailure: Bool
    ) {
        Task { @MainActor in
            if isAuthFailure {
                self.settingsHint = "Проверьте токен в настройках"
                self.isSettingsPresented = true
            }
            let text = message.isEmpty ? "Ошибка сервера (\(code))" : message
            self.appendErrorMessage(text)
        }
    }
}
