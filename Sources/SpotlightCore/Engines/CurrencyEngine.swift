import Foundation

public struct CurrencyPair: Hashable, Sendable {
    public let base: String
    public let quote: String
    public var key: String { "\(base)/\(quote)" }
}

public indirect enum CurrencyExprNode: Sendable {
    case money(Double, String)
    case number(Double)
    case unary(String, CurrencyExprNode)
    case binary(String, CurrencyExprNode, CurrencyExprNode)

    var isMoney: Bool {
        switch self {
        case .money: return true
        case .number: return false
        case .unary(_, let child): return child.isMoney
        case .binary(_, let lhs, let rhs): return lhs.isMoney || rhs.isMoney
        }
    }
}

public struct CurrencyQuery: Sendable {
    public let amount: Double?
    public let base: String
    public let quote: String
    public let pairs: [CurrencyPair]
    public let key: String
    public let expression: CurrencyExprNode?
    public let source: String
}

public struct ExchangeRate: Codable, Sendable {
    public let base: String
    public let quote: String
    public let rate: Double
    public let date: String
    public let fetchedAt: TimeInterval
}

public struct CurrencyResult: Sendable {
    public let text: String
    public let detail: String
    public let copyText: String
    public let relatedQuotes: [String]
}

public enum CurrencyEngine {
    public static let codes: Set<String> = Set(
        ("AED AFN ALL AMD ANG AOA ARS AUD AWG AZN BAM BBD BDT BHD BIF BMD BND BOB "
        + "BRL BSD BTN BWP BYN BZD CAD CDF CHF CLP CMD CNH CNY COP CRC CUP CVE CZK DJF DKK "
        + "DOP DZD EGP ERN ETB EUR FJD FKP GBP GEL GGP GHS GIP GMD GNF GTQ GYD HKD HNL "
        + "HTG HUF IDR ILS IMP INR IQD IRR ISK JEP JMD JOD JPY KES KGS KHR KMF KPW KRW "
        + "KWD KYD KZT LAK LBP LKR LRD LSL LYD MAD MDL MGA MKD MMK MNT MOP MRO MRU MUR "
        + "MVR MWK MXN MYR MZN NAD NGN NIO NOK NPR NZD OMR PAB PEN PGK PHP PKR PLN PYG "
        + "QAR RON RSD RUB RWF SAR SBD SCR SDG SEK SGD SHP SLE SOS SRD SSP STN SVC SYP "
        + "SZL THB TJS TMT TND TOP TRY TTD TWD TZS UAH UGX USD UYU UZS VES VND VUV WST "
        + "XAF XAG XAU XCD XCG XDR XOF XPD XPF XPT YER ZAR ZMW ZWG").split(separator: " ").map(String.init)
    )

    public static let aliases: [String: String] = [
        "$": "USD", "us$": "USD", "dollar": "USD", "dollars": "USD", "dollaro": "USD", "dollari": "USD",
        "€": "EUR", "euro": "EUR", "euros": "EUR",
        "£": "GBP", "pound": "GBP", "pounds": "GBP", "sterling": "GBP", "sterlina": "GBP", "sterline": "GBP",
        "franco": "CHF", "franchi": "CHF",
        "yen": "JPY", "yuan": "CNY"
    ]

    public static let ttl: TimeInterval = 24 * 60 * 60
    public static let previewCurrencies = ["USD", "EUR", "GBP", "CHF", "JPY", "CAD", "AUD", "CNY"]

    public static func code(_ text: String) -> String? {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let alias = aliases[s] { return alias }
        let upper = s.uppercased()
        return codes.contains(upper) ? upper : nil
    }

    public static func defaultCode(_ value: String) -> String? {
        let upper = value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return codes.contains(upper) ? upper : nil
    }

