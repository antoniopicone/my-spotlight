import Foundation

public struct CalcResult: Equatable, Sendable {
    public let value: Double
    public let text: String
    public let copyText: String
}

/// Safe recursive-descent arithmetic parser — never invokes eval or a shell.
public enum CalcEngine {
    private static let constants: [String: Double] = [
        "pi": Double.pi,
        "tau": Double.pi * 2.0,
        "e": M_E
    ]

    private static let unaryFunctions: [String: (Double) -> Double] = [
        "sqrt": sqrt, "cbrt": cbrt, "abs": abs,
        "round": Foundation.round, "floor": Foundation.floor, "ceil": Foundation.ceil,
        "sin": sin, "cos": cos, "tan": tan,
        "asin": asin, "acos": acos, "atan": atan,
        "ln": Foundation.log, "log": Foundation.log10, "log2": Foundation.log2,
        "exp": exp,
        "sign": { $0 < 0 ? -1 : ($0 > 0 ? 1 : 0) }
    ]

    private static let variadicFunctions: [String: ([Double]) -> Double?] = [
        "min": { $0.min() },
        "max": { $0.max() },
        "pow": { args in args.count == 2 ? pow(args[0], args[1]) : nil },
        "hypot": { args in sqrt(args.reduce(0.0) { $0 + $1 * $1 }) }
    ]

    private enum Token {
        case num(Double)
        case id(String)
        case op(String)
        case lp
        case rp
        case comma
    }

    public static func evaluate(_ src: String) -> CalcResult? {
        var raw = src.trimmingCharacters(in: .whitespacesAndNewlines)
        guard looksLikeExpression(raw) else { return nil }
        if raw.hasPrefix("=") {
            raw.removeFirst()
        }
        let normalized = normalize(raw)
        guard let tokens = tokenize(normalized), !tokens.isEmpty else { return nil }
        guard let value = parse(tokens), value.isFinite else { return nil }
        let formatted = format(value)
        return CalcResult(value: value, text: formatted, copyText: formatted.replacingOccurrences(of: " ", with: ""))
    }

    public static func looksLikeExpression(_ src: String) -> Bool {
        let s = src.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return false }
        if s.hasPrefix("=") { return true }

