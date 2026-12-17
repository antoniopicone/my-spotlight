import Foundation

public enum RankingEngine {
    public static let typeWeights: [ResultType: Double] = [
        .intent: 1.05,
        .app: 1.00,
        .window: 0.98,
        .file: 0.96,
        .action: 0.94,
        .clipboard: 0.92,
        .bang: 0.80,
        .web: 0.80
    ]

    public static let typePriority: [ResultType: Int] = [
        .bang: -1,
        .view: 0,
        .intent: 1,
        .app: 2,
        .action: 3,
        .file: 4,
        .window: 5,
        .clipboard: 6,
        .web: 7,
        .noop: 99
    ]

    private static func clamp(_ value: Double, max maxValue: Double) -> Double {
        Swift.max(0, Swift.min(maxValue, value.isFinite ? value : 0))
    }

    public static func score(_ row: SpotlightRow) -> Double {
        let weight = typeWeights[row.resultType] ?? 1.0
        return row.textMatch * weight
            + clamp(row.recencyBonus, max: 40)
            + clamp(row.frequencyBonus, max: 50)
            + clamp(row.contextBonus, max: 110)
    }

    private static func normalizeTitle(_ value: String) -> String {
        value.lowercased()
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func rank(_ rows: [SpotlightRow], limit: Int? = nil, query: String = "") -> [SpotlightRow] {
        let typed = normalizeTitle(query)
        let hasBang = !typed.isEmpty && rows.contains { $0.resultType == .bang }

        struct Entry {
            let row: SpotlightRow
            let score: Double
            let priority: Int
            let order: Int
        }

        var scored: [Entry] = []
        scored.reserveCapacity(rows.count)
        for (idx, row) in rows.enumerated() {
            var priority = typePriority[row.resultType] ?? 99
            let namedLink = row.resultType == .web && row.id.hasPrefix("cmd:")
            if hasBang && (row.resultType == .app || row.resultType == .action || namedLink)
                && normalizeTitle(row.title).hasPrefix(typed) {
                priority = (typePriority[.bang] ?? -1) - 1
            }
            scored.append(Entry(row: row, score: score(row), priority: priority, order: idx))
        }

        scored.sort { a, b in
            if a.priority != b.priority { return a.priority < b.priority }
            if a.score != b.score { return a.score > b.score }
            if a.row.textMatch != b.row.textMatch { return a.row.textMatch > b.row.textMatch }
            if a.row.resultType == b.row.resultType,
               let ta = a.row.tieRank, let tb = b.row.tieRank, ta != tb {
                return ta < tb
            }
            let at = a.row.title.lowercased()
            let bt = b.row.title.lowercased()
            if at != bt { return at < bt }
            if a.row.stableId != b.row.stableId { return a.row.stableId < b.row.stableId }
            return a.order < b.order
        }

        let maxCount = limit ?? scored.count
        return scored.prefix(max(0, maxCount)).map(\.row)
    }
}