    public static func parse(_ text: String, defaultCurrency: String = "") -> CurrencyQuery? {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.count <= 512 else { return nil }

        let split = matchSplit(s)
        let quote = split != nil ? code(split!.right) : defaultCode(defaultCurrency)
        guard let targetQuote = quote else {
            return parseExpression(s, defaultCurrency: defaultCurrency)
        }

        let left = split?.left.trimmingCharacters(in: .whitespacesAndNewlines) ?? s
        if let (amount, rawUnit) = matchAmountUnit(left) {
            if let base = code(rawUnit), amount.isFinite {
                // Shorthand guard against lowercase everyday words ("cup", "try", "pound")
                if split == nil {
                    let isThreeLetters = rawUnit.count == 3 && rawUnit.allSatisfy(\.isLetter)
                    if isThreeLetters && rawUnit != rawUnit.uppercased() && aliases[rawUnit.lowercased()] == nil {
                        return nil
                    }
                    let lower = rawUnit.lowercased()
                    if lower == "pound" || lower == "pounds" { return nil }
                }
                let pair = CurrencyPair(base: base, quote: targetQuote)
                return CurrencyQuery(
                    amount: amount,
                    base: base,
                    quote: targetQuote,
                    pairs: [pair],
                    key: pair.key,
                    expression: nil,
                    source: left
                )
            }
        } else if let (symbol, amount) = matchPrefixSymbolAmount(left) {
            if let base = code(symbol), amount.isFinite {
                let pair = CurrencyPair(base: base, quote: targetQuote)
                return CurrencyQuery(
                    amount: amount,
                    base: base,
                    quote: targetQuote,
                    pairs: [pair],
                    key: pair.key,
                    expression: nil,
                    source: left
                )
            }
        }
        return parseExpression(s, defaultCurrency: defaultCurrency)
    }

    private enum ExprToken {
        case money(Double, String)
        case number(Double)
        case op(Character)
    }

    private static func parseExpression(_ text: String, defaultCurrency: String) -> CurrencyQuery? {
        let split = matchSplit(text)
        let source = split?.left.trimmingCharacters(in: .whitespacesAndNewlines) ?? text
        let explicitQuote = split != nil ? code(split!.right) : defaultCode(defaultCurrency)
        if split != nil && explicitQuote == nil { return nil }

        var tokens: [ExprToken] = []
        var bases: [String] = []
        var idx = source.startIndex

        while idx < source.endIndex {
            let rest = String(source[idx...])
            if rest.first?.isWhitespace == true {
                idx = source.index(after: idx)
                continue
            }
            if let (len, sym, val) = matchLeadingSymbolAmount(rest) {
                guard let base = code(sym), val.isFinite else { return nil }
                tokens.append(.money(val, base))
                bases.append(base)
                idx = source.index(idx, offsetBy: len)
                continue
            }
            if let (len, val, unit) = matchLeadingAmountOptionalUnit(rest) {
                guard val.isFinite else { return nil }
                if let u = unit {
                    guard let base = code(u) else { return nil }
                    if split == nil {
                        let isThreeLetters = u.count == 3 && u.allSatisfy(\.isLetter)
                        if isThreeLetters && u != u.uppercased() && aliases[u.lowercased()] == nil { return nil }
                        let lower = u.lowercased()
                        if lower == "pound" || lower == "pounds" { return nil }
                    }
                    tokens.append(.money(val, base))
                    bases.append(base)
                } else {
                    tokens.append(.number(val))
                }
                idx = source.index(idx, offsetBy: len)
                continue
            }
            let ch = source[idx]
            guard "+-*/()".contains(ch) else { return nil }
            tokens.append(.op(ch))
            idx = source.index(after: idx)
        }

        guard tokens.count <= 128, !bases.isEmpty else { return nil }
        let inferred = explicitQuote == nil
        let quote = explicitQuote ?? bases[0]

        var pos = 0
        func parseExpr() -> CurrencyExprNode? {
            guard var left = parseTerm() else { return nil }
            while pos < tokens.count, case .op(let op) = tokens[pos], op == "+" || op == "-" {
                pos += 1
                guard let right = parseTerm(), left.isMoney == right.isMoney else { return nil }
                left = .binary(String(op), left, right)
            }
            return left
        }
        func parseTerm() -> CurrencyExprNode? {
            guard var left = parseUnary() else { return nil }
            while pos < tokens.count, case .op(let op) = tokens[pos], op == "*" || op == "/" {
                pos += 1
                guard let right = parseUnary() else { return nil }
                if op == "*" && left.isMoney && right.isMoney { return nil }
                if op == "/" && right.isMoney { return nil }
                left = .binary(String(op), left, right)
            }
            return left
        }
        func parseUnary() -> CurrencyExprNode? {
            guard pos < tokens.count else { return nil }
            switch tokens[pos] {
            case .op(let op) where op == "+" || op == "-":
                pos += 1
                guard let child = parseUnary() else { return nil }
                return .unary(String(op), child)
            case .op("("):
                pos += 1
                guard let inner = parseExpr(), pos < tokens.count, case .op(")") = tokens[pos] else { return nil }
                pos += 1
                return inner
            case .money(let v, let b):
                pos += 1
                return .money(v, b)
            case .number(let v):
                pos += 1
                return .number(v)
            default:
                return nil
            }
        }

        guard let tree = parseExpr(), tree.isMoney, pos == tokens.count else { return nil }
        if inferred {
            var top = tree
            while case .unary(_, let child) = top { top = child }
            guard case .binary = top else { return nil }
        }
        guard evaluate(tree, rateLookup: { _ in 1.0 }).isFinite else { return nil }

        var required: [CurrencyPair] = []
        var seen: Set<String> = []
        for b in bases {
            let p = CurrencyPair(base: b, quote: quote)
            if seen.insert(p.key).inserted {
                required.append(p)
            }
        }
        let key = required.map(\.key).sorted().joined(separator: "|")
        return CurrencyQuery(
            amount: nil,
            base: bases[0],
            quote: quote,
            pairs: required,
            key: key,
            expression: tree,
            source: source
        )
    }

