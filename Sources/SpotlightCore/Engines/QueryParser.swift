import Foundation

public struct ViewSpecInfo: Hashable, Sendable {
    public let name: String
    public let title: String
    public let sfSymbol: String
}

public struct ParsedQuery: Equatable, Sendable {
    public let raw: String
    public let text: String
    public let filter: String
    public let isEmptyAfterFilter: Bool
}

public enum QueryParser {
    public static let filters: [String: String] = [
        "a": "app", "app": "app",
        "w": "window", "window": "window", "finestra": "window",
        "f": "file", "file": "file",
        "action": "action", "cmd": "action", "azione": "action", "comando": "action",
        "cb": "clipboard", "clipboard": "clipboard", "appunti": "clipboard",
        "web": "web", "search": "web", "cerca": "web", "url": "web",
        "calc": "calc", "calcola": "calc",
        "unit": "unit", "convert": "unit", "converti": "unit",
        "reminder": "reminder", "promemoria": "reminder",
        "calendar": "calendar", "event": "calendar", "calendario": "calendar", "evento": "calendar",
        "man": "tldr", "tldr": "tldr",
        "ai": "ai"
    ]

    public static let views: [String: ViewSpecInfo] = [
        "ports": ViewSpecInfo(name: "ports", title: "Porte in ascolto", sfSymbol: "network"),
        "ssh": ViewSpecInfo(name: "ssh", title: "Host SSH", sfSymbol: "terminal"),
        "docker": ViewSpecInfo(name: "docker", title: "Container Docker", sfSymbol: "shippingbox"),
        "services": ViewSpecInfo(name: "services", title: "Servizi e demoni", sfSymbol: "gearshape.2"),
        "mounts": ViewSpecInfo(name: "mounts", title: "Volumi montati", sfSymbol: "externaldrive"),
        "audio": ViewSpecInfo(name: "audio", title: "Dispositivi audio", sfSymbol: "speaker.wave.2"),
        "wifi": ViewSpecInfo(name: "wifi", title: "Reti Wi-Fi", sfSymbol: "wifi"),
        "bluetooth": ViewSpecInfo(name: "bluetooth", title: "Dispositivi Bluetooth", sfSymbol: "wave.3.right"),
        "top": ViewSpecInfo(name: "top", title: "Processi attivi", sfSymbol: "cpu")
    ]

    public static let aiView = ViewSpecInfo(name: "ai", title: "Chiedi all'AI", sfSymbol: "sparkles")

    public static let orderedViewNames = ["ports", "ssh", "docker", "services", "mounts", "audio", "wifi", "bluetooth", "top"]

    public static func isView(_ name: String) -> Bool {
        views[name] != nil
    }

    public static func viewDetails(_ name: String) -> ViewSpecInfo? {
        if name == "ai" { return aiView }
        return views[name]
    }

    public static func viewCompletions(_ value: String) -> [String] {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard text.range(of: #"^[a-z]+:?$"#, options: .regularExpression) != nil else { return [] }
        let prefix = text.hasSuffix(":") ? String(text.dropLast()) : text
        return (orderedViewNames + ["ai"]).filter { $0.hasPrefix(prefix) }
    }

    public static func parse(_ value: String) -> ParsedQuery {
        let raw = value.trimmingCharacters(in: .whitespacesAndNewlines)

        // Colon filter or view: `f: invoice`, `ports:`, `ai: hello`
        if let re = try? NSRegularExpression(pattern: #"^([a-z]+):\s*(.*)$"#, options: [.caseInsensitive]) {
            let ns = raw as NSString
            if let m = re.firstMatch(in: raw, range: NSRange(location: 0, length: ns.length)) {
                let alias = ns.substring(with: m.range(at: 1)).lowercased()
                if let mapped = filters[alias] ?? (isView(alias) ? alias : nil) {
                    let filtered = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
                    return ParsedQuery(raw: raw, text: filtered, filter: mapped, isEmptyAfterFilter: filtered.isEmpty)
                }
            }
        }

        // Legacy space-separated prefixes: `f invoice`, `cb ssh`, `appunti ssh`, `man tar`
        if let re = try? NSRegularExpression(pattern: #"^(f|file|files|cb|clip|clipboard|appunti|man|tldr)\s+(\S.*)$"#, options: [.caseInsensitive]) {
            let ns = raw as NSString
            if let m = re.firstMatch(in: raw, range: NSRange(location: 0, length: ns.length)) {
                let legacy = ns.substring(with: m.range(at: 1)).lowercased()
                let filter: String
                if let mapped = filters[legacy] {
                    filter = mapped
                } else if legacy == "files" {
                    filter = "file"
                } else {
                    filter = "clipboard"
                }
                let text = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
                return ParsedQuery(raw: raw, text: text, filter: filter, isEmptyAfterFilter: false)
            }
        }

        return ParsedQuery(raw: raw, text: raw, filter: "", isEmptyAfterFilter: false)
    }

    public static func firstSelectableIndex(rows: [SpotlightRow], query: String) -> Int {
        let typed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var first = -1
        var exactApp = -1
        var prefixApp = -1
        var answer = -1

        for (i, row) in rows.enumerated() {
            if row.kind == .noop { continue }
            if first < 0 {
                if row.kind != .view { return i }
                first = i
            }
            if row.resultType == .app {
                let title = row.title.lowercased()
                if exactApp < 0 && title == typed { exactApp = i }
                if prefixApp < 0 && title.hasPrefix(typed) { prefixApp = i }
            }
            if answer < 0 && (row.resultType == .intent || row.resultType == .app || row.resultType == .action) {
                answer = i
            }
        }

        if first < 0 { return 0 }
        let completions = viewCompletions(typed)
        if completions.count == 1 && completions[0] == typed { return first }
        if exactApp >= 0 { return exactApp }
        if completions.count == 1 { return prefixApp < 0 ? first : prefixApp }
        return answer >= 0 ? answer : first
    }

    public static func completionText(for row: SpotlightRow?) -> String {
        guard let row else { return "" }
        if row.kind == .view { return row.payload.query }
        if row.kind == .app || (row.kind == .file && row.payload.isDir) {
            return row.title
        }
        return ""
    }

    public static func contextKeys(for query: ParsedQuery) -> [String] {
        let cleaned = query.text.lowercased()
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let text = String(cleaned.prefix(200))
        guard text.count >= 2 else { return [] }
        let ns = query.filter.isEmpty ? "query:" : "filter:\(query.filter):"
        var out: [String] = []
        var prev = ""
        let chars = Array(text)
        for len in 2...chars.count {
            if out.count >= 127 { break }
            let prefix = String(chars[0..<len]).trimmingCharacters(in: .whitespaces)
            if prefix.count >= 2 && prefix != prev {
                out.append(ns + prefix)
                prev = prefix
            }
        }
        let full = ns + text
        if out.last != full { out.append(full) }
        return out
    }

    public static func contextKey(for query: ParsedQuery) -> String {
        contextKeys(for: query).last ?? ""
    }
}
