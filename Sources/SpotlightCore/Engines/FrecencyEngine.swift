import Foundation

public struct FrecencyMeta: Codable, Equatable, Sendable {
    public var path: String
    public var name: String
    public var dir: String
    public var isDir: Bool

    public init(path: String, name: String, dir: String, isDir: Bool) {
        self.path = String(path.prefix(1024))
        self.name = String(name.prefix(512))
        self.dir = String(dir.prefix(1024))
        self.isDir = isDir
    }
}

public struct FrecencyEntry: Codable, Equatable, Sendable {
    public var count: Double
    public var last: Double // milliseconds since epoch
    public var meta: FrecencyMeta?

    public init(count: Double, last: Double, meta: FrecencyMeta? = nil) {
        self.count = count
        self.last = last
        self.meta = meta
    }
}

public struct FrecencyStoreData: Codable, Equatable, Sendable {
    public var version: Int = 2
    public var items: [String: FrecencyEntry] = [:]
    public var contexts: [String: [String: FrecencyEntry]] = [:]

    public init(version: Int = 2, items: [String: FrecencyEntry] = [:], contexts: [String: [String: FrecencyEntry]] = [:]) {
        self.version = version
        self.items = items
        self.contexts = contexts
    }
}

public struct FrecencyBonuses: Equatable, Sendable {
    public let recency: Double
    public let frequency: Double
    public let context: Double

    public static let zero = FrecencyBonuses(recency: 0, frequency: 0, context: 0)
}

public enum FrecencyEngine {
    public static let hourMs: Double = 3_600_000
    public static let dayMs: Double = 86_400_000
    public static let itemKeep = 400
    public static let fileKeep = 100
    public static let contextKeep = 128
    public static let contextHitKeep = 8
    public static let jsonBudgetBytes = 200_000

    public static func decay(ageMs: Double) -> Double {
        if ageMs < hourMs { return 4.0 }
        if ageMs < dayMs { return 2.0 }
        if ageMs < 7 * dayMs { return 0.5 }
        if ageMs < 90 * dayMs { return 0.25 }
        return 0.1
    }

    public static func entryRank(_ entry: FrecencyEntry, now: Double) -> Double {
        let count = max(0, entry.count)
        let age = max(0, now - entry.last)
        return count * decay(ageMs: age)
    }

    public static func recencyBonus(_ entry: FrecencyEntry?, now: Double) -> Double {
        guard let entry else { return 0 }
        let age = max(0, now - entry.last)
        if age < hourMs { return 40 }
        if age < dayMs { return 32 }
        if age < 7 * dayMs { return 20 }
        if age < 90 * dayMs { return 8 }
        return 2
    }

    public static func frequencyBonus(_ entry: FrecencyEntry?) -> Double {
        guard let entry, entry.count > 0 else { return 0 }
        return 50.0 * entry.count / (entry.count + 4.0)
    }

    public static func contextBonus(_ entry: FrecencyEntry?, now: Double) -> Double {
        guard let entry else { return 0 }
        let val = entryRank(entry, now: now)
        return val > 0 ? 110.0 * val / (val + 2.0) : 0
    }

    public static func bonuses(
        store: FrecencyStoreData,
        id: String,
        contextKey: String,
        now: Double = Date().timeIntervalSince1970 * 1000,
        enabled: Bool = true
    ) -> FrecencyBonuses {
        guard enabled, !id.isEmpty else { return .zero }
        let item = store.items[id]
        let hit = contextKey.isEmpty ? nil : store.contexts[contextKey]?[id]
        return FrecencyBonuses(
            recency: recencyBonus(item, now: now),
            frequency: frequencyBonus(item),
            context: contextBonus(hit, now: now)
        )
    }

    public static func bump(
        store: FrecencyStoreData,
        id: String,
        contextKeys: [String] = [],
        meta: FrecencyMeta? = nil,
        now: Double = Date().timeIntervalSince1970 * 1000
    ) -> FrecencyStoreData {
        var next = store
        let prev = next.items[id]
        next.items[id] = FrecencyEntry(
            count: (prev?.count ?? 0) + 1,
            last: now,
            meta: meta ?? prev?.meta
        )
        for ctx in contextKeys where !ctx.isEmpty {
            var map = next.contexts[ctx] ?? [:]
            let prevHit = map[id]
            map[id] = FrecencyEntry(count: (prevHit?.count ?? 0) + 1, last: now)
            next.contexts[ctx] = map
        }
        return prune(next, now: now)
    }

    public static func prune(_ store: FrecencyStoreData, now: Double = Date().timeIntervalSince1970 * 1000) -> FrecencyStoreData {
        var next = FrecencyStoreData()
        let sortedItems = store.items.sorted { lhs, rhs in
            let r1 = entryRank(lhs.value, now: now)
            let r2 = entryRank(rhs.value, now: now)
            if r1 != r2 { return r1 > r2 }
            if lhs.value.last != rhs.value.last { return lhs.value.last > rhs.value.last }
            return lhs.key < rhs.key
        }

        var files = 0
        var count = 0
        for (id, entry) in sortedItems {
            guard count < itemKeep else { break }
            if id.hasPrefix("file:") {
                files += 1
                if files > fileKeep { continue }
            }
            next.items[id] = entry
            count += 1
        }

        var ctxList: [(key: String, hits: [String: FrecencyEntry], last: Double)] = []
        for (ctxKey, rawHits) in store.contexts {
            let sortedHits = rawHits.filter { next.items[$0.key] != nil }.sorted { lhs, rhs in
                let r1 = entryRank(lhs.value, now: now)
                let r2 = entryRank(rhs.value, now: now)
                if r1 != r2 { return r1 > r2 }
                return lhs.value.last > rhs.value.last
            }.prefix(contextHitKeep)
            guard !sortedHits.isEmpty else { continue }
            var hits: [String: FrecencyEntry] = [:]
            var last: Double = 0
            for (k, v) in sortedHits {
                hits[k] = v
                last = max(last, v.last)
            }
            ctxList.append((ctxKey, hits, last))
        }
        ctxList.sort { lhs, rhs in
            if lhs.last != rhs.last { return lhs.last > rhs.last }
            return lhs.key < rhs.key
        }
        for item in ctxList.prefix(contextKeep) {
            next.contexts[item.key] = item.hits
        }

        let encoder = JSONEncoder()
        while let encoded = try? encoder.encode(next), encoded.count > jsonBudgetBytes {
            if let dropCtx = next.contexts.keys.sorted().last {
                next.contexts.removeValue(forKey: dropCtx)
            } else if let dropItem = next.items.keys.sorted().last {
                next.items.removeValue(forKey: dropItem)
            } else {
                break
            }
        }
        return next
    }
}

public final class FrecencyPersistence: @unchecked Sendable {
    private let url: URL

    public init(url: URL = SpotlightPaths.usageURL) {
        self.url = url
    }

    public func load() -> FrecencyStoreData {
        SpotlightPaths.ensureDirectories()
        guard let data = try? Data(contentsOf: url), data.count <= 256 * 1024,
              let decoded = try? JSONDecoder().decode(FrecencyStoreData.self, from: data) else {
            return FrecencyStoreData()
        }
        return FrecencyEngine.prune(decoded)
    }

    public func save(_ store: FrecencyStoreData) {
        SpotlightPaths.ensureDirectories()
        if let data = try? JSONEncoder().encode(store) {
            try? data.write(to: url, options: .atomic)
        }
    }

    public func reset() {
        try? FileManager.default.removeItem(at: url)
    }
}
