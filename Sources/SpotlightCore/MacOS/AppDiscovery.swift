import Foundation
import AppKit

public struct DiscoveredApp: Identifiable, Hashable, Sendable {
    public var id: String { stableId }
    public let stableId: String
    public let name: String
    public let path: String
    public let bundleId: String
    public let keywords: String
}

/// Scans standard macOS application folders without requiring elevated permissions.
public enum AppDiscovery {
    private static let roots: [String] = [
        "/Applications",
        "/System/Applications",
        "/System/Applications/Utilities",
        "/Applications/Utilities",
        "\(NSHomeDirectory())/Applications",
        "/System/Library/CoreServices/Applications"
    ]

    private static let pinnedSystemApps: [String] = [
        "/System/Library/CoreServices/Finder.app"
    ]

    public static func scan() -> [DiscoveredApp] {
        let fm = FileManager.default
        var found: [DiscoveredApp] = []
        var seenPaths: Set<String> = []
        var seenBundleIds: Set<String> = []

        func inspectBundle(at url: URL) {
            let path = url.standardizedFileURL.path
            guard seenPaths.insert(path).inserted else { return }
            let bundle = Bundle(url: url)
            let bundleId = bundle?.bundleIdentifier ?? ""
            if !bundleId.isEmpty && !seenBundleIds.insert(bundleId).inserted {
                return
            }

            let info = bundle?.infoDictionary ?? [:]
            let displayName = (bundle?.localizedInfoDictionary?["CFBundleDisplayName"] as? String)
                ?? (info["CFBundleDisplayName"] as? String)
                ?? (info["CFBundleName"] as? String)
                ?? url.deletingPathExtension().lastPathComponent
            let cleanName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanName.isEmpty else { return }

            let fileBase = url.deletingPathExtension().lastPathComponent
            let category = (info["LSApplicationCategoryType"] as? String)?
                .replacingOccurrences(of: "public.app-category.", with: "")
                .replacingOccurrences(of: "-", with: " ") ?? ""
            let kw = [fileBase, bundleId, category].filter { !$0.isEmpty }.joined(separator: " ")

            let stable = "app:\(bundleId.isEmpty ? path : bundleId)"
            found.append(DiscoveredApp(
                stableId: stable,
                name: cleanName,
                path: path,
                bundleId: bundleId,
                keywords: kw
            ))
        }

        for pinned in pinnedSystemApps {
            if fm.fileExists(atPath: pinned) {
                inspectBundle(at: URL(fileURLWithPath: pinned))
            }
        }

        for root in roots {
            let rootURL = URL(fileURLWithPath: root)
            guard let items = try? fm.contentsOfDirectory(
                at: rootURL,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for item in items {
                if item.pathExtension.lowercased() == "app" {
                    inspectBundle(at: item)
                } else {
                    // Check one subfolder level (e.g. /Applications/Setapp or vendor folders)
                    let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                    if isDir, let nested = try? fm.contentsOfDirectory(at: item, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                        for child in nested where child.pathExtension.lowercased() == "app" {
                            inspectBundle(at: child)
                        }
                    }
                }
            }
        }

        return found.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public static func launch(path: String) {
        let url = URL(fileURLWithPath: path)
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config)
    }

    public static func revealInFinder(path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}
