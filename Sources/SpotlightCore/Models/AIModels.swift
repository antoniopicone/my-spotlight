import Foundation

public struct AICommandItem: Identifiable, Codable, Hashable, Sendable {
    public var id: String { command }
    public let command: String
    public let explanation: String

    public init(command: String, explanation: String) {
        self.command = command
        self.explanation = explanation
    }
}

public struct AIResponse: Sendable {
    public let kind: String // answer, command, steps
    public let text: String
    public let commands: [AICommandItem]
    public let artifacts: [AIArtifact]
    public let warnings: [String]

    public init(kind: String, text: String, commands: [AICommandItem], artifacts: [AIArtifact], warnings: [String] = []) {
        self.kind = kind
        self.text = text
        self.commands = commands
        self.artifacts = artifacts
        self.warnings = warnings
    }
}

public enum AIArtifact: Identifiable, Sendable {
    case map(MapArtifactData)
    case weather(WeatherArtifactData)
    case palette(PaletteArtifactData)
    case chart(ChartArtifactData)
    case comparison(ComparisonArtifactData)
    case timeline(TimelineArtifactData)
    case diagram(DiagramArtifactData)
    case checklist(ChecklistArtifactData)
    case dashboard(DashboardArtifactData)
    case places(PlacesArtifactData)
    case diff(DiffArtifactData)
    case gallery(GalleryArtifactData)

    public var id: String {
        switch self {
        case .map(let d): return "map:\(d.title):\(d.latitude),\(d.longitude)"
        case .weather(let d): return "weather:\(d.variant):\(d.location)"
        case .palette(let d): return "palette:\(d.title)"
        case .chart(let d): return "chart:\(d.variant):\(d.title)"
        case .comparison(let d): return "comparison:\(d.title)"
        case .timeline(let d): return "timeline:\(d.title)"
        case .diagram(let d): return "diagram:\(d.title)"
        case .checklist(let d): return "checklist:\(d.id)"
        case .dashboard(let d): return "dashboard:\(d.focus):\(d.title)"
        case .places(let d): return "places:\(d.title)"
        case .diff(let d): return "diff:\(d.title)"
        case .gallery(let d): return "gallery:\(d.title)"
        }
    }
}

public struct MapArtifactData: Sendable {
    public let title: String
    public let latitude: Double
    public let longitude: Double
    public let zoom: Int
    public var osmURL: String {
        "https://www.openstreetmap.org/?mlat=\(latitude)&mlon=\(longitude)#map=\(zoom)/\(latitude)/\(longitude)"
    }
}

public struct WeatherDayData: Identifiable, Sendable {
    public var id: String { date }
    public let date: String
    public let summary: String
    public let temperatureC: Double?
    public let lowC: Double?
    public let highC: Double?
    public let rainPercent: Double?
}

public struct WeatherArtifactData: Sendable {
    public let variant: String // current, rain, forecast, unavailable
    public let location: String
    public let sourceUrl: String
    public let retrievedAt: String
    public let days: [WeatherDayData]
    public let message: String?
}

public struct PaletteColorData: Identifiable, Sendable {
    public var id: String { "\(label)-\(hex)" }
    public let label: String
    public let hex: String
}

public struct PaletteArtifactData: Sendable {
    public let title: String
    public let colors: [PaletteColorData]
}

public struct ChartSeriesData: Identifiable, Sendable {
    public var id: String { label }
    public let label: String
    public let values: [Double]
}

public struct ChartArtifactData: Sendable {
    public let title: String
    public let variant: String // line, bar, donut
    public let labels: [String]
    public let series: [ChartSeriesData]
    public let unit: String
    public let note: String
    public let sourceUrl: String
    public let retrievedAt: String
}

public struct ComparisonFact: Sendable {
    public let label: String
    public let value: String
}

public struct ComparisonOption: Identifiable, Sendable {
    public var id: String { name }
    public let name: String
    public let price: String
    public let summary: String
    public let pros: [String]
    public let cons: [String]
    public let facts: [ComparisonFact]
    public let sourceUrl: String
    public let recommended: Bool
}

