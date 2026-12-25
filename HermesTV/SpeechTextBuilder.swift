import Foundation

enum SpeechTextBuilder {
    private static let maxSpeechLength = 300
    private static let fallbackMaxSpeechLength = 240
    private static let maxSpeechSentences = 3

    private static let technicalMarkers: [String] = [
        "torrserver",
        "qbittorrent",
        "hd1",
        "dlna",
        "webdav",
        "magnet",
        "shelf.py",
        "polka.py",
        "localhost",
        "192.168.",
        "/home/",
        "/srv/",
        "http://",
        "https://",
        "json",
        "скрипт",
        "порт"
    ]

    // MARK: - Текст для серверного TTS

    static func speechText(from fullText: String) -> String {
        let withoutBlocks = stripBlocksAndTables(fullText)
        let rawSentences = splitIntoSentences(withoutBlocks)
        guard !rawSentences.isEmpty else { return "" }

        let filtered = rawSentences
            .filter { !isTechnical($0) }
            .map { cleanSentence($0) }
            .filter { !$0.isEmpty }

        if !filtered.isEmpty {
            return takeLeadingSentences(
                filtered,
                maxSentences: maxSpeechSentences,
                maxLength: maxSpeechLength
            )
        }

        let fallbackCleaned = rawSentences
            .map { cleanSentence($0) }
            .first { !$0.isEmpty }

        guard let first = fallbackCleaned else { return "" }
        return truncateAtWordBoundary(first, maxLength: fallbackMaxSpeechLength)
    }

    // MARK: - Текст для карточек на экране (без отбрасывания деталей)

    static func homeCardSections(from fullText: String) -> (headline: String, remainder: String?) {
        let trimmed = fullText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ("", nil) }

        let sentences = splitIntoSentences(trimmed)
        if sentences.count <= 1 {
            return (trimmed, nil)
        }

        let maxHeadlineLength = 210
        var headlineParts: [String] = []
        var consumedCount = 0

        for sentence in sentences {
            guard headlineParts.count < 3 else { break }
            let candidate = headlineParts.isEmpty
                ? sentence
                : headlineParts.joined(separator: " ") + " " + sentence
            if !headlineParts.isEmpty && candidate.count > maxHeadlineLength {
                break
            }
            headlineParts.append(sentence)
            consumedCount += 1
        }

