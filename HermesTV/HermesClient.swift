import Foundation

protocol HermesClientDelegate: AnyObject {
    func hermesClient(_ client: HermesClient, didChangeState state: ConnectionState)
    func hermesClient(_ client: HermesClient, didReceiveReady info: ReadyInfo)
    func hermesClient(_ client: HermesClient, didReceiveMessage frame: IncomingMessageFrame)
    func hermesClient(_ client: HermesClient, didReceivePrompt card: PromptCard)
    func hermesClient(_ client: HermesClient, didFinishPrompt id: String, optionId: String?, expired: Bool)
    func hermesClient(_ client: HermesClient, didChangeAvatar state: AvatarState)
    func hermesClient(_ client: HermesClient, didChangeTyping isTyping: Bool)
    func hermesClient(_ client: HermesClient, didReceivePong date: Date)
    func hermesClient(_ client: HermesClient, didReceiveError code: String, message: String, fatal: Bool, isAuthFailure: Bool)
}

final class HermesClient: NSObject {
    weak var delegate: HermesClientDelegate?

    private let stateQueue = DispatchQueue(label: "hermes.tv.websocket.state")
    private let delegateQueue = OperationQueue()
    private var urlSession: URLSession!

    private var task: URLSessionWebSocketTask?
    private var serverURL: URL?
    private var token: String = ""

    private var attempt = 0
    private var closedByUser = false
    private var authFailed = false
    private var didSendHello = false
    private var isReady = false
    private var lastActivityDate = Date()

    private var reconnectWork: DispatchWorkItem?
    private var readyTimeoutWork: DispatchWorkItem?
    private var pingTimer: DispatchSourceTimer?
    private var watchdogTimer: DispatchSourceTimer?

    override init() {
        super.init()
        delegateQueue.name = "hermes.tv.websocket.delegate"
        delegateQueue.maxConcurrentOperationCount = 1
        delegateQueue.underlyingQueue = stateQueue
        urlSession = URLSession(configuration: .default, delegate: self, delegateQueue: delegateQueue)
    }

    deinit {
        cancelAllTimers()
        task?.cancel(with: .normalClosure, reason: nil)
        urlSession?.invalidateAndCancel()
    }

    // MARK: - Управление подключением

    func connect(urlString: String, token: String) {
        stateQueue.async { [weak self] in
            guard let self else { return }

            let trimmedURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedToken = token.trimmingCharacters(in: .whitespacesAndNewlines)

            guard let url = self.validatedWebSocketURL(from: trimmedURL) else {
                self.cancelActiveSocket(closeCode: .normalClosure)
                self.serverURL = nil
                self.token = trimmedToken
                self.closedByUser = true
                self.notifyState(.failed)
                self.notifyError(
                    code: "invalid_url",
                    message: "Некорректный адрес сервера. Используйте ws:// или wss://",
                    fatal: true,
                    isAuthFailure: false
                )
                return
            }

            self.serverURL = url
            self.token = trimmedToken
            self.closedByUser = false
            self.authFailed = false
            self.attempt = 0

            self.cancelAllTimers()
            self.cancelActiveSocket(closeCode: .normalClosure)
            self.openSocket()
        }
    }

    func disconnect() {
        stateQueue.async { [weak self] in
            guard let self else { return }
            self.closedByUser = true
            self.cancelAllTimers()
            self.cancelActiveSocket(closeCode: .normalClosure)
            self.notifyState(.idle)
        }
    }

    func disconnectForBackground() {
        stateQueue.async { [weak self] in
            guard let self else { return }
            self.cancelAllTimers()
            self.cancelActiveSocket(closeCode: .goingAway)
            if !self.authFailed {
                self.notifyState(.idle)
            }
        }
    }

    func reconnectIfNeeded() {
        stateQueue.async { [weak self] in
            guard let self else { return }
            guard !self.closedByUser,
                  !self.authFailed,
                  self.task == nil,
                  self.serverURL != nil,
                  !self.token.isEmpty else {
                return
            }
            self.cancelAllTimers()
            self.openSocket()
        }
    }

    // MARK: - Исходящие кадры

    func sendText(id: String, text: String) {
        stateQueue.async { [weak self] in
            guard let self, self.isReady else { return }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            self.sendJSON([
                "t": "text",
                "id": id,
                "text": trimmed
            ])
        }
    }

    func sendPrompt(promptId: String, optionId: String?, text: String?) {
        stateQueue.async { [weak self] in
            guard let self, self.isReady else { return }
            var frame: [String: Any] = [
                "t": "prompt",
                "prompt_id": promptId
            ]
            if let optionId, !optionId.isEmpty {
                frame["option_id"] = optionId
            }
            if let text, !text.isEmpty {
                frame["text"] = text
            }
            guard frame["option_id"] != nil || frame["text"] != nil else { return }
            self.sendJSON(frame)
        }
    }

