import AVFAudio
import AVFoundation
import Combine
import Foundation

@MainActor
final class RemoteTTSService: ObservableObject {
    @Published private(set) var isSpeaking: Bool = false

    var onError: ((String) -> Void)?

    private let urlSession: URLSession
    private var player: AVPlayer?
    private var fetchTask: Task<Void, Never>?
    private var currentTempFileURL: URL?
    private var activeRequestId: UUID?
    private var endObserver: NSObjectProtocol?
    private var failObserver: NSObjectProtocol?

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = AppConfig.ttsRequestTimeoutSeconds
        configuration.timeoutIntervalForResource = AppConfig.ttsRequestTimeoutSeconds + 5
        self.urlSession = URLSession(configuration: configuration)
        configureAudioSession()
    }

    deinit {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        if let failObserver {
            NotificationCenter.default.removeObserver(failObserver)
        }
        if let fileURL = currentTempFileURL {
            try? FileManager.default.removeItem(at: fileURL)
        }
        fetchTask?.cancel()
    }

    func speak(text: String, baseURL: String, token: String, voice: TTSVoice) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        stop()

        guard let endpointURL = Self.makeTTSEndpointURL(from: baseURL) else {
            onError?("Озвучка недоступна")
            return
        }

        let requestId = UUID()
        activeRequestId = requestId

        let payload: [String: String] = [
            "text": cleaned,
            "voice": voice.rawValue
        ]
        guard let bodyData = try? JSONSerialization.data(withJSONObject: payload) else {
            activeRequestId = nil
            onError?("Озвучка недоступна")
            return
        }

        var request = URLRequest(url: endpointURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("audio/mpeg", forHTTPHeaderField: "Accept")
        let trimmedToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedToken.isEmpty {
            request.setValue(trimmedToken, forHTTPHeaderField: "X-Hermes-Token")
        }
        request.httpBody = bodyData

        fetchTask = Task { [weak self] in
            guard let self else { return }
            do {
                let (data, response) = try await self.urlSession.data(for: request)
                guard !Task.isCancelled, self.activeRequestId == requestId else { return }

                guard let httpResponse = response as? HTTPURLResponse,
                      (200...299).contains(httpResponse.statusCode),
                      !data.isEmpty else {
                    self.activeRequestId = nil
                    self.fetchTask = nil
                    self.onError?("Озвучка недоступна")
                    return
                }

                let tempURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("hermes-tts-\(requestId.uuidString).mp3")
                try data.write(to: tempURL, options: .atomic)

                guard !Task.isCancelled, self.activeRequestId == requestId else {
                    try? FileManager.default.removeItem(at: tempURL)
                    return
                }

                self.fetchTask = nil
                self.playAudioFile(at: tempURL, requestId: requestId)
            } catch {
                guard !Task.isCancelled, self.activeRequestId == requestId else { return }
                self.activeRequestId = nil
                self.fetchTask = nil
                self.onError?("Озвучка недоступна")
            }
        }
    }

    func stop() {
        activeRequestId = nil
        fetchTask?.cancel()
        fetchTask = nil
        clearPlayerAndTempFile()
        isSpeaking = false
    }

    private func playAudioFile(at url: URL, requestId: UUID) {
        clearPlayerAndTempFile()
        currentTempFileURL = url

        try? AVAudioSession.sharedInstance().setActive(true)

        let item = AVPlayerItem(url: url)
        let newPlayer = AVPlayer(playerItem: item)
        player = newPlayer

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.activeRequestId == requestId else { return }
                self.stop()
            }
        }

        failObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.activeRequestId == requestId else { return }
                self.stop()
                self.onError?("Озвучка недоступна")
            }
        }

        isSpeaking = true
        newPlayer.play()
    }

    private func clearPlayerAndTempFile() {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        if let failObserver {
            NotificationCenter.default.removeObserver(failObserver)
            self.failObserver = nil
        }
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil

        if let fileURL = currentTempFileURL {
            try? FileManager.default.removeItem(at: fileURL)
            currentTempFileURL = nil
        }
    }

    private func configureAudioSession() {
        try? AVAudioSession.sharedInstance().setCategory(
            .playback,
            mode: .spokenAudio,
            options: [.duckOthers]
        )
    }

    private static func makeTTSEndpointURL(from rawBaseURL: String) -> URL? {
        var trimmed = rawBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        guard !trimmed.isEmpty else { return nil }
        let fullString = trimmed.lowercased().hasSuffix("/tts") ? trimmed : trimmed + "/tts"
        guard let url = URL(string: fullString),
              let scheme = url.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = url.host,
              !host.isEmpty else {
            return nil
        }
        return url
    }
}
