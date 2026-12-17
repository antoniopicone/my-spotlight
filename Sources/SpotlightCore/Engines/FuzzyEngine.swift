import Foundation

public struct FuzzyCandidate: Sendable {
    public let title: String
    public let subtitle: String
    public let keywords: String
    public let accessory: String

    public init(title: String, subtitle: String = "", keywords: String = "", accessory: String = "") {
        self.title = title
        self.subtitle = subtitle
        self.keywords = keywords
        self.accessory = accessory
    }
}

public enum FuzzyTier: String, Sendable {
    case exact, prefix, word, substring, metadata, residual
}

public struct FuzzyMatch: Equatable, Sendable {
    public let tier: FuzzyTier
    public let score: Double
}

public enum FuzzyEngine {
    public static let matchExact: Double = 1000
    public static let matchPrefix: Double = 850
    public static let matchWord: Double = 700
    public static let matchSubstring: Double = 550
    public static let matchMetadata: Double = 400
    public static let matchResidual: Double = 250

    public static func normalize(_ value: String) -> String {
        value.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func acronym(_ text: String) -> String {
        let lower = normalize(text)
        var out = ""
        var inWord = false
        for ch in lower {
            let isAlnum = (ch >= "a" && ch <= "z") || (ch >= "0" && ch <= "9")
            if isAlnum {
                if !inWord {
                    out.append(ch)
                    inWord = true
                }
            } else {
                inWord = false
            }
        }
        return out
    }

    public static func atWord(_ text: String, query: String) -> Bool {
        guard !query.isEmpty else { return false }
        var searchRange = text.startIndex..<text.endIndex
        while let range = text.range(of: query, range: searchRange) {
            if range.lowerBound == text.startIndex { return true }
            let prev = text[text.index(before: range.lowerBound)]
            let isAlnum = (prev >= "a" && prev <= "z") || (prev >= "0" && prev <= "9")
            if !isAlnum { return true }
            searchRange = text.index(after: range.lowerBound)..<text.endIndex
        }
        return false
    }

    public static func match(_ candidate: FuzzyCandidate, query: String) -> FuzzyMatch? {
        let q = normalize(query)
        if q.isEmpty { return FuzzyMatch(tier: .residual, score: 0) }

        let title = normalize(candidate.title)
        let metadata = normalize([candidate.subtitle, candidate.keywords, candidate.accessory].joined(separator: " "))
        let haystack = "\(title) \(metadata)".trimmingCharacters(in: .whitespaces)
        let ac = acronym(candidate.title)

        let terms = q.split(whereSeparator: \.isWhitespace).map(String.init)
        for term in terms {
            if !haystack.contains(term) && !ac.contains(term) {
                return nil
            }
        }

        if title == q { return FuzzyMatch(tier: .exact, score: matchExact) }
        if title.hasPrefix(q) { return FuzzyMatch(tier: .prefix, score: matchPrefix) }
        if atWord(title, query: q) { return FuzzyMatch(tier: .word, score: matchWord) }
        if title.contains(q) { return FuzzyMatch(tier: .substring, score: matchSubstring) }
        if metadata.contains(q) || ac.contains(q) { return FuzzyMatch(tier: .metadata, score: matchMetadata) }
        return FuzzyMatch(tier: .residual, score: matchResidual)
    }

    public static func subsequence(_ query: String, in text: String) -> Bool {
        guard !query.isEmpty else { return true }
        var qi = query.startIndex
        for ch in text {
            if ch == query[qi] {
                qi = query.index(after: qi)
                if qi == query.endIndex { return true }
            }
        }
        return false
    }
}
