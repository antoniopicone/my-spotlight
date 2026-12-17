import Foundation
import CryptoKit

public enum ArtifactValidationError: Error, LocalizedError {
    case invalid(String)
    public var errorDescription: String? {
        switch self { case .invalid(let msg): return msg }
    }
}

/// Validates every AI artifact object against strict bounds before it reaches the UI.
public enum ArtifactValidator {
    public static func isUnsafe(_ scalar: UnicodeScalar) -> Bool {
        let v = scalar.value
        return v < 32 || (v >= 127 && v <= 159) || scalar.properties.generalCategory == .format
    }

    public static func text(_ raw: Any?, limit: Int = 160) throws -> String {
        guard let str = raw as? String else { throw ArtifactValidationError.invalid("text must be a string") }
        let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty && trimmed.count <= limit else {
            throw ArtifactValidationError.invalid("text must contain 1–\(limit) characters")
        }
        if str.unicodeScalars.contains(where: isUnsafe) {
            throw ArtifactValidationError.invalid("invalid artifact text")
        }
        return trimmed
    }

    public static func number(_ raw: Any?) throws -> Double {
        if let n = raw as? NSNumber {
            if CFGetTypeID(n) == CFBooleanGetTypeID() {
                throw ArtifactValidationError.invalid("invalid artifact number")
            }
            let d = n.doubleValue
            guard d.isFinite && abs(d) <= 1e15 else {
                throw ArtifactValidationError.invalid("invalid artifact number")
            }
            return d
        }
        throw ArtifactValidationError.invalid("invalid artifact number")
    }

    public static func strictInt(_ raw: Any?) throws -> Int {
        guard let n = raw as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else {
            throw ArtifactValidationError.invalid("invalid integer")
        }
        let d = n.doubleValue
        guard d.isFinite && d == d.rounded() else {
            throw ArtifactValidationError.invalid("invalid integer")
        }
        return Int(d)
    }

    public static func strictBool(_ raw: Any?) throws -> Bool {
        guard let n = raw as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() else {
            throw ArtifactValidationError.invalid("invalid boolean")
        }
        return n.boolValue
    }

    public static func sourceURL(_ raw: Any?) throws -> String {
        if let s = raw as? String, s.isEmpty { return "" }
        let value = try text(raw, limit: 2048)
        guard !value.contains(where: \.isWhitespace),
              let url = URL(string: value),
              url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil else {
            throw ArtifactValidationError.invalid("invalid artifact source")
        }
        return value
    }