    public static func evaluate(_ node: CurrencyExprNode, rateLookup: (String) -> Double) -> Double {
        switch node {
        case .money(let v, let base): return v * rateLookup(base)
        case .number(let v): return v
        case .unary(let op, let child):
            let val = evaluate(child, rateLookup: rateLookup)
            return op == "-" ? -val : val
        case .binary(let op, let lhs, let rhs):
            let a = evaluate(lhs, rateLookup: rateLookup)
            let b = evaluate(rhs, rateLookup: rateLookup)
            switch op {
            case "+": return a + b
            case "-": return a - b
            case "*": return a * b
            default: return b == 0 ? .nan : a / b
            }
        }
    }

    public static func result(
        for query: CurrencyQuery,
        rates: [String: ExchangeRate],
        now: TimeInterval = Date().timeIntervalSince1970
    ) -> CurrencyResult? {
        if let expr = query.expression {
            var dates: [String] = []
            var stale = false
            let val = evaluate(expr) { base in
                if base == query.quote { return 1.0 }
                guard let r = rates["\(base)/\(query.quote)"] else { return .nan }
                if !dates.contains(r.date) { dates.append(r.date) }
                if now - r.fetchedAt >= ttl { stale = true }
                return r.rate
            }
            guard val.isFinite else { return nil }
            let num = UnitsEngine.formatNumber(val)
            let rendered = "\(num) \(query.quote)"
            var detail = "\(query.source) = \(rendered)"
            if !dates.isEmpty { detail += " · Frankfurter · \(dates.joined(separator: ", "))" }
            if stale { detail += " · Cached" }
            return CurrencyResult(text: rendered, detail: detail, copyText: num.replacingOccurrences(of: " ", with: ""), relatedQuotes: [])
        }

        guard let amount = query.amount else { return nil }
        let identity = query.base == query.quote
        let rateObj = rates["\(query.base)/\(query.quote)"]
        let rateValue = identity ? 1.0 : (rateObj?.rate ?? .nan)
        let value = amount * rateValue
        guard value.isFinite else { return nil }
        let num = UnitsEngine.formatNumber(value)
        let text = "\(num) \(query.quote)"
        var detail = "\(UnitsEngine.formatNumber(amount)) \(query.base) = \(text)"
        if let r = rateObj, !identity {
            detail += " · Frankfurter · \(r.date)"
            if now - r.fetchedAt >= ttl { detail += " · Cached" }
        }

        var related: [String] = []
        for other in previewCurrencies where other != query.base && other != query.quote {
            if let r = rates["\(query.base)/\(other)"] {
                let v = amount * r.rate
                if v.isFinite {
                    related.append("\(UnitsEngine.formatNumber(v)) \(other)")
                }
            }
        }
        return CurrencyResult(text: text, detail: detail, copyText: num.replacingOccurrences(of: " ", with: ""), relatedQuotes: related)
    }

