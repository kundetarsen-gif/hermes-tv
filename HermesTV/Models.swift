import Foundation

struct QuickCommand: Identifiable, Hashable {
    let id: String
    let title: String
    let cardTitle: String
    let prompt: String
    let sendImmediately: Bool
    let iconName: String
    let shelfIconName: String
    let subtitle: String
}

enum InterfaceMode: String, CaseIterable, Codable, Identifiable {
    case dialog
    case home
    case shelf

    var id: String { rawValue }

    var displayTitle: String {
        switch self {
        case .dialog:
            return "Диалог"
        case .home:
            return "Дом + ответ"
        case .shelf:
            return "Лента-пульт"
        }
    }

    var subtitle: String {
        switch self {
        case .dialog:
            return "Крупный чат с историей и быстрыми командами"
        case .home:
            return "Плитки действий и карточка последнего ответа"
        case .shelf:
            return "Витрина из четырёх сценариев в ряд"
        }
    }
}

enum TTSVoice: String, CaseIterable, Codable, Identifiable {
    case svetlana
    case dmitry

    var id: String { rawValue }

    var displayTitle: String {
        switch self {
        case .svetlana:
            return "Светлана"
        case .dmitry:
            return "Дмитрий"
        }
    }
}

enum HomeFocusTarget: Hashable {
    case ask
    case downloading
    case findMovie
    case shelf
    case serverStatus
    case repeatSpeech
    case openDialog
    case bottomBar
}

enum ShelfFocusTarget: Hashable {
    case findMovie
    case downloading
    case shelf
    case serverStatus
    case askBar
    case recentAnswer
    case repeatSpeech
}

enum ConnectionState: String, Equatable {
    case idle
    case connecting
    case connected
    case reconnecting
    case failed

    var displayTitle: String {
        switch self {
        case .idle, .failed:
            return "нет связи"
        case .connecting:
            return "подключение…"
        case .connected:
            return "на связи"
        case .reconnecting:
            return "переподключение…"
        }
    }
}

enum AvatarState: String, Equatable {
    case idle
    case thinking
    case speaking

    init(rawOrIdle raw: String) {
        switch raw.lowercased() {
        case "thinking":
            self = .thinking
        case "speaking":
            self = .speaking
        default:
            self = .idle
        }
    }
}

enum MessageRole: String, Codable, Equatable {
    case user
    case assistant
    case error
}

struct ChatMessage: Identifiable, Codable, Equatable {
    let id: String
    let role: MessageRole
    var text: String
    var isFinal: Bool
    let date: Date
}

struct MessageChunk: Equatable {
    let index: Int
    let total: Int
}

struct IncomingMessageFrame: Equatable {
    let id: String
    let text: String
    let chunk: MessageChunk?
    let isFinal: Bool
    let isEdit: Bool
}

enum PromptKind: String, Equatable {
    case execApproval = "exec_approval"
    case slashConfirm = "slash_confirm"
    case clarify = "clarify"
    case unknown = "unknown"

    init(raw: String) {
        switch raw.lowercased() {
        case PromptKind.execApproval.rawValue:
            self = .execApproval
        case PromptKind.slashConfirm.rawValue:
            self = .slashConfirm
        case PromptKind.clarify.rawValue:
            self = .clarify
        default:
            self = .unknown
        }
    }

    var title: String {
        switch self {
        case .execApproval:
            return "Подтверждение команды"
        case .slashConfirm:
            return "Подтверждение действия"
        case .clarify:
            return "Уточнение"
        case .unknown:
            return "Запрос"
        }
    }
}

enum PromptOptionStyle: String, Equatable {
    case primary
    case danger
    case normal

    init(raw: String?) {
        switch raw?.lowercased() {
        case "primary":
            self = .primary
        case "danger":
            self = .danger
        default:
            self = .normal
        }
    }
}

struct PromptOption: Identifiable, Equatable {
    let id: String
    let label: String
    let style: PromptOptionStyle
}

struct PromptCard: Identifiable, Equatable {
    let id: String
    let kind: PromptKind
    let text: String
    let options: [PromptOption]
    let command: String?
    let description: String?
    let session: String
    let timeoutSeconds: Int
    let receivedAt: Date

    func remainingSeconds(at now: Date) -> Int {
        max(0, timeoutSeconds - Int(now.timeIntervalSince(receivedAt)))
    }
}

struct ReadyInfo: Equatable {
    let version: Int
    let session: String
    let deviceId: String
    let deviceName: String
    let maxTextChars: Int
}