    func sendTyping() {
        stateQueue.async { [weak self] in
            guard let self, self.isReady else { return }
            self.sendJSON(["t": "typing"])
        }
    }

    // MARK: - Внутренняя логика сокета (stateQueue)

    private func validatedWebSocketURL(from raw: String) -> URL? {
        guard let url = URL(string: raw),
              let scheme = url.scheme?.lowercased(),
              (scheme == "ws" || scheme == "wss"),
              let host = url.host,
              !host.isEmpty else {
            return nil
        }
        return url
    }

    private func openSocket() {
        guard let url = serverURL, !closedByUser, !authFailed else { return }

        cancelActiveSocket(closeCode: .normalClosure)
        didSendHello = false
        isReady = false
        lastActivityDate = Date()

        notifyState(attempt == 0 ? .connecting : .reconnecting)

        // Токен передаётся исключительно в кадре hello, в URL его не добавляем.
        let socket = urlSession.webSocketTask(with: url)
        task = socket
        scheduleReadyTimeout(for: socket)
        socket.resume()
        receiveLoop(for: socket)
    }

    private func cancelActiveSocket(closeCode: URLSessionWebSocketTask.CloseCode) {
        let oldTask = task
        task = nil
        didSendHello = false
        isReady = false
        oldTask?.cancel(with: closeCode, reason: nil)
    }

    private func sendHelloIfNeeded(for socket: URLSessionWebSocketTask) {
        guard socket === task, !didSendHello, !token.isEmpty else { return }
        didSendHello = true

        let hello: [String: Any] = [
            "t": "hello",
            "token": token,
            "device": [
                "id": AppConfig.deviceId,
                "name": AppConfig.deviceName,
                "platform": AppConfig.platform,
                "app_version": AppConfig.appVersion
            ],
            "user": [
                "id": AppConfig.userId,
                "name": AppConfig.userName
            ]
        ]
        sendJSON(hello)
    }

    private func sendJSON(_ frame: [String: Any]) {
        guard let socket = task else { return }
        guard let data = try? JSONSerialization.data(withJSONObject: frame),
              let raw = String(data: data, encoding: .utf8) else {
            return
        }
        socket.send(.string(raw)) { [weak self] error in
            guard let self, error != nil else { return }
            self.stateQueue.async {
                guard socket === self.task, !self.closedByUser else { return }
                self.notifyError(
                    code: "send_failed",
                    message: "Не удалось отправить сообщение на сервер",
                    fatal: false,
                    isAuthFailure: false
                )
            }
        }
    }

    private func receiveLoop(for socket: URLSessionWebSocketTask) {
        socket.receive { [weak self] result in
            guard let self else { return }
            self.stateQueue.async {
                guard socket === self.task else { return }
                switch result {
                case .failure:
                    self.handleSocketClosed(for: socket, closeCode: socket.closeCode)
                case .success(let message):
                    self.lastActivityDate = Date()
                    switch message {
                    case .string(let text):
                        self.handle(raw: text, for: socket)
                    case .data(let data):
                        if let text = String(data: data, encoding: .utf8) {
                            self.handle(raw: text, for: socket)
                        }
                    @unknown default:
                        break
                    }
                    if socket === self.task {
                        self.receiveLoop(for: socket)
                    }
                }
            }
        }
    }

    private func handle(raw: String, for socket: URLSessionWebSocketTask) {
        guard socket === task else { return }
        guard let data = raw.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = (object["t"] as? String)?.lowercased() else {
            return
        }

        switch type {
        case "ready":
            handleReady(object)

        case "message":
            handleMessage(object)

        case "prompt":
            handlePrompt(object)

        case "prompt_done":
            handlePromptDone(object)

        case "avatar":
            let rawState = object["state"] as? String ?? "idle"
            notifyAvatar(AvatarState(rawOrIdle: rawState))

        case "typing":
            let stop = (object["stop"] as? Bool) ?? false
            notifyTyping(!stop)

        case "pong":
            notifyPong(Date())

        case "error":
            handleError(object)

        case "media", "commands", "models", "deliver", "discover":
            // Не поддерживаются в v1: игнорируем без разрыва соединения.
            break

        default:
            // Неизвестные кадры игнорируем по требованиям протокола.
            break
        }
    }

    private func handleReady(_ dict: [String: Any]) {
        cancelReadyTimeout()
        isReady = true
        attempt = 0
        lastActivityDate = Date()

        startKeepAliveTimers()

        let version = intValue(dict["v"]) ?? 1
        let session = dict["session"] as? String ?? "mobile:\(AppConfig.deviceId)"
        let deviceDict = dict["device"] as? [String: Any]
        let deviceId = deviceDict?["id"] as? String ?? AppConfig.deviceId
        let deviceName = deviceDict?["name"] as? String ?? AppConfig.deviceName
        let capabilities = dict["capabilities"] as? [String: Any]
        let maxTextChars = intValue(capabilities?["max_text_chars"]) ?? AppConfig.maxTextChars

        let info = ReadyInfo(
            version: version,
            session: session,
            deviceId: deviceId,
            deviceName: deviceName,
            maxTextChars: maxTextChars
        )
        notifyState(.connected)
        notifyReady(info)
    }