    // MARK: - Regex Helpers
    private static func matchSplit(_ s: String) -> (left: String, right: String)? {
        guard let re = try? NSRegularExpression(pattern: #"^(.*?)\s*(?:\b(?:to|in|as|a|verso)\b|->|→|=)\s*(.*?)$"#, options: [.caseInsensitive]) else { return nil }
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (ns.substring(with: m.range(at: 1)), ns.substring(with: m.range(at: 2)))
    }

    private static func matchAmountUnit(_ s: String) -> (Double, String)? {
        guard let re = try? NSRegularExpression(pattern: #"^(-?\d+(?:[.,]\d+)?)\s*([a-z$€£]+)$"#, options: [.caseInsensitive]) else { return nil }
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
        guard let val = Double(ns.substring(with: m.range(at: 1)).replacingOccurrences(of: ",", with: ".")) else { return nil }
        return (val, ns.substring(with: m.range(at: 2)))
    }

    private static func matchPrefixSymbolAmount(_ s: String) -> (String, Double)? {
        guard let re = try? NSRegularExpression(pattern: #"^(US\$|[$€£])\s*(-?\d+(?:[.,]\d+)?)$"#, options: [.caseInsensitive]) else { return nil }
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
        guard let val = Double(ns.substring(with: m.range(at: 2)).replacingOccurrences(of: ",", with: ".")) else { return nil }
        return (ns.substring(with: m.range(at: 1)), val)
    }

    private static func matchLeadingSymbolAmount(_ s: String) -> (Int, String, Double)? {
        guard let re = try? NSRegularExpression(pattern: #"^(US\$|[$€£])\s*(-?\d+(?:[.,]\d+)?)"#, options: [.caseInsensitive]) else { return nil }
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
        guard let val = Double(ns.substring(with: m.range(at: 2)).replacingOccurrences(of: ",", with: ".")) else { return nil }
        return (m.range.length, ns.substring(with: m.range(at: 1)), val)
    }

    private static func matchLeadingAmountOptionalUnit(_ s: String) -> (Int, Double, String?)? {
        guard let re = try? NSRegularExpression(pattern: #"^(\d+(?:[.,]\d+)?)(?:\s*([a-z$€£]+))?"#, options: [.caseInsensitive]) else { return nil }
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
        guard let val = Double(ns.substring(with: m.range(at: 1)).replacingOccurrences(of: ",", with: ".")) else { return nil }
        let unit = m.range(at: 2).location != NSNotFound ? ns.substring(with: m.range(at: 2)) : nil
        return (m.range.length, val, unit)
    }
}

/// Fetches and caches Frankfurter exchange rates (24h TTL, disk-backed, bounded).
public actor CurrencyRateStore {
    private var cache: [String: ExchangeRate] = [:]
    private let cacheURL: URL
    private let session: URLSession

    public init(cacheURL: URL = SpotlightPaths.currencyCacheURL) {
        self.cacheURL = cacheURL
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 3.0
        config.timeoutIntervalForResource = 4.0
        self.session = URLSession(configuration: config)
        if let data = try? Data(contentsOf: cacheURL),
           data.count <= 128 * 1024,
           let decoded = try? JSONDecoder().decode([String: ExchangeRate].self, from: data) {
            self.cache = decoded
        }
    }

    public func cachedRates() -> [String: ExchangeRate] {
        cache
    }

    public func fetchRates(for query: CurrencyQuery) async -> [String: ExchangeRate] {
        let now = Date().timeIntervalSince1970
        var basesNeeded: [String: Set<String>] = [:]
        for pair in query.pairs where pair.base != pair.quote {
            if let existing = cache[pair.key], now - existing.fetchedAt < CurrencyEngine.ttl {
                continue
            }
            basesNeeded[pair.base, default: []].insert(pair.quote)
            for preview in CurrencyEngine.previewCurrencies where preview != pair.base {
                basesNeeded[pair.base, default: []].insert(preview)
            }
        }
        guard !basesNeeded.isEmpty else { return cache }

        for (base, quotes) in basesNeeded {
            let targets = quotes.sorted().joined(separator: ",")
            guard let url = URL(string: "https://api.frankfurter.dev/v1/latest?base=\(base)&symbols=\(targets)") else { continue }
            do {
                let (data, response) = try await session.data(from: url)
                guard let http = response as? HTTPURLResponse, http.statusCode == 200, data.count <= 32 * 1024 else { continue }
                struct FrankfurterReply: Decodable {
                    let base: String
                    let date: String
                    let rates: [String: Double]
                }
                let decoded = try JSONDecoder().decode(FrankfurterReply.self, from: data)
                let fetched = Date().timeIntervalSince1970
                for (q, rateVal) in decoded.rates where rateVal.isFinite && rateVal > 0 {
                    let key = "\(decoded.base)/\(q)"
                    cache[key] = ExchangeRate(base: decoded.base, quote: q, rate: rateVal, date: decoded.date, fetchedAt: fetched)
                }
            } catch {
                continue
            }
        }
        persist()
        return cache
    }

    private func persist() {
        SpotlightPaths.ensureDirectories()
        if cache.count > 128 {
            let keep = cache.sorted { $0.value.fetchedAt > $1.value.fetchedAt }.prefix(128)
            cache = Dictionary(uniqueKeysWithValues: keep.map { ($0.key, $0.value) })
        }
        if let data = try? JSONEncoder().encode(cache) {
            try? data.write(to: cacheURL, options: .atomic)
        }
    }
}