    public static func isoTimestamp() -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withFullDate, .withTime, .withColonSeparatorInTime, .withTimeZone]
        return f.string(from: Date())
    }

    public static func validate(_ item: [String: Any], allowWeather: Bool = false, weatherRequest: Bool = false) throws -> AIArtifact? {
        guard let type = item["type"] as? String else { return nil }
        if type == "weather" && !allowWeather { return nil }
        if type == "map" && weatherRequest { return nil }

        switch type {
        case "map": return .map(try validateMap(item))
        case "weather": return .weather(try validateWeather(item))
        case "palette": return .palette(try validatePalette(item))
        case "chart": return .chart(try validateChart(item))
        case "comparison": return .comparison(try validateComparison(item))
        case "timeline": return .timeline(try validateTimeline(item))
        case "diagram": return .diagram(try validateDiagram(item))
        case "checklist": return .checklist(try validateChecklist(item))
        case "dashboard": return .dashboard(try validateDashboard(item))
        case "places": return .places(try validatePlaces(item))
        case "diff": return .diff(try validateDiff(item))
        case "gallery": return .gallery(try validateGallery(item))
        default: return nil
        }
    }

    // MARK: - Individual Validators

    public static func validateMap(_ item: [String: Any]) throws -> MapArtifactData {
        let title = try text(item["title"], limit: 120)
        let lat = try number(item["latitude"])
        let lon = try number(item["longitude"])
        let zoom = try strictInt(item["zoom"])
        guard (-85...85).contains(lat), (-180...180).contains(lon), !(lat == 0 && lon == 0), (2...17).contains(zoom) else {
            throw ArtifactValidationError.invalid("AI returned an invalid map")
        }
        return MapArtifactData(title: title, latitude: lat, longitude: lon, zoom: zoom)
    }

    public static func validatePalette(_ item: [String: Any]) throws -> PaletteArtifactData {
        let title = try text(item["title"])
        guard let colors = item["colors"] as? [[String: Any]], (2...8).contains(colors.count) else {
            throw ArtifactValidationError.invalid("a palette needs 2–8 colors")
        }
        var clean: [PaletteColorData] = []
        for c in colors {
            guard let hex = c["hex"] as? String,
                  hex.range(of: #"^#[0-9a-fA-F]{6}$"#, options: .regularExpression) != nil else {
                throw ArtifactValidationError.invalid("invalid palette color")
            }
            clean.append(PaletteColorData(label: try text(c["label"], limit: 40), hex: hex.uppercased()))
        }
        return PaletteArtifactData(title: title, colors: clean)
    }

    public static func validateChart(_ item: [String: Any]) throws -> ChartArtifactData {
        guard let variant = item["variant"] as? String, ["line", "bar", "donut"].contains(variant),
              let labelsRaw = item["labels"] as? [Any],
              let seriesRaw = item["series"] as? [[String: Any]] else {
            throw ArtifactValidationError.invalid("invalid chart dimensions")
        }
        let maxLabels = variant == "donut" ? 8 : (variant == "bar" ? 12 : 24)
        let maxSeries = variant == "donut" ? 1 : 4
        guard (2...maxLabels).contains(labelsRaw.count), (1...maxSeries).contains(seriesRaw.count) else {
            throw ArtifactValidationError.invalid("invalid chart dimensions")
        }
        let labels = try labelsRaw.map { try text($0, limit: 48) }
        var series: [ChartSeriesData] = []
        for entry in seriesRaw {
            guard let valsRaw = entry["values"] as? [Any], valsRaw.count == labels.count else {
                throw ArtifactValidationError.invalid("invalid chart series")
            }
            let vals = try valsRaw.map(number)
            if variant == "donut" && (vals.contains { $0 < 0 } || vals.reduce(0, +) <= 0) {
                throw ArtifactValidationError.invalid("invalid donut values")
            }
            series.append(ChartSeriesData(label: try text(entry["label"], limit: 48), values: vals))
        }
        let url = try sourceURL(item["sourceUrl"])
        guard let unit = item["unit"] as? String, unit.count <= 20, !unit.unicodeScalars.contains(where: isUnsafe) else {
            throw ArtifactValidationError.invalid("invalid chart unit")
        }
        return ChartArtifactData(
            title: try text(item["title"]),
            variant: variant,
            labels: labels,
            series: series,
            unit: unit,
            note: try text(item["note"], limit: 240),
            sourceUrl: url,
            retrievedAt: url.isEmpty ? "" : isoTimestamp()
        )
    }

    public static func validateComparison(_ item: [String: Any]) throws -> ComparisonArtifactData {
        guard let optsRaw = item["options"] as? [[String: Any]], (2...4).contains(optsRaw.count) else {
            throw ArtifactValidationError.invalid("a comparison needs 2–4 options")
        }
        var clean: [ComparisonOption] = []
        for o in optsRaw {
            let rec = try strictBool(o["recommended"])
            guard let prosRaw = o["pros"] as? [Any], (1...4).contains(prosRaw.count),
                  let consRaw = o["cons"] as? [Any], (1...4).contains(consRaw.count),
                  let factsRaw = o["facts"] as? [[String: Any]], factsRaw.count <= 5 else {
                throw ArtifactValidationError.invalid("invalid comparison details")
            }
            let pros = try prosRaw.map { try text($0, limit: 120) }
            let cons = try consRaw.map { try text($0, limit: 120) }
            let facts = try factsRaw.map {
                ComparisonFact(label: try text($0["label"], limit: 40), value: try text($0["value"], limit: 100))
            }
            clean.append(ComparisonOption(
                name: try text(o["name"], limit: 80),
                price: try text(o["price"], limit: 60),
                summary: try text(o["summary"], limit: 200),
                pros: pros,
                cons: cons,
                facts: facts,
                sourceUrl: try sourceURL(o["sourceUrl"]),
                recommended: rec
            ))
        }
        if clean.filter(\.recommended).count > 1 {
            throw ArtifactValidationError.invalid("multiple comparison recommendations")
        }
        let hasSrc = clean.contains { !$0.sourceUrl.isEmpty }
        return ComparisonArtifactData(
            title: try text(item["title"]),
            note: try text(item["note"], limit: 240),
            options: clean,
            retrievedAt: hasSrc ? isoTimestamp() : ""
        )
    }

    public static func validateTimeline(_ item: [String: Any]) throws -> TimelineArtifactData {
        guard let raw = item["entries"] as? [[String: Any]], (1...12).contains(raw.count) else {
            throw ArtifactValidationError.invalid("a timeline needs 1–12 entries")
        }
        var clean: [TimelineEntryData] = []
        for (i, e) in raw.enumerated() {
            guard let status = e["status"] as? String, ["planned", "current", "done"].contains(status) else {
                throw ArtifactValidationError.invalid("invalid timeline entry")
            }
            clean.append(TimelineEntryData(
                id: i,
                when: try text(e["when"], limit: 60),
                title: try text(e["title"], limit: 100),
                description: try text(e["description"], limit: 240),
                status: status,
                sourceUrl: try sourceURL(e["sourceUrl"])
            ))
        }
        let hasSrc = clean.contains { !$0.sourceUrl.isEmpty }
        return TimelineArtifactData(
            title: try text(item["title"]),
            note: try text(item["note"], limit: 240),
            entries: clean,
            retrievedAt: hasSrc ? isoTimestamp() : ""
        )
    }

    public static func validateDiagram(_ item: [String: Any]) throws -> DiagramArtifactData {
        guard let nodesRaw = item["nodes"] as? [[String: Any]], (2...10).contains(nodesRaw.count),
              let edgesRaw = item["edges"] as? [[String: Any]], (1...16).contains(edgesRaw.count) else {
            throw ArtifactValidationError.invalid("a diagram needs 2–10 nodes and 1–16 connections")
        }
        var nodes: [DiagramNodeData] = []
        var ids: Set<String> = []
        var positions: Set<String> = []
        for n in nodesRaw {
            guard let id = n["id"] as? String, id.range(of: #"^[A-Za-z0-9_-]{1,24}$"#, options: .regularExpression) != nil else {
                throw ArtifactValidationError.invalid("invalid diagram node")
            }
            let col = try strictInt(n["column"])
            let row = try strictInt(n["row"])
            let posKey = "\(col),\(row)"
            guard (0...2).contains(col), (0...5).contains(row), ids.insert(id).inserted, positions.insert(posKey).inserted else {
                throw ArtifactValidationError.invalid("diagram nodes must have unique IDs and grid positions")
            }
            nodes.append(DiagramNodeData(id: id, label: try text(n["label"], limit: 60), column: col, row: row))
        }
        var edges: [DiagramEdgeData] = []
        var pairs: Set<String> = []
        for e in edgesRaw {
            guard let from = e["from"] as? String, let to = e["to"] as? String,
                  ids.contains(from), ids.contains(to), from != to,
                  pairs.insert("\(from)->\(to)").inserted,
                  let label = e["label"] as? String, label.count <= 40,
                  !label.unicodeScalars.contains(where: isUnsafe) else {
                throw ArtifactValidationError.invalid("invalid diagram connection")
            }
            edges.append(DiagramEdgeData(from: from, to: to, label: label))
        }
        let url = try sourceURL(item["sourceUrl"])
        return DiagramArtifactData(
            title: try text(item["title"]),
            note: try text(item["note"], limit: 240),
            nodes: nodes,
            edges: edges,
            sourceUrl: url,
            retrievedAt: url.isEmpty ? "" : isoTimestamp()
        )
    }

    public static func validateChecklist(_ item: [String: Any]) throws -> ChecklistArtifactData {
        guard let raw = item["items"] as? [[String: Any]], (1...12).contains(raw.count) else {
            throw ArtifactValidationError.invalid("a checklist needs 1–12 tasks")
        }
        let title = try text(item["title"])
        var items: [ChecklistItemData] = []
        var hashInput = title
        for (i, e) in raw.enumerated() {
            let t = try text(e["title"], limit: 100)
            let d = try text(e["description"], limit: 240)
            items.append(ChecklistItemData(id: i, title: t, description: d))
            hashInput += "|\(t):\(d)"
        }
        let digest = SHA256.hash(data: Data(hashInput.utf8)).map { String(format: "%02x", $0) }.joined()
        let url = try sourceURL(item["sourceUrl"])
        return ChecklistArtifactData(
            id: String(digest.prefix(32)),
            title: title,
            note: try text(item["note"], limit: 240),
            items: items,
            sourceUrl: url,
            retrievedAt: url.isEmpty ? "" : isoTimestamp()
        )
    }

    public static func validateDashboard(_ item: [String: Any]) throws -> DashboardArtifactData {
        guard let focus = item["focus"] as? String, ["all", "cpu", "memory", "storage", "services"].contains(focus) else {
            throw ArtifactValidationError.invalid("invalid dashboard focus")
        }
        return DashboardArtifactData(title: try text(item["title"]), focus: focus, snapshot: nil)
    }

    public static func validatePlaces(_ item: [String: Any]) throws -> PlacesArtifactData {
        guard let raw = item["places"] as? [[String: Any]], (1...4).contains(raw.count) else {
            throw ArtifactValidationError.invalid("a places card needs 1–4 places")
        }
        var places: [PlaceData] = []
        for e in raw {
            let name = try text(e["name"], limit: 100)
            let address = try text(e["address"], limit: 180)
            let rating: Double?
            let ratingSource: String
            if e["rating"] == nil || e["rating"] is NSNull {
                rating = nil
                ratingSource = ""
            } else {
                let r = try number(e["rating"])
                guard (0...5).contains(r) else { throw ArtifactValidationError.invalid("invalid place rating") }
                rating = r
                ratingSource = try text(e["ratingSource"], limit: 60)
            }
            var allowed = CharacterSet.urlQueryAllowed
            allowed.remove(charactersIn: "&+=?#")
            let q = "\(name) \(address)".addingPercentEncoding(withAllowedCharacters: allowed) ?? name
            places.append(PlaceData(
                name: name,
                category: try text(e["category"], limit: 60),
                address: address,
                hours: try text(e["hours"], limit: 160),
                summary: try text(e["summary"], limit: 180),
                rating: rating,
                ratingSource: ratingSource,
                sourceUrl: try sourceURL(e["sourceUrl"]),
                mapUrl: "https://www.openstreetmap.org/search?query=\(q)"
            ))
        }
        let hasSrc = places.contains { !$0.sourceUrl.isEmpty }
        return PlacesArtifactData(
            title: try text(item["title"]),
            note: try text(item["note"], limit: 240),
            places: places,
            retrievedAt: hasSrc ? isoTimestamp() : ""
        )
    }

    public static func validateDiff(_ item: [String: Any]) throws -> DiffArtifactData {
        guard let raw = item["files"] as? [[String: Any]], (1...3).contains(raw.count) else {
            throw ArtifactValidationError.invalid("a diff needs 1–3 files")
        }
        var files: [DiffFileData] = []
        for entry in raw {
            let path = try text(entry["path"], limit: 160)
            guard let beforeRaw = entry["before"] as? String,
                  let afterRaw = entry["after"] as? String else {
                throw ArtifactValidationError.invalid("invalid diff contents")
            }
            for s in [beforeRaw, afterRaw] {
                let lines = s.components(separatedBy: .newlines)
                if s.count > 6000 || lines.count > 120 || lines.contains(where: { $0.count > 300 })
                    || s.unicodeScalars.contains(where: { isUnsafe($0) && !"\n\r\t".unicodeScalars.contains($0) }) {
                    throw ArtifactValidationError.invalid("invalid or oversized diff contents")
                }
            }
            let before = beforeRaw.replacingOccurrences(of: "\r\n", with: "\n")
            let after = afterRaw.replacingOccurrences(of: "\r\n", with: "\n")
            let built = buildDiff(path: path, before: before, after: after)
            files.append(built)
        }
        return DiffArtifactData(title: try text(item["title"]), note: try text(item["note"], limit: 240), files: files)
    }

    public static func validateGallery(_ item: [String: Any]) throws -> GalleryArtifactData {
        guard let raw = item["images"] as? [[String: Any]], (1...8).contains(raw.count) else {
            throw ArtifactValidationError.invalid("a gallery needs 1–8 images")
        }
        var images: [GalleryImageData] = []
        for e in raw {
            let imgURL = try sourceURL(e["imageUrl"])
            let srcURL = try sourceURL(e["sourceUrl"])
            guard !imgURL.isEmpty && !srcURL.isEmpty else {
                throw ArtifactValidationError.invalid("images need direct HTTPS and source URLs")
            }
            let hash = SHA256.hash(data: Data(imgURL.utf8)).map { String(format: "%02x", $0) }.joined()
            images.append(GalleryImageData(
                id: String(hash.prefix(24)),
                title: try text(e["title"], limit: 80),
                description: try text(e["description"], limit: 160),
                credit: try text(e["credit"], limit: 100),
                imageUrl: imgURL,
                sourceUrl: srcURL,
                localPreviewPath: nil,
                unavailableReason: nil
            ))
        }
        return GalleryArtifactData(title: try text(item["title"]), note: try text(item["note"], limit: 240), images: images)
    }

    public static func validateWeather(_ item: [String: Any]) throws -> WeatherArtifactData {
        guard let variant = item["variant"] as? String, ["current", "rain", "forecast"].contains(variant),
              let daysRaw = item["days"] as? [[String: Any]], (1...7).contains(daysRaw.count) else {
            throw ArtifactValidationError.invalid("AI returned invalid weather data")
        }
        if variant == "current" && daysRaw.count != 1 { throw ArtifactValidationError.invalid("invalid current weather") }
        if variant == "rain" && daysRaw.count != 2 { throw ArtifactValidationError.invalid("invalid rain weather") }

        let location = try text(item["location"], limit: 120)
        let source = try sourceURL(item["sourceUrl"])
        guard !source.isEmpty else { throw ArtifactValidationError.invalid("invalid weather source") }

        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(secondsFromGMT: 0)
        df.dateFormat = "yyyy-MM-dd"

        var cleanDays: [WeatherDayData] = []
        var parsedDates: [Date] = []
        for d in daysRaw {
            guard let dateStr = d["date"] as? String,
                  dateStr.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil,
                  let dt = df.date(from: dateStr) else {
                throw ArtifactValidationError.invalid("AI returned invalid weather date")
            }
            let summary = try text(d["summary"], limit: 100)
            func optRange(_ key: String, _ lo: Double, _ hi: Double) throws -> Double? {
                guard let v = d[key], !(v is NSNull) else { return nil }
                let n = try number(v)
                guard (lo...hi).contains(n) else { throw ArtifactValidationError.invalid("invalid weather range") }
                return n
            }
            let tempC = try optRange("temperatureC", -100, 65)
            let lowC = try optRange("lowC", -100, 65)
            let highC = try optRange("highC", -100, 65)
            let rain = try optRange("rainPercent", 0, 100)
            parsedDates.append(dt)
            cleanDays.append(WeatherDayData(date: dateStr, summary: summary, temperatureC: tempC, lowC: lowC, highC: highC, rainPercent: rain))
        }

        if Set(parsedDates).count != parsedDates.count || parsedDates != parsedDates.sorted() {
            throw ArtifactValidationError.invalid("AI returned incomplete weather data")
        }
        if variant == "current" && cleanDays[0].temperatureC == nil {
            throw ArtifactValidationError.invalid("AI returned incomplete weather data")
        }
        if variant == "rain" && cleanDays.contains(where: { $0.rainPercent == nil }) {
            throw ArtifactValidationError.invalid("AI returned incomplete weather data")
        }
        if variant == "forecast" {
            cleanDays = cleanDays.filter { $0.highC != nil || $0.lowC != nil }
            if cleanDays.isEmpty { throw ArtifactValidationError.invalid("AI returned incomplete weather data") }
        }
        return WeatherArtifactData(
            variant: variant,
            location: location,
            sourceUrl: source,
            retrievedAt: isoTimestamp(),
            days: cleanDays,
            message: nil
        )
    }

    // MARK: - Pure Swift Unified Diff Builder (LCS)
    public static func buildDiff(path: String, before: String, after: String) -> DiffFileData {
        if before == after {
            return DiffFileData(path: path, before: before, after: after, rows: [], added: 0, removed: 0, unifiedDiff: "")
        }
        let a = before.isEmpty ? [] : before.components(separatedBy: "\n")
        let b = after.isEmpty ? [] : after.components(separatedBy: "\n")

        // LCS DP (bounded to <=120 lines so 120x120 = 14k cells, instant)
        let m = a.count, n = b.count
        var dp = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1)
        if m > 0 && n > 0 {
            for i in stride(from: m - 1, through: 0, by: -1) {
                for j in stride(from: n - 1, through: 0, by: -1) {
                    if a[i] == b[j] {
                        dp[i][j] = dp[i + 1][j + 1] + 1
                    } else {
                        dp[i][j] = max(dp[i + 1][j], dp[i][j + 1])
                    }
                }
            }
        }

        var rawOps: [(kind: String, text: String, old: Int?, new: Int?)] = []
        var i = 0, j = 0
        while i < m && j < n {
            if a[i] == b[j] {
                rawOps.append(("context", a[i], i + 1, j + 1))
                i += 1; j += 1
            } else if dp[i + 1][j] >= dp[i][j + 1] {
                rawOps.append(("removed", a[i], i + 1, nil))
                i += 1
            } else {
                rawOps.append(("added", b[j], nil, j + 1))
                j += 1
            }
        }
        while i < m { rawOps.append(("removed", a[i], i + 1, nil)); i += 1 }
        while j < n { rawOps.append(("added", b[j], nil, j + 1)); j += 1 }

        // Group into hunks with 3 context lines
        let contextRadius = 3
        let changedIndices = rawOps.indices.filter { rawOps[$0].kind != "context" }
        var rows: [DiffRow] = []
        var unifiedLines = ["--- a/\(path)", "+++ b/\(path)"]
        var nextId = 0

        if !changedIndices.isEmpty {
            var ranges: [ClosedRange<Int>] = []
            for idx in changedIndices {
                let lo = max(0, idx - contextRadius)
                let hi = min(rawOps.count - 1, idx + contextRadius)
                if let last = ranges.last, lo <= last.upperBound + 1 {
                    ranges[ranges.count - 1] = last.lowerBound...max(last.upperBound, hi)
                } else {
                    ranges.append(lo...hi)
                }
            }

            for r in ranges {
                let slice = Array(rawOps[r])
                let oldStart = slice.compactMap(\.old).first ?? 0
                let oldCount = slice.filter { $0.kind != "added" }.count
                let newStart = slice.compactMap(\.new).first ?? 0
                let newCount = slice.filter { $0.kind != "removed" }.count
                let header = "@@ -\(oldStart),\(oldCount) +\(newStart),\(newCount) @@"
                rows.append(DiffRow(id: nextId, kind: "hunk", text: header, oldLine: "", newLine: ""))
                nextId += 1
                unifiedLines.append(header)

                for op in slice {
                    let prefix = op.kind == "added" ? "+" : (op.kind == "removed" ? "-" : " ")
                    unifiedLines.append(prefix + op.text)
                    rows.append(DiffRow(
                        id: nextId,
                        kind: op.kind,
                        text: op.text,
                        oldLine: op.old.map(String.init) ?? "",
                        newLine: op.new.map(String.init) ?? ""
                    ))
                    nextId += 1
                }
            }
        }

        let added = rows.filter { $0.kind == "added" }.count
        let removed = rows.filter { $0.kind == "removed" }.count
        return DiffFileData(
            path: path,
            before: before,
            after: after,
            rows: rows,
            added: added,
            removed: removed,
            unifiedDiff: unifiedLines.joined(separator: "\n") + "\n"
        )
    }
}
