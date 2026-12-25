import Foundation

enum AppConfig {
    static let defaultServerURL = "ws://192.168.1.88:8787/ws"
    static let defaultTTSURL = "http://192.168.1.88:8789"
    static let defaultTTSVoice: TTSVoice = .svetlana
    static let defaultInterfaceMode: InterfaceMode = .home

    static let deviceId = "hermes-tv"
    static let deviceName = "Hermes TV"
    static let platform = "tvos"
    static let appVersion = "1.0.0"
    static let userId = "hermes-tv"
    static let userName = "Арсен"

    static let maxTextChars = 12_000
    static let maxHistoryCount = 100

    static let readyTimeoutSeconds: TimeInterval = 15
    static let pingIntervalSeconds: TimeInterval = 20
    static let watchdogTimeoutSeconds: TimeInterval = 45
    static let watchdogCheckIntervalSeconds: TimeInterval = 5
    static let ttsRequestTimeoutSeconds: TimeInterval = 20
    static let reconnectDelays: [TimeInterval] = [0.5, 1, 2, 4, 8, 15]
    static let typingThrottleSeconds: TimeInterval = 3
    static let defaultPromptTimeoutSeconds = 300
    static let noticeDisplaySeconds: UInt64 = 5_000_000_000

    enum DefaultsKeys {
        static let serverURL = "server_url"
        static let token = "token"
        static let speakResponses = "speak_responses"
        static let ttsURL = "tts_url"
        static let ttsVoice = "tts_voice"
        static let interfaceMode = "interface_mode"
    }

    static let downloadingCommand = QuickCommand(
        id: "downloading",
        title: "Что качается?",
        cardTitle: "Что качается?",
        prompt: "Что сейчас качается на торрент-сервере?",
        sendImmediately: true,
        iconName: "arrow.down.circle.fill",
        shelfIconName: "arrow.down.circle.fill",
        subtitle: "TorrServer и qBittorrent — одним взглядом"
    )

    static let findMovieCommand = QuickCommand(
        id: "find_movie",
        title: "Найди фильм",
        cardTitle: "Найти фильм",
        prompt: "Найди на торрентах фильм: ",
        sendImmediately: false,
        iconName: "magnifyingglass",
        shelfIconName: "play.rectangle.fill",
        subtitle: "Скажите название — найду раздачи на торрентах"
    )

    static let shelfCommand = QuickCommand(
        id: "shelf",
        title: "Что на полке?",
        cardTitle: "Что на полке?",
        prompt: "Что сейчас лежит на торрент-полке?",
        sendImmediately: true,
        iconName: "tray.full.fill",
        shelfIconName: "tray.full.fill",
        subtitle: "Что уже скачано и готово к просмотру"
    )

    static let serverStatusCommand = QuickCommand(
        id: "server_status",
        title: "Статус сервера",
        cardTitle: "Статус сервера",
        prompt: "Проверь состояние сервера: диск, память, сервисы.",
        sendImmediately: true,
        iconName: "server.rack",
        shelfIconName: "server.rack",
        subtitle: "Диск, память и сервисы macmini"
    )

    static let quickCommands: [QuickCommand] = [
        downloadingCommand,
        findMovieCommand,
        shelfCommand,
        serverStatusCommand
    ]
}
