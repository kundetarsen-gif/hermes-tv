import Foundation

enum AppConfig {
    static let defaultServerURL = "ws://192.168.1.88:8787/ws"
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
    static let reconnectDelays: [TimeInterval] = [0.5, 1, 2, 4, 8, 15]
    static let typingThrottleSeconds: TimeInterval = 3
    static let defaultPromptTimeoutSeconds = 300
    static let noticeDisplaySeconds: UInt64 = 5_000_000_000

    enum DefaultsKeys {
        static let serverURL = "server_url"
        static let token = "token"
        static let speakResponses = "speak_responses"
    }

    static let quickCommands: [QuickCommand] = [
        QuickCommand(
            id: "downloading",
            title: "Что качается?",
            prompt: "Что сейчас качается на торрент-сервере?",
            sendImmediately: true
        ),
        QuickCommand(
            id: "server_status",
            title: "Статус сервера",
            prompt: "Проверь состояние сервера: диск, память, сервисы.",
            sendImmediately: true
        ),
        QuickCommand(
            id: "shelf",
            title: "Что на полке?",
            prompt: "Что сейчас лежит на торрент-полке?",
            sendImmediately: true
        ),
        QuickCommand(
            id: "find_movie",
            title: "Найди фильм",
            prompt: "Найди на торрентах фильм: ",
            sendImmediately: false
        )
    ]
}
