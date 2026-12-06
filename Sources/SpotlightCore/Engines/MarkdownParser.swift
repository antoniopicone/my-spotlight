import Foundation

public enum MarkdownBlock: Identifiable, Equatable, Sendable {
    case prose(id: Int, text: String)
    case code(id: Int, language: String, text: String)

    public var id: Int {
        switch self {
        case .prose(let id, _): return id
        case .code(let id, _, _): return id
        }
    }
}

public enum MarkdownParser {
    public static func split(_ value: String) -> [MarkdownBlock] {
        let normalized = value.replacingOccurrences(of: "\r\n", with: "\n")
        var blocks: [MarkdownBlock] = []
        var nextId = 0

        func addProse(_ raw: String) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            let spaced = trimmed
                .replacingOccurrences(of: #"([^\n])\n(?=#{1,6}[ \t])"#, with: "$1\n\n", options: .regularExpression)
                .replacingOccurrences(of: #"(^#{1,6}[^\n]*)\n(?=\S)"#, with: "$1\n\n", options: .regularExpression)
            let parts = spaced.components(separatedBy: "\n\n")
            for p in parts {
                let t = p.trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty {
                    blocks.append(.prose(id: nextId, text: t))
                    nextId += 1
                }
            }
        }

        guard let re = try? NSRegularExpression(
            pattern: #"^```([^\n]*)\n([\s\S]*?)\n```[ \t]*(?=\n|$)"#,
            options: [.anchorsMatchLines]
        ) else {
            addProse(normalized)
            return blocks
        }

        let ns = normalized as NSString
        let matches = re.matches(in: normalized, range: NSRange(location: 0, length: ns.length))
        var cursor = 0
        for m in matches {
            if m.range.location > cursor {
                addProse(ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor)))
            }
            let lang = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
            let code = ns.substring(with: m.range(at: 2))
            blocks.append(.code(id: nextId, language: lang.isEmpty ? "code" : lang, text: code))
            nextId += 1
            cursor = m.range.location + m.range.length
        }
        if cursor < ns.length {
            addProse(ns.substring(from: cursor))
        }
        return blocks
    }
}
