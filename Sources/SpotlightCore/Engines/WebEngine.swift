import Foundation

public struct SearchEngineSpec: Hashable, Sendable {
    public let key: String
    public let name: String
    public let urlTemplate: String
    public let sfSymbol: String
}

public struct WebBangMatch: Equatable, Sendable {
    public let key: String
    public let engine: SearchEngineSpec
    public let query: String
}

public struct TranslationTarget: Equatable, Sendable {
    public let text: String
    public let code: String
    public let name: String
}

public enum WebEngine {
    public static let defaultEngineKey = "g"

    public static let orderedEngines: [SearchEngineSpec] = [
        SearchEngineSpec(key: "g", name: "Google", urlTemplate: "https://www.google.com/search?q=%s", sfSymbol: "magnifyingglass"),
        SearchEngineSpec(key: "gg", name: "Google", urlTemplate: "https://www.google.com/search?q=%s", sfSymbol: "magnifyingglass"),
        SearchEngineSpec(key: "google", name: "Google", urlTemplate: "https://www.google.com/search?q=%s", sfSymbol: "magnifyingglass"),
        SearchEngineSpec(key: "ddg", name: "DuckDuckGo", urlTemplate: "https://duckduckgo.com/?q=%s", sfSymbol: "globe"),
        SearchEngineSpec(key: "kagi", name: "Kagi", urlTemplate: "https://kagi.com/search?q=%s", sfSymbol: "sparkles"),
        SearchEngineSpec(key: "yt", name: "YouTube", urlTemplate: "https://www.youtube.com/results?search_query=%s", sfSymbol: "play.rectangle.fill"),
        SearchEngineSpec(key: "gh", name: "GitHub", urlTemplate: "https://github.com/search?q=%s", sfSymbol: "chevron.left.forwardslash.chevron.right"),
        SearchEngineSpec(key: "w", name: "Wikipedia", urlTemplate: "https://en.wikipedia.org/w/index.php?search=%s", sfSymbol: "book.closed"),
        SearchEngineSpec(key: "wde", name: "Wikipedia (de)", urlTemplate: "https://de.wikipedia.org/w/index.php?search=%s", sfSymbol: "book.closed"),
        SearchEngineSpec(key: "wit", name: "Wikipedia (it)", urlTemplate: "https://it.wikipedia.org/w/index.php?search=%s", sfSymbol: "book.closed"),
        SearchEngineSpec(key: "brew", name: "Homebrew", urlTemplate: "https://formulae.brew.sh/formula/%s", sfSymbol: "shippingbox"),
        SearchEngineSpec(key: "apple", name: "Apple Developer", urlTemplate: "https://developer.apple.com/search/?q=%s", sfSymbol: "hammer"),
        SearchEngineSpec(key: "so", name: "Stack Overflow", urlTemplate: "https://stackoverflow.com/search?q=%s", sfSymbol: "questionmark.circle"),
        SearchEngineSpec(key: "mdn", name: "MDN", urlTemplate: "https://developer.mozilla.org/en-US/search?q=%s", sfSymbol: "doc.text.magnifyingglass"),
        SearchEngineSpec(key: "npm", name: "npm", urlTemplate: "https://www.npmjs.com/search?q=%s", sfSymbol: "shippingbox.fill"),
        SearchEngineSpec(key: "crates", name: "crates.io", urlTemplate: "https://crates.io/search?q=%s", sfSymbol: "cube.box"),
        SearchEngineSpec(key: "docker", name: "Docker Hub", urlTemplate: "https://hub.docker.com/search?q=%s", sfSymbol: "shippingbox"),
        SearchEngineSpec(key: "maps", name: "Google Maps", urlTemplate: "https://www.google.com/maps/search/%s", sfSymbol: "map"),
        SearchEngineSpec(key: "amaps", name: "Apple Maps", urlTemplate: "https://maps.apple.com/?q=%s", sfSymbol: "map.fill"),
        SearchEngineSpec(key: "tr", name: "DeepL", urlTemplate: "https://www.deepl.com/translator#en/de/%s", sfSymbol: "character.book.closed"),
        SearchEngineSpec(key: "img", name: "Google Images", urlTemplate: "https://www.google.com/search?tbm=isch&q=%s", sfSymbol: "photo"),
        SearchEngineSpec(key: "hn", name: "Hacker News", urlTemplate: "https://hn.algolia.com/?q=%s", sfSymbol: "newspaper")
    ]