public struct ComparisonArtifactData: Sendable {
    public let title: String
    public let note: String
    public let options: [ComparisonOption]
    public let retrievedAt: String
}

public struct TimelineEntryData: Identifiable, Sendable {
    public let id: Int
    public let when: String
    public let title: String
    public let description: String
    public let status: String // planned, current, done
    public let sourceUrl: String
}

public struct TimelineArtifactData: Sendable {
    public let title: String
    public let note: String
    public let entries: [TimelineEntryData]
    public let retrievedAt: String
}

public struct DiagramNodeData: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let column: Int
    public let row: Int
}

public struct DiagramEdgeData: Identifiable, Sendable {
    public var id: String { "\(from)->\(to)" }
    public let from: String
    public let to: String
    public let label: String
}

public struct DiagramArtifactData: Sendable {
    public let title: String
    public let note: String
    public let nodes: [DiagramNodeData]
    public let edges: [DiagramEdgeData]
    public let sourceUrl: String
    public let retrievedAt: String
}

public struct ChecklistItemData: Identifiable, Sendable {
    public let id: Int
    public let title: String
    public let description: String
}

public struct ChecklistArtifactData: Sendable {
    public let id: String
    public let title: String
    public let note: String
    public let items: [ChecklistItemData]
    public let sourceUrl: String
    public let retrievedAt: String
}

public struct DashboardFilesystem: Identifiable, Sendable {
    public var id: String { mountPoint }
    public let mountPoint: String
    public let usedBytes: UInt64
    public let totalBytes: UInt64
    public var usedPercent: Double { totalBytes > 0 ? Double(usedBytes) / Double(totalBytes) * 100.0 : 0 }
}

public struct DashboardFolder: Identifiable, Sendable {
    public var id: String { name }
    public let name: String
    public let bytes: UInt64
}

public struct DashboardSnapshotData: Sendable {
    public let capturedAt: String
    public let cpuPercent: Double?
    public let cpuCores: Int
    public let memoryUsedBytes: UInt64?
    public let memoryTotalBytes: UInt64?
    public let filesystems: [DashboardFilesystem]
    public let homeFolders: [DashboardFolder]
    public let storagePartial: Bool
    public let serviceTotal: Int?
    public let serviceRunning: Int?
    public let serviceFailed: Int?
    public let servicesPartial: Bool
}

public struct DashboardArtifactData: Sendable {
    public let title: String
    public let focus: String // all, cpu, memory, storage, services
    public var snapshot: DashboardSnapshotData?
}

public struct PlaceData: Identifiable, Sendable {
    public var id: String { "\(name)-\(address)" }
    public let name: String
    public let category: String
    public let address: String
    public let hours: String
    public let summary: String
    public let rating: Double?
    public let ratingSource: String
    public let sourceUrl: String
    public let mapUrl: String
}

public struct PlacesArtifactData: Sendable {
    public let title: String
    public let note: String
    public let places: [PlaceData]
    public let retrievedAt: String
}

public struct DiffRow: Identifiable, Sendable {
    public let id: Int
    public let kind: String // hunk, meta, added, removed, context
    public let text: String
    public let oldLine: String
    public let newLine: String
}

public struct DiffFileData: Identifiable, Sendable {
    public var id: String { path }
    public let path: String
    public let before: String
    public let after: String
    public let rows: [DiffRow]
    public let added: Int
    public let removed: Int
    public let unifiedDiff: String
}

public struct DiffArtifactData: Sendable {
    public let title: String
    public let note: String
    public let files: [DiffFileData]
}

public struct GalleryImageData: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let description: String
    public let credit: String
    public let imageUrl: String
    public let sourceUrl: String
    public var localPreviewPath: String?
    public var unavailableReason: String?
}

public struct GalleryArtifactData: Sendable {
    public let title: String
    public let note: String
    public var images: [GalleryImageData]
}