        let headline = headlineParts.joined(separator: " ")
        let remaining = sentences.dropFirst(consumedCount)
        if remaining.isEmpty {
            return (headline, nil)
        }
        let remainderText = remaining.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        return (headline, remainderText.isEmpty ? nil : remainderText)
    }

    static func singleLinePreview(from fullText: String, maxLength: Int = 150) -> String {
        let collapsed = fullText
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard collapsed.count > maxLength else { return collapsed }
        let truncated = truncateAtWordBoundary(collapsed, maxLength: maxLength)
        return truncated.isEmpty ? collapsed : truncated + "…"
    }

    // MARK: - Разбор и очистка

    private static func stripBlocksAndTables(_ text: String) -> String {
        var result = replacingRegex(
            in: text,
            pattern: "```[\\s\\S]*?```",
            with: "\n"
        )

        let lines = result.components(separatedBy: .newlines)
        let filteredLines = lines.filter { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("|") && trimmed.hasSuffix("|") {
                return false
            }
            if matchesRegex(in: trimmed, pattern: "^\\|?[\\s:-]+\\|[\\s|:-]*$") {
                return false
            }
            return true
        }
        result = filteredLines.joined(separator: "\n")

        // Заменяем markdown-ссылки [текст](url) на текст ссылки.
        result = replacingRegex(
            in: result,
            pattern: "\\[([^\\]]+)\\]\\([^\\)]+\\)",
            with: "$1"
        )
        return result
    }

    private static func splitIntoSentences(_ text: String) -> [String] {
        var sentences: [String] = []
        let lines = text.components(separatedBy: .newlines)

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }

            let parts = splitLineByPunctuation(line)
            for part in parts {
                let trimmed = part.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty {
                    sentences.append(trimmed)
                }
            }
        }
        return sentences
    }

    private static func splitLineByPunctuation(_ line: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "[.!?…]+(?=\\s+|$)") else {
            return [line]
        }
        let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
        let matches = regex.matches(in: line, range: nsRange)
        guard !matches.isEmpty else { return [line] }

        var parts: [String] = []
        var cursor = line.startIndex

        for match in matches {
            guard let matchRange = Range(match.range, in: line) else { continue }
            let segment = String(line[cursor..<matchRange.upperBound])
            let trimmed = segment.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty {
                parts.append(trimmed)
            }
            cursor = matchRange.upperBound
        }

        if cursor < line.endIndex {
            let tail = String(line[cursor...]).trimmingCharacters(in: .whitespaces)
            if !tail.isEmpty {
                parts.append(tail)
            }
        }
        return parts
    }

    private static func isTechnical(_ rawSentence: String) -> Bool {
        let trimmed = stripLeadingStructureMarkers(rawSentence)
        let lower = trimmed.lowercased()

        if trimmed.hasPrefix("/") {
            return true
        }
        if lower.contains("://") {
            return true
        }
        for marker in technicalMarkers where lower.contains(marker) {
            return true
        }
        if matchesRegex(in: lower, pattern: "(?:^|[^a-zа-яё0-9])api(?:$|[^a-zа-яё0-9])") {
            return true
        }
        return false
    }

    private static func cleanSentence(_ rawSentence: String) -> String {
        var text = stripLeadingStructureMarkers(rawSentence)

        // Inline-код и голые URL.
        text = replacingRegex(in: text, pattern: "`[^`]*`", with: "")
        text = replacingRegex(in: text, pattern: "https?://\\S+", with: "")
        text = replacingRegex(in: text, pattern: "\\bwww\\.\\S+", with: "")

        // Маркеры форматирования markdown.
        text = text.replacingOccurrences(of: "**", with: "")
        text = text.replacingOccurrences(of: "__", with: "")
        text = text.replacingOccurrences(of: "~~", with: "")
        text = text.replacingOccurrences(of: "*", with: "")
        text = text.replacingOccurrences(of: "_", with: "")
        text = text.replacingOccurrences(of: "`", with: "")

        // Удаляем эмодзи, не затрагивая ASCII-цифры и пунктуацию.
        text = stripEmojis(text)

        // Повторяем снятие структурных префиксов на случай комбинаций вида "**- пункт**".
        text = stripLeadingStructureMarkers(text)

        // Схлопываем пробелы.
        text = replacingRegex(in: text, pattern: "\\s+", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Убираем одиночные висячие знаки, оставшиеся после удаления кода/ссылок.
        if text.rangeOfCharacter(from: .alphanumerics) == nil {
            return ""
        }
        return text
    }

    private static func stripLeadingStructureMarkers(_ text: String) -> String {
        var value = text.trimmingCharacters(in: .whitespaces)
        value = replacingRegex(in: value, pattern: "^(?:#+\\s+|\\>+\\s+)+", with: "")
        value = replacingRegex(in: value, pattern: "^(?:[-*•–—]\\s+|\\d+[.)]\\s+)", with: "")
        return value.trimmingCharacters(in: .whitespaces)
    }

    private static func stripEmojis(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        scalars.reserveCapacity(text.unicodeScalars.count)

        for scalar in text.unicodeScalars {
            let props = scalar.properties
            let isEmojiLike = props.isEmojiPresentation
                || (scalar.value >= 0x2600 && props.isEmoji)
                || scalar.value == 0xFE0F
                || scalar.value == 0x200D
            if !isEmojiLike {
                scalars.append(scalar)
            }
        }
        return String(scalars)
    }

    private static func takeLeadingSentences(
        _ sentences: [String],
        maxSentences: Int,
        maxLength: Int
    ) -> String {
        guard let first = sentences.first else { return "" }
        if first.count > maxLength {
            return truncateAtWordBoundary(first, maxLength: maxLength)
        }

        var selected: [String] = [first]
        var totalLength = first.count

        for sentence in sentences.dropFirst() {
            guard selected.count < maxSentences else { break }
            let nextLength = totalLength + 1 + sentence.count
            if nextLength > maxLength {
                break
            }
            selected.append(sentence)
            totalLength = nextLength
        }

        return selected.joined(separator: " ")
    }

    private static func truncateAtWordBoundary(_ text: String, maxLength: Int) -> String {
        guard text.count > maxLength else { return text }
        let limitIndex = text.index(text.startIndex, offsetBy: maxLength)
        let prefix = String(text[..<limitIndex])
        if let lastSpace = prefix.lastIndex(of: " "), lastSpace > prefix.startIndex {
            return String(prefix[..<lastSpace])
                .trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ",;:-—")))
        }
        return prefix.trimmingCharacters(in: .whitespaces)
    }

    private static func replacingRegex(in text: String, pattern: String, with template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return text
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: template)
    }

    private static func matchesRegex(in text: String, pattern: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return false
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.firstMatch(in: text, options: [], range: range) != nil
    }
}