    public static let enginesByKey: [String: SearchEngineSpec] = Dictionary(
        uniqueKeysWithValues: orderedEngines.map { ($0.key, $0) }
    )

    public static var engineOptions: [(value: String, label: String)] {
        var seen: Set<String> = []
        var out: [(String, String)] = []
        for e in orderedEngines where seen.insert(e.name).inserted {
            out.append((e.key, e.name))
        }
        return out
    }

    public static func lookupEngine(_ key: String) -> SearchEngineSpec {
        enginesByKey[key] ?? enginesByKey[defaultEngineKey]!
    }

    public static func bang(_ text: String) -> WebBangMatch? {
        guard let re = try? NSRegularExpression(pattern: #"^([a-z]{1,8})\s+(\S.*)$"#, options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        guard let m = re.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        let key = ns.substring(with: m.range(at: 1)).lowercased()
        guard let engine = enginesByKey[key] else { return nil }
        let query = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
        return WebBangMatch(key: key, engine: engine, query: query)
    }

    public static func isSpotifyJamURL(_ url: String) -> Bool {
        let lower = url.lowercased()
        return lower.range(of: #"^https://spotify\.link/[^\s?#]+(?:[?#]\S*)?$"#, options: .regularExpression) != nil
            || lower.range(of: #"^https://open\.spotify\.com/socialsession/[a-z0-9]{8,64}(?:[?#]\S*)?$"#, options: .regularExpression) != nil
    }

    public static func detectURL(_ text: String) -> String? {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return nil }

        if s.range(of: #"^(https?|ftp)://\S+$"#, options: [.regularExpression, .caseInsensitive]) != nil { return s }
        if s.range(of: #"^(mailto|magnet|tel):\S+$"#, options: [.regularExpression, .caseInsensitive]) != nil { return s }
        if s.range(of: #"^[\w.+-]+@[\w-]+\.[a-z]{2,}$"#, options: [.regularExpression, .caseInsensitive]) != nil { return "mailto:\(s)" }
        if s.range(of: #"^localhost(:\d+)?(/\S*)?$"#, options: [.regularExpression, .caseInsensitive]) != nil { return "http://\(s)" }
        if s.range(of: #"^(\d{1,3}\.){3}\d{1,3}(:\d+)?(/\S*)?$"#, options: .regularExpression) != nil { return "http://\(s)" }
        if s.range(of: #"^www\."#, options: [.regularExpression, .caseInsensitive]) != nil { return "https://\(s)" }

        let commonTLDs = #"\.(com|org|net|io|dev|de|co|uk|eu|app|sh|gg|ai|me|info|xyz|to|tv|so|rs|it|fr|es|nl|ch|at|se|no|pl|cz|jp|cn|us|ca|au|in|br|edu|gov|mil|int|local|test)(/|$|:)"#
        if s.range(of: commonTLDs, options: [.regularExpression, .caseInsensitive]) != nil,
           s.range(of: #"^[\w-]+(\.[\w-]+)+(:\d+)?(/\S*)?$"#, options: [.regularExpression, .caseInsensitive]) != nil {
            return "https://\(s)"
        }
        return nil
    }

    private static let languages: [(code: String, name: String, extras: [String])] = [
        ("ar", "Arabo", ["arabic"]), ("bg", "Bulgaro", ["bulgarian"]), ("cs", "Ceco", ["czech"]),
        ("da", "Danese", ["danish"]), ("de", "Tedesco", ["german", "deutsch"]), ("el", "Greco", ["greek"]),
        ("en", "Inglese", ["english"]), ("es", "Spagnolo", ["spanish"]), ("et", "Estone", ["estonian"]),
        ("fi", "Finlandese", ["finnish"]), ("fr", "Francese", ["french"]), ("he", "Ebraico", ["hebrew"]),
        ("hu", "Ungherese", ["hungarian"]), ("id", "Indonesiano", ["indonesian"]), ("it", "Italiano", ["italian"]),
        ("ja", "Giapponese", ["japanese"]), ("ka", "Georgiano", ["georgian"]), ("ko", "Coreano", ["korean"]),
        ("lt", "Lituano", ["lithuanian"]), ("lv", "Lettone", ["latvian"]), ("nb", "Norvegese", ["norwegian", "no"]),
        ("nl", "Olandese", ["dutch"]), ("pl", "Polacco", ["polish"]), ("pt", "Portoghese", ["portuguese"]),
        ("pt-br", "Portoghese (Brasiliano)", ["brazilian", "brasiliano"]), ("ro", "Romeno", ["romanian"]),
        ("ru", "Russo", ["russian"]), ("sk", "Slovacco", ["slovak"]), ("sl", "Sloveno", ["slovenian"]),
        ("sv", "Svedese", ["swedish"]), ("tr", "Turco", ["turkish"]), ("uk", "Ucraino", ["ukrainian"]),
        ("vi", "Vietnamita", ["vietnamese"]), ("zh", "Cinese", ["chinese", "mandarin"]), ("zh-hant", "Cinese (tradizionale)", ["chinese-traditional"])
    ]

    private static let langByWord: [String: (code: String, name: String)] = {
        var map: [String: (String, String)] = [:]
        for l in languages {
            map[l.code] = (l.code, l.name)
            map[l.name.lowercased()] = (l.code, l.name)
            for ex in l.extras { map[ex] = (l.code, l.name) }
        }
        return map
    }()

    public static func translation(_ text: String) -> TranslationTarget? {
        guard let re = try? NSRegularExpression(pattern: #"^(.*\S)\s+(?:to|in|into)\s+([a-z][a-z-]{1,11})$"#, options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        guard let m = re.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        let word = ns.substring(with: m.range(at: 2)).lowercased()
        guard let lang = langByWord[word] else { return nil }
        return TranslationTarget(text: ns.substring(with: m.range(at: 1)), code: lang.code, name: lang.name)
    }

    public static func searchURL(query: String, engineKey: String) -> String {
        let template = lookupEngine(engineKey).urlTemplate
        if engineKey == "tr", let target = translation(query) {
            let source = target.code == "en" ? "de" : "en"
            let rewritten = template.replacingOccurrences(
                of: #"#[a-z-]+/[a-z-]+/"#,
                with: "#\(source)/\(target.code)/",
                options: .regularExpression
            )
            return fill(rewritten, query: target.text)
        }
        return fill(template, query: query)
    }

    private static func fill(_ template: String, query: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?#")
        let encoded = query.addingPercentEncoding(withAllowedCharacters: allowed) ?? query
        return template.replacingOccurrences(of: "%s", with: encoded)
    }

    /// Fetch bounded autocomplete suggestions (Google or Kagi). Opt-in only.
    public static func fetchSuggestions(query: String, engineKey: String, limit: Int) async -> [String] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 200, limit > 0 else { return [] }
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?#")
        guard let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: allowed) else { return [] }

        let urlString: String
        if engineKey == "kagi" {
            urlString = "https://kagi.com/api/autosuggest?q=\(encoded)"
        } else {
            urlString = "https://suggestqueries.google.com/complete/search?client=firefox&q=\(encoded)"
        }
        guard let url = URL(string: urlString) else { return [] }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 2.5
        config.timeoutIntervalForResource = 3.0
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }

        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200, data.count <= 64 * 1024 else { return [] }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [Any],
                  json.count >= 2,
                  let list = json[1] as? [String] else { return [] }
            return Array(list.filter { !$0.isEmpty && $0.count <= 200 }.prefix(limit))
        } catch {
            return []
        }
    }
}
