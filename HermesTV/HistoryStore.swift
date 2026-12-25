import Foundation

final class HistoryStore {
    private let fileManager = FileManager.default
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let maxCount: Int

    init(maxCount: Int = AppConfig.maxHistoryCount) {
        self.maxCount = maxCount

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    private var historyFileURL: URL? {
        guard let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return appSupport
            .appendingPathComponent("HermesTV", isDirectory: true)
            .appendingPathComponent("history.json", isDirectory: false)
    }

    func load() -> [ChatMessage] {
        guard let url = historyFileURL,
              fileManager.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let messages = try? decoder.decode([ChatMessage].self, from: data) else {
            return []
        }
        if messages.count > maxCount {
            return Array(messages.suffix(maxCount))
        }
        return messages
    }

    func save(_ messages: [ChatMessage]) {
        guard let url = historyFileURL else { return }
        let directory = url.deletingLastPathComponent()
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            let trimmed = messages.count > maxCount ? Array(messages.suffix(maxCount)) : messages
            let data = try encoder.encode(trimmed)
            try data.write(to: url, options: .atomic)
        } catch {
            // Ошибка записи локальной истории не должна нарушать работу чата.
        }
    }

    func clear() {
        guard let url = historyFileURL,
              fileManager.fileExists(atPath: url.path) else {
            return
        }
        try? fileManager.removeItem(at: url)
    }
}