        let lower = s.lowercased()
        let hasConstant = matchesRegex(#"\b(pi|tau|e)\b"#, in: lower)
        let hasDigit = s.rangeOfCharacter(from: .decimalDigits) != nil
        if !hasDigit && !hasConstant { return false }

        let hasOpOrFn = matchesRegex(
            #"[-+*/^%()×÷−]|\b(mod|x|sqrt|cbrt|abs|round|floor|ceil|sin|cos|tan|asin|acos|atan|ln|log2|log|exp|sign|min|max|pow|hypot|pi|tau)\b"#,
            in: lower
        )
        if !hasOpOrFn { return false }

        if matchesRegex(#"^\d{1,2}:\d{2}"#, in: s) { return false }
        if matchesRegex(#"^v?\d+\.\d+\.\d+"#, in: lower) { return false }
        if matchesRegex(#"[/\\]\w*[a-z]{3,}"#, in: lower) && !matchesRegex(#"^[\d\s.+\-*/^%()]+$"#, in: s) {
            return false
        }

        let words = regexMatches(#"[a-z_][a-z0-9_]*"#, in: lower)
        for word in words {
            if unaryFunctions[word] == nil && variadicFunctions[word] == nil && constants[word] == nil
                && word != "of" && word != "x" && word != "mod" {
                return false
            }
        }
        return true
    }

    public static func format(_ n: Double) -> String {
        guard n.isFinite else { return "" }
        let cleaned = n == 0 ? 0.0 : n // avoid -0
        if abs(cleaned) >= 1e15 || (cleaned != 0 && abs(cleaned) < 1e-9) {
            return String(format: "%.10g", cleaned)
        }
        let rounded = (cleaned * 1e10).rounded() / 1e10
        let str: String
        if rounded == rounded.rounded() && abs(rounded) < 1e15 {
            str = String(format: "%.0f", rounded)
        } else {
            var s = String(format: "%.10f", rounded)
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
            str = s
        }
        let parts = str.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        let intPart = addThousandsSpaces(String(parts[0]))
        if parts.count == 2 {
            return "\(intPart).\(parts[1])"
        }
        return intPart
    }

    private static func addThousandsSpaces(_ intStr: String) -> String {
        let negative = intStr.hasPrefix("-")
        let digits = negative ? String(intStr.dropFirst()) : intStr
        guard digits.count > 3 else { return intStr }
        var out = ""
        let rem = digits.count % 3
        for (idx, ch) in digits.enumerated() {
            if idx > 0 && (idx - rem) % 3 == 0 {
                out.append(" ")
            }
            out.append(ch)
        }
        return negative ? "-\(out)" : out
    }

    private static func normalize(_ src: String) -> String {
        // Strip thousands commas outside function calls
        var s = stripGroupingCommas(src)
        s = replaceRegex(#"(\d+(?:\.\d+)?)\s*%\s+of\s+"#, in: s, with: "($1/100)*")
        s = replaceRegex(#"^\s*(.+?)\s*\+\s*(\d+(?:\.\d+)?)\s*%\s*$"#, in: s, with: "($1)*(1+$2/100)")
        s = replaceRegex(#"^\s*(.+?)\s*-\s*(\d+(?:\.\d+)?)\s*%\s*$"#, in: s, with: "($1)*(1-$2/100)")
        s = replaceRegex(#"(\d+(?:\.\d+)?)\s*%"#, in: s, with: "($1/100)")
        s = replaceRegex(#"\bx\b"#, in: s, with: "*")
        s = s.replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "−", with: "-")
        return s
    }

    private static func stripGroupingCommas(_ src: String) -> String {
        guard let regex = try? NSRegularExpression(
            pattern: #"([a-z_][a-z0-9_]*\s*)?\(|\)|\d+(?:,\d{3})+(?!\d)"#,
            options: [.caseInsensitive]
        ) else { return src }
        let ns = src as NSString
        let matches = regex.matches(in: src, range: NSRange(location: 0, length: ns.length))
        var calls: [Bool] = []
        var out = ""
        var cursor = 0
        for m in matches {
            let range = m.range
            if range.location > cursor {
                out += ns.substring(with: NSRange(location: cursor, length: range.location - cursor))
            }
            let token = ns.substring(with: range)
            let hasName = m.range(at: 1).location != NSNotFound
            if token.hasSuffix("(") {
                calls.append(hasName || (calls.last == true))
                out += token
            } else if token == ")" {
                _ = calls.popLast()
                out += token
            } else if calls.last != true {
                out += token.replacingOccurrences(of: ",", with: "")
            } else {
                out += token
            }
            cursor = range.location + range.length
        }
        if cursor < ns.length {
            out += ns.substring(from: cursor)
        }
        return out
    }

    private static func tokenize(_ src: String) -> [Token]? {
        let chars = Array(src)
        var tokens: [Token] = []
        var i = 0

        while i < chars.count {
            let c = chars[i]
            if c == " " || c == "\t" {
                i += 1
                continue
            }
            if (c >= "0" && c <= "9") || c == "." {
                let start = i
                while i < chars.count && ((chars[i] >= "0" && chars[i] <= "9") || chars[i] == ".") {
                    i += 1
                }
                if i < chars.count && (chars[i] == "e" || chars[i] == "E") {
                    let save = i
                    i += 1
                    if i < chars.count && (chars[i] == "+" || chars[i] == "-") { i += 1 }
                    if i < chars.count && chars[i] >= "0" && chars[i] <= "9" {
                        while i < chars.count && chars[i] >= "0" && chars[i] <= "9" { i += 1 }
                    } else {
                        i = save
                    }
                }
                let slice = String(chars[start..<i])
                guard let num = Double(slice), num.isFinite else { return nil }
                tokens.append(.num(num))
                continue
            }
            if c.isLetter || c == "_" {
                let start = i
                while i < chars.count && (chars[i].isLetter || chars[i].isNumber || chars[i] == "_") {
                    i += 1
                }
                let word = String(chars[start..<i]).lowercased()
                if word == "mod" {
                    tokens.append(.op("mod"))
                } else {
                    tokens.append(.id(word))
                }
                continue
            }
            if "+-*/^(),".contains(c) {
                if c == "*" && i + 1 < chars.count && chars[i + 1] == "*" {
                    tokens.append(.op("^"))
                    i += 2
                    continue
                }
                switch c {
                case "(": tokens.append(.lp)
                case ")": tokens.append(.rp)
                case ",": tokens.append(.comma)
                default: tokens.append(.op(String(c)))
                }
                i += 1
                continue
            }
            return nil
        }
        return tokens
    }

    private static func parse(_ tokens: [Token]) -> Double? {
        var pos = 0

        func peek() -> Token? { pos < tokens.count ? tokens[pos] : nil }
        func next() -> Token? {
            guard pos < tokens.count else { return nil }
            defer { pos += 1 }
            return tokens[pos]
        }

        func expression() -> Double? {
            guard var left = term() else { return nil }
            while let t = peek(), case .op(let op) = t, op == "+" || op == "-" {
                _ = next()
                guard let right = term() else { return nil }
                left = op == "+" ? left + right : left - right
            }
            return left
        }

        func term() -> Double? {
            guard var left = power() else { return nil }
            while let t = peek(), case .op(let op) = t, op == "*" || op == "/" || op == "mod" {
                _ = next()
                guard let right = power() else { return nil }
                if right == 0 && (op == "/" || op == "mod") { return nil }
                if op == "*" { left *= right }
                else if op == "/" { left /= right }
                else { left = left.truncatingRemainder(dividingBy: right) }
            }
            return left
        }

        func power() -> Double? {
            guard let base = unary() else { return nil }
            if let t = peek(), case .op("^") = t {
                _ = next()
                guard let exp = power() else { return nil }
                return pow(base, exp)
            }
            return base
        }

        func unary() -> Double? {
            if let t = peek(), case .op(let op) = t, op == "-" || op == "+" {
                _ = next()
                guard let v = unary() else { return nil }
                return op == "-" ? -v : v
            }
            return primary()
        }

        func primary() -> Double? {
            guard let t = next() else { return nil }
            switch t {
            case .num(let v):
                return v
            case .lp:
                guard let v = expression(), let close = next(), case .rp = close else { return nil }
                return v
            case .id(let name):
                if let nt = peek(), case .lp = nt {
                    _ = next()
                    var args: [Double] = []
                    if let p = peek(), case .rp = p {
                        _ = next()
                    } else {
                        while true {
                            guard let a = expression() else { return nil }
                            args.append(a)
                            guard let sep = next() else { return nil }
                            if case .rp = sep { break }
                            guard case .comma = sep else { return nil }
                        }
                    }
                    if let fn = unaryFunctions[name] {
                        guard args.count == 1 else { return nil }
                        let out = fn(args[0])
                        return out.isFinite ? out : nil
                    }
                    if let fn = variadicFunctions[name] {
                        guard !args.isEmpty, let out = fn(args), out.isFinite else { return nil }
                        return out
                    }
                    return nil
                }
                return constants[name]
            default:
                return nil
            }
        }

        guard let value = expression(), pos == tokens.count else { return nil }
        return value
    }

    private static func matchesRegex(_ pattern: String, in text: String) -> Bool {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return false }
        let ns = text as NSString
        return re.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) != nil
    }

    private static func regexMatches(_ pattern: String, in text: String) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        let ns = text as NSString
        return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    }

    private static func replaceRegex(_ pattern: String, in text: String, with template: String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return text }
        let ns = text as NSString
        return re.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: ns.length), withTemplate: template)
    }
}
