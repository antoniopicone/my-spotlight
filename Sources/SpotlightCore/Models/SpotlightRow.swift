import Foundation

public enum ResultType: String, Codable, Hashable, Sendable {
    case bang
    case view
    case intent
    case app
    case action
    case file
    case window
    case clipboard
    case web
    case noop
}

public enum RowKind: String, Codable, Hashable, Sendable {
    case app
    case window
    case file
    case action
    case quicklink
    case calc
    case unit
    case currency
    case reminder
    case calendar
    case clipboard
    case web
    case url
    case spotifyJam
    case tldr
    case view
    case ports
    case ssh
    case docker
    case services
    case mounts
    case audio
    case wifi
    case bluetooth
    case top
    case aiPrompt
    case spotlightSettings
    case spotlightData
    case spotlightTour
    case noop
}

public enum RowIcon: Hashable, Sendable {
    case sfSymbol(String)
    case appPath(String)
    case filePath(String)
    case emoji(String)
}

public struct RowPayload: Hashable, Sendable {
    public var stringValue: String = ""
    public var secondaryValue: String = ""
    public var url: String = ""
    public var path: String = ""
    public var dir: String = ""
    public var isDir: Bool = false
    public var bundleId: String = ""
    public var pid: Int32 = 0
    public var windowId: UInt32 = 0
    public var windowTitle: String = ""
    public var argv: [String] = []
    public var terminalArgv: [String] = []
    public var holdOnExitCode: Int32? = nil
    public var toggleId: String? = nil
    public var clipboardId: String = ""
    public var query: String = ""
    public var date: Date? = nil
    public var endDate: Date? = nil
    public var allDay: Bool = false
    public var durationMinutes: Int = 60
    public var relatedTexts: [String] = []
    public var currencyBase: String = ""
    public var currencyQuote: String = ""
    public var currencyAmount: Double = 0
    public var extra: [String: String] = [:]

    public init() {}
}

public struct SpotlightRow: Identifiable, Hashable, Sendable {
    public let id: String
    public var stableId: String
    public var kind: RowKind
    public var resultType: ResultType
    public var title: String
    public var subtitle: String
    public var section: String
    public var accessory: String
    public var icon: RowIcon
    public var primaryLabel: String
    public var secondaryLabel: String
    public var confirm: Bool
    public var toggleId: String?
    public var toggleState: Bool?
    public var textMatch: Double
    public var recencyBonus: Double
    public var frequencyBonus: Double
    public var contextBonus: Double
    public var tieRank: Double?
    public var keywords: String
    public var payload: RowPayload

    public init(
        key: String,
        stableId: String? = nil,
        kind: RowKind,
        resultType: ResultType,
        title: String,
        subtitle: String = "",
        section: String = "",
        accessory: String = "",
        icon: RowIcon = .sfSymbol("magnifyingglass"),
        primaryLabel: String = "Open",
        secondaryLabel: String = "",
        confirm: Bool = false,
        toggleId: String? = nil,
        toggleState: Bool? = nil,
        textMatch: Double = 0,
        recencyBonus: Double = 0,
        frequencyBonus: Double = 0,
        contextBonus: Double = 0,
        tieRank: Double? = nil,
        keywords: String = "",
        payload: RowPayload = RowPayload()
    ) {
        self.id = key
        self.stableId = stableId ?? key
        self.kind = kind
        self.resultType = resultType
        self.title = title
        self.subtitle = subtitle
        self.section = section
        self.accessory = accessory
        self.icon = icon
        self.primaryLabel = primaryLabel
        self.secondaryLabel = secondaryLabel
        self.confirm = confirm
        self.toggleId = toggleId
        self.toggleState = toggleState
        self.textMatch = textMatch
        self.recencyBonus = recencyBonus
        self.frequencyBonus = frequencyBonus
        self.contextBonus = contextBonus
        self.tieRank = tieRank
        self.keywords = keywords
        self.payload = payload
    }
}