    private func handleMessage(_ dict: [String: Any]) {
        guard let id = dict["id"] as? String, !id.isEmpty else { return }
        let text = dict["text"] as? String ?? ""
        let isFinal = (dict["final"] as? Bool) ?? false
        let isEdit = (dict["edit"] as? Bool) ?? false

        var chunk: MessageChunk?
        if let chunkDict = dict["chunk"] as? [String: Any],
           let index = intValue(chunkDict["index"]),
           let total = intValue(chunkDict["total"]) {
            chunk = MessageChunk(index: index, total: total)
        }

        let frame = IncomingMessageFrame(
            id: id,
            text: text,
            chunk: chunk,
            isFinal: isFinal,
            isEdit: isEdit
        )
        notifyMessage(frame)
    }

    private func handlePrompt(_ dict: [String: Any]) {
        guard let id = dict["id"] as? String, !id.isEmpty else { return }
        let kindRaw = dict["kind"] as? String ?? ""
        let text = dict["text"] as? String ?? ""
        let session = dict["session"] as? String ?? ""
        let timeout = intValue(dict["timeout_seconds"]) ?? AppConfig.defaultPromptTimeoutSeconds

        let rawCommand = (dict["command"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let command = (rawCommand?.isEmpty == false) ? rawCommand : nil

        let rawDescription = (dict["description"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let description = (rawDescription?.isEmpty == false) ? rawDescription : nil

        let optionsArray = dict["options"] as? [[String: Any]] ?? []
        let options: [PromptOption] = optionsArray.compactMap { item in
            guard let optionId = item["id"] as? String, !optionId.isEmpty else { return nil }
            let label = (item["label"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? optionId
            let style = PromptOptionStyle(raw: item["style"] as? String)
            return PromptOption(id: optionId, label: label, style: style)
        }

        let card = PromptCard(
            id: id,
            kind: PromptKind(raw: kindRaw),
            text: text,
            options: options,
            command: command,
            description: description,
            session: session,
            timeoutSeconds: max(1, timeout),
            receivedAt: Date()
        )
        notifyPrompt(card)
    }

    private func handlePromptDone(_ dict: [String: Any]) {
        guard let id = dict["id"] as? String, !id.isEmpty else { return }
        let optionId = dict["option_id"] as? String
        let expired = (dict["expired"] as? Bool) ?? false
        notifyPromptDone(id: id, optionId: optionId, expired: expired)
    }

    private func handleError(_ dict: [String: Any]) {
        let code = (dict["code"] as? String ?? "error").lowercased()
        let message = dict["message"] as? String ?? ""
        let fatal = (dict["fatal"] as? Bool) ?? false
        let isAuthFailure = (code == "auth_failed" || code == "forbidden")

        let displayMessage: String
        if isAuthFailure {
            displayMessage = "Проверьте токен в настройках"
        } else if !message.isEmpty {
            displayMessage = message
        } else {
            displayMessage = "Ошибка сервера (\(code))"
        }

        notifyError(code: code, message: displayMessage, fatal: fatal, isAuthFailure: isAuthFailure)

        if isAuthFailure {
            authFailed = true
            cancelAllTimers()
            cancelActiveSocket(closeCode: .policyViolation)
            notifyState(.failed)
        } else if fatal {
            cancelReadyTimeout()
            stopKeepAliveTimers()
            cancelActiveSocket(closeCode: .internalServerError)
            scheduleReconnect()
        }
    }

    private func handleSocketClosed(
        for socket: URLSessionWebSocketTask,
        closeCode: URLSessionWebSocketTask.CloseCode
    ) {
        guard socket === task else { return }
        cancelReadyTimeout()
        stopKeepAliveTimers()
        task = nil
        didSendHello = false
        isReady = false

        if closeCode == .policyViolation {
            if !authFailed {
                authFailed = true
                cancelAllTimers()
                notifyState(.failed)
                notifyError(
                    code: "auth_failed",
                    message: "Проверьте токен в настройках",
                    fatal: true,
                    isAuthFailure: true
                )
            }
            return
        }

        guard !closedByUser, !authFailed else { return }
        scheduleReconnect()
    }

    // MARK: - Таймеры и переподключение

    private func scheduleReadyTimeout(for socket: URLSessionWebSocketTask) {
        cancelReadyTimeout()
        let work = DispatchWorkItem { [weak self] in
            guard let self, socket === self.task, !self.isReady else { return }
            self.stopKeepAliveTimers()
            self.cancelActiveSocket(closeCode: .goingAway)
            self.scheduleReconnect()
        }
        readyTimeoutWork = work
        stateQueue.asyncAfter(deadline: .now() + AppConfig.readyTimeoutSeconds, execute: work)
    }

    private func cancelReadyTimeout() {
        readyTimeoutWork?.cancel()
        readyTimeoutWork = nil
    }

    private func startKeepAliveTimers() {
        stopKeepAliveTimers()

        let ping = DispatchSource.makeTimerSource(queue: stateQueue)
        ping.schedule(
            deadline: .now() + AppConfig.pingIntervalSeconds,
            repeating: AppConfig.pingIntervalSeconds
        )
        ping.setEventHandler { [weak self] in
            guard let self, self.isReady else { return }
            let ts = Int(Date().timeIntervalSince1970 * 1000)
            self.sendJSON(["t": "ping", "ts": ts])
        }
        pingTimer = ping
        ping.resume()

        let watchdog = DispatchSource.makeTimerSource(queue: stateQueue)
        watchdog.schedule(
            deadline: .now() + AppConfig.watchdogCheckIntervalSeconds,
            repeating: AppConfig.watchdogCheckIntervalSeconds
        )
        watchdog.setEventHandler { [weak self] in
            guard let self, let socket = self.task, !self.closedByUser, !self.authFailed else { return }
            if Date().timeIntervalSince(self.lastActivityDate) >= AppConfig.watchdogTimeoutSeconds {
                self.stopKeepAliveTimers()
                self.cancelReadyTimeout()
                self.task = nil
                self.didSendHello = false
                self.isReady = false
                socket.cancel(with: .goingAway, reason: nil)
                self.scheduleReconnect()
            }
        }
        watchdogTimer = watchdog
        watchdog.resume()
    }

    private func stopKeepAliveTimers() {
        pingTimer?.cancel()
        pingTimer = nil
        watchdogTimer?.cancel()
        watchdogTimer = nil
    }

    private func scheduleReconnect() {
        guard !closedByUser, !authFailed else { return }
        reconnectWork?.cancel()

        let index = min(attempt, AppConfig.reconnectDelays.count - 1)
        let delay = AppConfig.reconnectDelays[index]
        attempt += 1

        notifyState(.reconnecting)

        let work = DispatchWorkItem { [weak self] in
            self?.openSocket()
        }
        reconnectWork = work
        stateQueue.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func cancelAllTimers() {
        reconnectWork?.cancel()
        reconnectWork = nil
        cancelReadyTimeout()
        stopKeepAliveTimers()
    }

    private func intValue(_ raw: Any?) -> Int? {
        if let value = raw as? Int {
            return value
        }
        if let value = raw as? NSNumber {
            return value.intValue
        }
        return nil
    }

    // MARK: - Доставка событий на main queue

    private func notifyState(_ state: ConnectionState) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.delegate?.hermesClient(self, didChangeState: state)
        }
    }

    private func notifyReady(_ info: ReadyInfo) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.delegate?.hermesClient(self, didReceiveReady: info)
        }
    }

    private func notifyMessage(_ frame: IncomingMessageFrame) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.delegate?.hermesClient(self, didReceiveMessage: frame)
        }
    }

    private func notifyPrompt(_ card: PromptCard) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.delegate?.hermesClient(self, didReceivePrompt: card)
        }
    }

    private func notifyPromptDone(id: String, optionId: String?, expired: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.delegate?.hermesClient(self, didFinishPrompt: id, optionId: optionId, expired: expired)
        }
    }

    private func notifyAvatar(_ state: AvatarState) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.delegate?.hermesClient(self, didChangeAvatar: state)
        }
    }

    private func notifyTyping(_ isTyping: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.delegate?.hermesClient(self, didChangeTyping: isTyping)
        }
    }

    private func notifyPong(_ date: Date) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.delegate?.hermesClient(self, didReceivePong: date)
        }
    }

    private func notifyError(code: String, message: String, fatal: Bool, isAuthFailure: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.delegate?.hermesClient(
                self,
                didReceiveError: code,
                message: message,
                fatal: fatal,
                isAuthFailure: isAuthFailure
            )
        }
    }
}

// MARK: - URLSessionWebSocketDelegate

extension HermesClient: URLSessionWebSocketDelegate {
    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        guard webSocketTask === task else { return }
        sendHelloIfNeeded(for: webSocketTask)
    }

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
        reason: Data?
    ) {
        handleSocketClosed(for: webSocketTask, closeCode: closeCode)
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        guard let webSocketTask = task as? URLSessionWebSocketTask,
              webSocketTask === self.task else {
            return
        }
        handleSocketClosed(for: webSocketTask, closeCode: webSocketTask.closeCode)
    }
}
