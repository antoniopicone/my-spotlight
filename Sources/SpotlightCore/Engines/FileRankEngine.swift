import Foundation

public struct FileCandidate: Hashable, Sendable {
    public let path: String
    public let name: String
    public let dir: String
    public let isDir: Bool

    public init(path: String, name: String, dir: String, isDir: Bool) {
        self.path = path
        self.name = name
        self.dir = dir
        self.isDir = isDir
    }
}

public enum FileRankEngine {
    public static let tierExact = 6
    public static let tierPrefix = 5
    public static let tierWord = 4
    public static let tierSubstring = 3
    public static let tierMetadata = 2
    public static let tierResidual = 1
    public static let tierStep = 10_000
    public static let prefixGap = 200

    public static func tierBase(_ tier: Int) -> Int {
        if tier == tierPrefix { return tierExact * tierStep - prefixGap }
        return tier * tierStep
    }

    public static func nameTier(name: String, term: String) -> Int {
        let n = name.lowercased()
        let t = term.lowercased()
        guard !t.isEmpty else { return tierResidual }
        if n == t { return tierExact }
        if n.hasPrefix(t) { return tierPrefix }
        guard let range = n.range(of: t) else {
            let ac = FuzzyEngine.acronym(n)
            return ac.contains(t) ? tierMetadata : tierResidual
        }
        let prev = n[n.index(before: range.lowerBound)]
        let isAlnum = (prev >= "a" && prev <= "z") || (prev >= "0" && prev <= "9")
        return isAlnum ? tierSubstring : tierWord
    }

    public static func matchTier(name: String, terms: [String]) -> Int {
        var tier = tierExact
        for term in terms {
            tier = min(tier, nameTier(name: name, term: term))
        }
        return tier
    }

    public static func pathPenalty(dir: String, name: String, searchRoot: String) -> Int {
        var base = searchRoot
        while base.hasSuffix("/") && base.count > 1 { base.removeLast() }
        let rel = dir.hasPrefix(base) ? String(dir.dropFirst(base.count)) : dir
        let segments = rel.split(separator: "/").filter { !$0.isEmpty }
        let hiddenAncestor = segments.contains { $0.hasPrefix(".") }
        let hiddenName = name.hasPrefix(".")
        let penalty = segments.count * 150 + (hiddenAncestor ? 1500 : 0) + (hiddenName ? 500 : 0)
        return min(penalty, tierStep - 1)
    }

    public static func rank(_ list: [FileCandidate], pattern: String, searchRoot: String, maxTerms: Int = 8) -> [FileCandidate] {
        var terms = pattern.split(whereSeparator: \.isWhitespace).map(String.init)
        if maxTerms > 0 && terms.count > maxTerms {
            terms = Array(terms.prefix(maxTerms))
        }
        let browsing = terms.isEmpty || (terms.count == 1 && terms[0] == ".")
        let scored = list.map { file -> (FileCandidate, Int) in
            let tier = browsing ? tierExact : matchTier(name: file.name, terms: terms)
            let penalty = pathPenalty(dir: file.dir, name: file.name, searchRoot: searchRoot)
            return (file, tierBase(tier) - penalty)
        }
        return scored.sorted { a, b in
            if a.1 != b.1 { return a.1 > b.1 }
            let an = a.0.path.lowercased()
            let bn = b.0.path.lowercased()
            if an != bn { return an < bn }
            return a.0.path < b.0.path
        }.map(\.0)
    }
}
