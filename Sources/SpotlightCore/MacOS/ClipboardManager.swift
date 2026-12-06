import Foundation
import AppKit
import CryptoKit

public struct ClipboardEntry: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let kind: String // "text" or "image"
    public let text: String
    public let title: String
    public let imagePath: String?
    public let sourceApp: String
    public let timestamp: Date
    public let charCount: Int
}

/// Continuously monitors NSPasteboard in the background and keeps a bounded history (up to 200 items).
public final class ClipboardManager: @unchecked Sendable {
    public static let maxEntries = 200
    public static let maxTextBytes = 256 * 1024

    private let lock = NSLock()
    private var entries: [ClipboardEntry] = []
    private var lastChangeCount: Int
    private var timer: Timer?
    private let storageURL: URL
    private let imagesDir: URL

    public init(storageURL: URL = SpotlightPaths.clipboardURL) {
        self.storageURL = storageURL
        self.imagesDir = SpotlightPaths.cacheDirectory.appendingPathComponent("clipboard-images", isDirectory: true)
        self.lastChangeCount = NSPasteboard.general.changeCount
        SpotlightPaths.ensureDirectories()
        try? FileManager.default.createDirectory(at: imagesDir, withIntermediateDirectories: true)
        load()
    }

    public func startMonitoring() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.timer == nil else { return }
            self.timer = Timer.scheduledTimer(withTimeInterval: 0.75, repeats: true) { [weak self] _ in
                self?.pollPasteboard()
            }
        }
    }

    public func stopMonitoring() {
        DispatchQueue.main.async { [weak self] in
            self?.timer?.invalidate()
            self?.timer = nil
        }
    }

    public func allEntries() -> [ClipboardEntry] {
        lock.lock()
        defer { lock.unlock() }
        return entries
    }

    public func copyToPasteboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        lastChangeCount = pb.changeCount
    }

    public func copyEntry(_ entry: ClipboardEntry) {
        let pb = NSPasteboard.general
        pb.clearContents()
        if entry.kind == "image", let path = entry.imagePath, let img = NSImage(contentsOfFile: path) {
            pb.writeObjects([img])
        } else {
            pb.setString(entry.text, forType: .string)
        }
        lastChangeCount = pb.changeCount
        // Move entry to top
        lock.lock()
        entries.removeAll { $0.id == entry.id }
        let refreshed = ClipboardEntry(
            id: entry.id,
            kind: entry.kind,
            text: entry.text,
            title: entry.title,
            imagePath: entry.imagePath,
            sourceApp: entry.sourceApp,
            timestamp: Date(),
            charCount: entry.charCount
        )
        entries.insert(refreshed, at: 0)
        let snapshot = entries
        lock.unlock()
        save(snapshot)
    }

    public func removeEntry(id: String) {
        lock.lock()
        entries.removeAll { $0.id == id }
        let snapshot = entries
        lock.unlock()
        save(snapshot)
    }

    public func clearAll() {
        lock.lock()
        entries = []
        lock.unlock()
        save([])
    }

    private func pollPasteboard() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChangeCount else { return }
        lastChangeCount = pb.changeCount

        // Respect concealed / password manager pasteboard markers (1Password, Keychain, Bitwarden, etc.)
        let ignoredTypes = Set([
            NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"),
            NSPasteboard.PasteboardType("org.nspasteboard.TransientType"),
            NSPasteboard.PasteboardType("com.agilebits.onepassword")
        ])
        if let types = pb.types, !ignoredTypes.isDisjoint(with: types) {
            return
        }

        let frontApp = NSWorkspace.shared.frontmostApplication?.localizedName ?? ""

        if let str = pb.string(forType: .string) {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, str.utf8.count <= Self.maxTextBytes else { return }
            let digest = SHA256.hash(data: Data(str.utf8)).map { String(format: "%02x", $0) }.joined()
            let id = "cb:\(digest.prefix(24))"
            let firstLine = trimmed
                .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            let title = String(firstLine.prefix(120))
            let entry = ClipboardEntry(
                id: id,
                kind: "text",
                text: str,
                title: title,
                imagePath: nil,
                sourceApp: frontApp,
                timestamp: Date(),
                charCount: str.count
            )
            insert(entry)
            return
        }

        if let tiff = pb.data(forType: .tiff),
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]),
           png.count <= 4 * 1024 * 1024 {
            let digest = SHA256.hash(data: png).map { String(format: "%02x", $0) }.joined()
            let id = "cbimg:\(digest.prefix(24))"
            let fileURL = imagesDir.appendingPathComponent("\(digest.prefix(24)).png")
            try? png.write(to: fileURL, options: .atomic)
            let dims = "\(rep.pixelsWide)×\(rep.pixelsHigh)"
            let entry = ClipboardEntry(
                id: id,
                kind: "image",
                text: "Image (\(dims))",
                title: "Image \(dims)",
                imagePath: fileURL.path,
                sourceApp: frontApp,
                timestamp: Date(),
                charCount: png.count
            )
            insert(entry)
        }
    }

    private func insert(_ entry: ClipboardEntry) {
        lock.lock()
        entries.removeAll { $0.id == entry.id }
        entries.insert(entry, at: 0)
        if entries.count > Self.maxEntries {
            entries = Array(entries.prefix(Self.maxEntries))
        }
        let snapshot = entries
        lock.unlock()
        save(snapshot)
    }

    private func load() {
        guard let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode([ClipboardEntry].self, from: data) else { return }
        lock.lock()
        entries = Array(decoded.prefix(Self.maxEntries))
        lock.unlock()
    }

    private func save(_ list: [ClipboardEntry]) {
        DispatchQueue.global(qos: .utility).async { [storageURL] in
            if let data = try? JSONEncoder().encode(list) {
                try? data.write(to: storageURL, options: .atomic)
            }
        }
    }
}
