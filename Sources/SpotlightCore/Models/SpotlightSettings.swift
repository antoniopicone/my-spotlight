import Foundation

public struct HotkeyConfig: Codable, Equatable, Hashable, Sendable {
    /// Carbon virtual key code (49 = Space)
    public var keyCode: UInt32
    /// Carbon modifier flags (optionKey = 2048, cmdKey = 256, controlKey = 4096, shiftKey = 512)
    public var modifiers: UInt32
    /// Human-readable display label (e.g. "⌥ Space")
    public var display: String

    public static let defaultOptionSpace = HotkeyConfig(keyCode: 49, modifiers: 2048, display: "⌥ Spazio")
    public static let controlSpace = HotkeyConfig(keyCode: 49, modifiers: 4096, display: "⌃ Spazio")
    public static let commandShiftSpace = HotkeyConfig(keyCode: 49, modifiers: 256 | 512, display: "⌘ ⇧ Spazio")

    public init(keyCode: UInt32, modifiers: UInt32, display: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.display = display
    }
}

public struct WeatherArtifactSettings: Codable, Equatable, Sendable {
    public var defaultLocation: String = ""

    public init(defaultLocation: String = "") {
        self.defaultLocation = defaultLocation
    }
}

public struct ArtifactSettings: Codable, Equatable, Sendable {
    public var weather: WeatherArtifactSettings = WeatherArtifactSettings()

    public init(weather: WeatherArtifactSettings = WeatherArtifactSettings()) {
        self.weather = weather
    }
}

public struct SpotlightSettings: Codable, Equatable, Sendable {
    // General
    public var hotkey: HotkeyConfig = .defaultOptionSpace
    public var tourCompleted: Bool = false

    // Search
    public var fileSearch: Bool = true
    public var fileSearchAlways: Bool = false
    public var clipboardSearch: Bool = true
    public var clipboardSearchAlways: Bool = false
    public var learningEnabled: Bool = true
    public var webSuggestions: Bool = false
    public var maxSuggestions: Int = 4
    public var searchEngine: String = "g"
    public var currencyRates: Bool = true
    public var defaultCurrency: String = ""
    public var maxResults: Int = 20
    public var maxApps: Int = 8

    // Appearance
    public var verticalPosition: Int = 35
    public var horizontalPosition: Int = 50
    public var previewPane: Bool = true
    public var reduceMotion: Bool = false

    // AI
    public var aiEnabled: Bool = false
    public var aiProvider: String = "claude"
    public var aiModel: String = ""
    public var aiEffort: String = ""
    public var aiWebSearch: Bool = false
    public var artifactSettings: ArtifactSettings = ArtifactSettings()

    public init() {}

    public mutating func normalize() {
        verticalPosition = min(100, max(0, verticalPosition))
        horizontalPosition = min(100, max(0, horizontalPosition))
        maxSuggestions = min(8, max(0, maxSuggestions))
        maxResults = min(50, max(8, maxResults))
        maxApps = min(24, max(3, maxApps))
        if aiProvider != "claude" && aiProvider != "codex" {
            aiProvider = "claude"
        }
        let validEfforts: Set<String> = ["", "low", "medium", "high", "xhigh", "max", "ultra"]
        if !validEfforts.contains(aiEffort) {
            aiEffort = ""
        }
        defaultCurrency = defaultCurrency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        artifactSettings.weather.defaultLocation = String(
            artifactSettings.weather.defaultLocation.trimmingCharacters(in: .whitespacesAndNewlines).prefix(120)
        )
    }
}

public enum SpotlightPaths {
    public static var appSupportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("Spotlight", isDirectory: true)
    }

    public static var cacheDirectory: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Caches")
        return base.appendingPathComponent("Spotlight", isDirectory: true)
    }

    public static var settingsURL: URL {
        appSupportDirectory.appendingPathComponent("settings.json")
    }

    public static var usageURL: URL {
        appSupportDirectory.appendingPathComponent("usage.json")
    }

    public static var clipboardURL: URL {
        appSupportDirectory.appendingPathComponent("clipboard.json")
    }

    public static var currencyCacheURL: URL {
        cacheDirectory.appendingPathComponent("currency-rates.json")
    }

    public static var galleryCacheDirectory: URL {
        cacheDirectory.appendingPathComponent("gallery", isDirectory: true)
    }

    public static var savedPicturesDirectory: URL {
        let pics = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Pictures")
        return pics.appendingPathComponent("Spotlight", isDirectory: true)
    }

    public static func ensureDirectories() {
        let fm = FileManager.default
        for dir in [appSupportDirectory, cacheDirectory, galleryCacheDirectory] {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }
}

public final class SettingsStore {
    private let url: URL

    public init(url: URL = SpotlightPaths.settingsURL) {
        self.url = url
    }

    public func load() -> SpotlightSettings {
        SpotlightPaths.ensureDirectories()
        guard let data = try? Data(contentsOf: url), data.count <= 64 * 1024 else {
            return SpotlightSettings()
        }
        var decoded = (try? JSONDecoder().decode(SpotlightSettings.self, from: data)) ?? SpotlightSettings()
        decoded.normalize()
        return decoded
    }

    public func save(_ settings: SpotlightSettings) throws {
        SpotlightPaths.ensureDirectories()
        var copy = settings
        copy.normalize()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(copy)
        try data.write(to: url, options: .atomic)
    }
}
