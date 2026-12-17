import Foundation

public struct FolderEntry: Identifiable, Hashable, Sendable {
    public var id: String { path }
    public let name: String
    public let path: String
    public let isDir: Bool
    public let size: Int64?
    public let modifiedAt: Date?

    public init(name: String, path: String, isDir: Bool, size: Int64? = nil, modifiedAt: Date? = nil) {
        self.name = name
        self.path = path
        self.isDir = isDir
        self.size = size
        self.modifiedAt = modifiedAt
    }
}

public struct PreviewMetadataItem: Identifiable, Hashable, Sendable {
    public var id: String { "\(label):\(value)" }
    public let label: String
    public let value: String

    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }
}

public enum PreviewContent: Hashable, Sendable {
    case empty
    case loading(String)
    case info(title: String, subtitle: String, badge: String, metadata: [PreviewMetadataItem], body: String?)
    case textFile(title: String, path: String, metadata: [PreviewMetadataItem], text: String, truncated: Bool)
    case imageFile(title: String, path: String, metadata: [PreviewMetadataItem])
    case hiddenFile(title: String, path: String, metadata: [PreviewMetadataItem], reason: String)
    case directory(title: String, path: String, entries: [FolderEntry], truncated: Bool)
    case conversions(title: String, primary: String, subtitle: String, related: [String])
    case clipboardText(title: String, metadata: [PreviewMetadataItem], text: String)
    case clipboardImage(title: String, metadata: [PreviewMetadataItem], imagePath: String)
    case tldr(command: String, description: String, examples: [(description: String, command: String)], url: String?)
}

extension PreviewContent {
    public static func == (lhs: PreviewContent, rhs: PreviewContent) -> Bool {
        switch (lhs, rhs) {
        case (.empty, .empty): return true
        case let (.loading(a), .loading(b)): return a == b
        case let (.info(t1, s1, b1, m1, bo1), .info(t2, s2, b2, m2, bo2)):
            return t1 == t2 && s1 == s2 && b1 == b2 && m1 == m2 && bo1 == bo2
        case let (.textFile(t1, p1, m1, tx1, tr1), .textFile(t2, p2, m2, tx2, tr2)):
            return t1 == t2 && p1 == p2 && m1 == m2 && tx1 == tx2 && tr1 == tr2
        case let (.imageFile(t1, p1, m1), .imageFile(t2, p2, m2)):
            return t1 == t2 && p1 == p2 && m1 == m2
        case let (.hiddenFile(t1, p1, m1, r1), .hiddenFile(t2, p2, m2, r2)):
            return t1 == t2 && p1 == p2 && m1 == m2 && r1 == r2
        case let (.directory(t1, p1, e1, tr1), .directory(t2, p2, e2, tr2)):
            return t1 == t2 && p1 == p2 && e1 == e2 && tr1 == tr2
        case let (.conversions(t1, p1, s1, r1), .conversions(t2, p2, s2, r2)):
            return t1 == t2 && p1 == p2 && s1 == s2 && r1 == r2
        case let (.clipboardText(t1, m1, tx1), .clipboardText(t2, m2, tx2)):
            return t1 == t2 && m1 == m2 && tx1 == tx2
        case let (.clipboardImage(t1, m1, p1), .clipboardImage(t2, m2, p2)):
            return t1 == t2 && m1 == m2 && p1 == p2
        case let (.tldr(c1, d1, e1, u1), .tldr(c2, d2, e2, u2)):
            return c1 == c2 && d1 == d2 && u1 == u2 && e1.count == e2.count
                && zip(e1, e2).allSatisfy { $0.description == $1.description && $0.command == $1.command }
        default: return false
        }
    }

    public func hash(into hasher: inout Hasher) {
        switch self {
        case .empty: hasher.combine(0)
        case .loading(let s): hasher.combine(1); hasher.combine(s)
        case .info(let t, let s, let b, let m, let bo): hasher.combine(2); hasher.combine(t); hasher.combine(s); hasher.combine(b); hasher.combine(m); hasher.combine(bo)
        case .textFile(let t, let p, let m, let tx, let tr): hasher.combine(3); hasher.combine(t); hasher.combine(p); hasher.combine(m); hasher.combine(tx); hasher.combine(tr)
        case .imageFile(let t, let p, let m): hasher.combine(4); hasher.combine(t); hasher.combine(p); hasher.combine(m)
        case .hiddenFile(let t, let p, let m, let r): hasher.combine(5); hasher.combine(t); hasher.combine(p); hasher.combine(m); hasher.combine(r)
        case .directory(let t, let p, let e, let tr): hasher.combine(6); hasher.combine(t); hasher.combine(p); hasher.combine(e); hasher.combine(tr)
        case .conversions(let t, let p, let s, let r): hasher.combine(7); hasher.combine(t); hasher.combine(p); hasher.combine(s); hasher.combine(r)
        case .clipboardText(let t, let m, let tx): hasher.combine(8); hasher.combine(t); hasher.combine(m); hasher.combine(tx)
        case .clipboardImage(let t, let m, let p): hasher.combine(9); hasher.combine(t); hasher.combine(m); hasher.combine(p)
        case .tldr(let c, let d, let e, let u): hasher.combine(10); hasher.combine(c); hasher.combine(d); hasher.combine(e.count); hasher.combine(u)
        }
    }
}
