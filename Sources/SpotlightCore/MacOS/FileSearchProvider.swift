import Foundation
import AppKit

/// Fast local file search via macOS Spotlight (`mdfind`) plus direct path browsing
/// and bounded, privacy-aware file previews.
public enum FileSearchProvider {
    public static let secretDirs: Set<String> = [".ssh", ".gnupg", ".password-store", ".aws", ".kube"]
    public static let secretNamePatterns: [String] = [
        "id_*", "*.pem", "*.key", "*.p12", "*.pfx", "*.kdbx",
        ".env", ".env.*", ".netrc", ".pgpass", "*credentials*", "*secret*", "*.gpg", "*.age"
    ]
    public static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "gif", "webp", "heic", "tiff", "bmp", "svg"]
    public static let maxBrowseEntries = 1000
    public static let maxPreviewBytes = 16 * 1024
    public static let maxPreviewLines = 40

    public static func isPathLike(_ query: String) -> Bool {
        query.hasPrefix("~") || query.hasPrefix("/")
    }

    public static func expandPath(_ raw: String) -> String {
        (raw as NSString).expandingTildeInPath
    }

    public static func isSecretPath(_ path: String) -> Bool {
        let components = URL(fileURLWithPath: path).pathComponents
        for comp in components {
            if secretDirs.contains(comp) { return true }
        }
        let name = URL(fileURLWithPath: path).lastPathComponent.lowercased()
        for pat in secretNamePatterns {
            if fnmatch(pat, name, 0) == 0 { return true }
        }
        return false
    }

    public static func search(query: String, limit: Int = 50) -> [FileCandidate] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        // Direct path navigation (`~/Downloads/foo` or `/etc/hos`)
        if isPathLike(trimmed) {
            return searchByPathPrefix(trimmed, limit: limit)
        }

        let bounded = String(trimmed.prefix(256))
        let terms = Array(bounded.split(whereSeparator: \.isWhitespace).map(String.init).prefix(8))
        guard !terms.isEmpty else { return [] }

        let home = NSHomeDirectory()
        // Build mdfind predicate matching kMDItemFSName (case-insensitive) for all terms
        let predicates = terms.map { term -> String in
            let escaped = term
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "\"", with: "\\\"")
            return "kMDItemFSName == \"*\(escaped)*\"cd"
        }
        let predicate = predicates.joined(separator: " && ")

        let res = ProcessRunner.run(
            executable: "/usr/bin/mdfind",
            arguments: ["-onlyin", home, predicate],
            maxBytes: 256 * 1024,
            timeout: 2.0
        )

        let raw = String(data: res.stdout, encoding: .utf8) ?? ""
        let fm = FileManager.default
        var candidates: [FileCandidate] = []
        candidates.reserveCapacity(min(400, limit * 4))

        for line in raw.split(separator: "\n") {
            if candidates.count >= 400 { break }
            let path = String(line)
            guard !path.isEmpty, path.count <= 1024 else { continue }
            // Skip macOS Library noise unless user explicitly searched Library
            if path.contains("/Library/") && !bounded.lowercased().contains("library") { continue }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: path, isDirectory: &isDir) else { continue }
            let url = URL(fileURLWithPath: path)
            candidates.append(FileCandidate(
                path: path,
                name: url.lastPathComponent,
                dir: url.deletingLastPathComponent().path,
                isDir: isDir.boolValue
            ))
        }

        let ranked = FileRankEngine.rank(candidates, pattern: bounded, searchRoot: home, maxTerms: 8)
        return Array(ranked.prefix(limit))
    }

    private static func searchByPathPrefix(_ raw: String, limit: Int) -> [FileCandidate] {
        let expanded = expandPath(raw)
        let fm = FileManager.default
        var isDir: ObjCBool = false

        let searchDir: String
        let filterTerm: String
        if expanded.hasSuffix("/") || (fm.fileExists(atPath: expanded, isDirectory: &isDir) && isDir.boolValue) {
            searchDir = expanded
            filterTerm = ""
        } else {
            let url = URL(fileURLWithPath: expanded)
            searchDir = url.deletingLastPathComponent().path
            filterTerm = url.lastPathComponent
        }

        guard let entries = try? fm.contentsOfDirectory(atPath: searchDir) else { return [] }
        var candidates: [FileCandidate] = []
        for name in entries {
            if name.hasPrefix(".") && !filterTerm.hasPrefix(".") { continue }
            if !filterTerm.isEmpty && !name.lowercased().contains(filterTerm.lowercased()) { continue }
            let full = (searchDir as NSString).appendingPathComponent(name)
            var d: ObjCBool = false
            fm.fileExists(atPath: full, isDirectory: &d)
            candidates.append(FileCandidate(path: full, name: name, dir: searchDir, isDir: d.boolValue))
            if candidates.count >= 400 { break }
        }
        let ranked = FileRankEngine.rank(candidates, pattern: filterTerm, searchRoot: searchDir)
        return Array(ranked.prefix(limit))
    }

    public static func browseDirectory(path: String, maxEntries: Int = maxBrowseEntries) -> (entries: [FolderEntry], truncated: Bool, hidden: Bool) {
        if isSecretPath(path) {
            return ([], false, true)
        }
        let fm = FileManager.default
        let url = URL(fileURLWithPath: path)
        guard let urls = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return ([], false, false)
        }

        let sorted = urls.sorted { a, b in
            let aDir = (try? a.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            let bDir = (try? b.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if aDir != bDir { return aDir }
            return a.lastPathComponent.localizedCaseInsensitiveCompare(b.lastPathComponent) == .orderedAscending
        }

        let truncated = sorted.count > maxEntries
        let entries = sorted.prefix(maxEntries).map { u -> FolderEntry in
            let rv = try? u.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey])
            return FolderEntry(
                name: u.lastPathComponent,
                path: u.path,
                isDir: rv?.isDirectory ?? false,
                size: rv?.fileSize.map(Int64.init),
                modifiedAt: rv?.contentModificationDate
            )
        }
        return (entries, truncated, false)
    }

    public static func preview(path: String) -> PreviewContent {
        let url = URL(fileURLWithPath: path)
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: path, isDirectory: &isDir) else {
            return .info(title: url.lastPathComponent, subtitle: path, badge: "Mancante", metadata: [], body: "File non trovato.")
        }

        let attrs = try? fm.attributesOfItem(atPath: path)
        let size = (attrs?[.size] as? NSNumber)?.int64Value
        let modDate = attrs?[.modificationDate] as? Date
        var meta: [PreviewMetadataItem] = [
            PreviewMetadataItem(label: "Percorso", value: abbreviateHome(path))
        ]
        if let size, !isDir.boolValue {
            meta.append(PreviewMetadataItem(label: "Dimensione", value: ByteCountFormatter.string(fromByteCount: size, countStyle: .file)))
        }
        if let modDate {
            let f = DateFormatter()
            f.locale = Locale(identifier: "it_IT")
            f.dateStyle = .medium
            f.timeStyle = .short
            meta.append(PreviewMetadataItem(label: "Modificato", value: f.string(from: modDate)))
        }

        if isSecretPath(path) {
            return .hiddenFile(
                title: url.lastPathComponent,
                path: path,
                metadata: meta,
                reason: "Contenuto nascosto per file privati o credenziali."
            )
        }

        if isDir.boolValue {
            let result = browseDirectory(path: path, maxEntries: 24)
            return .directory(title: url.lastPathComponent, path: path, entries: result.entries, truncated: result.truncated)
        }

        let ext = url.pathExtension.lowercased()
        if imageExtensions.contains(ext) {
            if let s = size, s <= 32 * 1024 * 1024 {
                return .imageFile(title: url.lastPathComponent, path: path, metadata: meta)
            }
        }

        // Try bounded UTF-8 text read
        if let handle = try? FileHandle(forReadingFrom: url) {
            defer { try? handle.close() }
            if let data = try? handle.read(upToCount: maxPreviewBytes), !data.isEmpty {
                // Reject binary NUL bytes
                if !data.contains(0), let text = String(data: data, encoding: .utf8) {
                    let allLines = text.components(separatedBy: .newlines)
                    let truncated = allLines.count > maxPreviewLines || (size ?? 0) > Int64(maxPreviewBytes)
                    let clipped = allLines.prefix(maxPreviewLines).map { String($0.prefix(240)) }.joined(separator: "\n")
                    return .textFile(title: url.lastPathComponent, path: path, metadata: meta, text: clipped, truncated: truncated)
                }
            }
        }

        return .info(
            title: url.lastPathComponent,
            subtitle: abbreviateHome(url.deletingLastPathComponent().path),
            badge: ext.isEmpty ? "File" : ext.uppercased(),
            metadata: meta,
            body: "File binario — premi Invio per aprirlo."
        )
    }

    public static func abbreviateHome(_ path: String) -> String {
        let home = NSHomeDirectory()
        if path == home { return "~" }
        if path.hasPrefix(home + "/") {
            return "~" + String(path.dropFirst(home.count))
        }
        return path
    }
}
