import SwiftUI
import AppKit
import MapKit
import SpotlightCore

struct ArtifactHostView: View {
    let artifact: AIArtifact
    @Binding var checklistState: [String: Set<Int>]
    let onOpenURL: (String) -> Void
    let onCopy: (String) -> Void
    let onGalleryAction: (String, String, String) -> Void // (id, localPath, "save"|"apply")
    let galleryStatus: [String: String]

    var body: some View {
        switch artifact {
        case .map(let d): MapArtifactView(data: d, onOpenURL: onOpenURL, onCopy: onCopy)
        case .weather(let d): WeatherArtifactView(data: d, onOpenURL: onOpenURL)
        case .palette(let d): PaletteArtifactView(data: d, onCopy: onCopy)
        case .chart(let d): ChartArtifactView(data: d, onOpenURL: onOpenURL)
        case .comparison(let d): ComparisonArtifactView(data: d, onOpenURL: onOpenURL, onCopy: onCopy)
        case .timeline(let d): TimelineArtifactView(data: d, onOpenURL: onOpenURL, onCopy: onCopy)
        case .diagram(let d): DiagramArtifactView(data: d, onOpenURL: onOpenURL)
        case .checklist(let d):
            ChecklistArtifactView(
                data: d,
                completed: Binding(
                    get: { checklistState[d.id] ?? [] },
                    set: { checklistState[d.id] = $0 }
                ),
                onCopy: onCopy,
                onOpenURL: onOpenURL
            )
        case .dashboard(let d): DashboardArtifactView(data: d, onCopy: onCopy)
        case .places(let d): PlacesArtifactView(data: d, onOpenURL: onOpenURL, onCopy: onCopy)
        case .diff(let d): DiffArtifactView(data: d, onCopy: onCopy)
        case .gallery(let d): GalleryArtifactView(data: d, onOpenURL: onOpenURL, onAction: onGalleryAction, statuses: galleryStatus)
        }
    }
}

struct ArtifactCardFrame<Content: View>: View {
    let title: String
    let icon: String
    let subtitle: String?
    let sourceURL: String?
    let onOpenURL: ((String) -> Void)?
    @ViewBuilder let content: () -> Content

    init(
        title: String,
        icon: String,
        subtitle: String? = nil,
        sourceURL: String? = nil,
        onOpenURL: ((String) -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.icon = icon
        self.subtitle = subtitle
        self.sourceURL = sourceURL
        self.onOpenURL = onOpenURL
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(SpotlightTheme.accent)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(SpotlightTheme.foreground)
                Spacer()
                if let url = sourceURL, !url.isEmpty, let open = onOpenURL {
                    Button("Fonte") { open(url) }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(SpotlightTheme.accentBlue)
                }
            }
            content()
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(SpotlightTheme.tertiary)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: SpotlightTheme.cardRadius)
                .fill(SpotlightTheme.cardFill)
                .overlay(RoundedRectangle(cornerRadius: SpotlightTheme.cardRadius).stroke(SpotlightTheme.cardBorder, lineWidth: 1))
        )
    }
}

// MARK: 1. Map
struct MapArtifactView: View {
    let data: MapArtifactData
    let onOpenURL: (String) -> Void
    let onCopy: (String) -> Void

    var body: some View {
        let coord = CLLocationCoordinate2D(latitude: data.latitude, longitude: data.longitude)
        let spanDelta = max(0.005, 360.0 / pow(2.0, Double(data.zoom)))
        let region = MKCoordinateRegion(center: coord, span: MKCoordinateSpan(latitudeDelta: spanDelta, longitudeDelta: spanDelta))

        ArtifactCardFrame(title: data.title, icon: "map", subtitle: String(format: "%.4f, %.4f (zoom %d)", data.latitude, data.longitude, data.zoom)) {
            Map(initialPosition: .region(region)) {
                Marker(data.title, coordinate: coord)
            }
            .frame(height: 170)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            HStack(spacing: 10) {
                Button("Apri su OpenStreetMap") { onOpenURL(data.osmURL) }
                    .buttonStyle(PillButtonStyle())
                Button("Copia coordinate") { onCopy("\(data.latitude), \(data.longitude)") }
                    .buttonStyle(PillButtonStyle())
            }
        }
    }
}

// MARK: 2. Weather
struct WeatherArtifactView: View {
    let data: WeatherArtifactData
    let onOpenURL: (String) -> Void

    var body: some View {
        ArtifactCardFrame(
            title: data.location,
            icon: "cloud.sun.fill",
            subtitle: data.retrievedAt.isEmpty ? nil : "Aggiornato \(data.retrievedAt)",
            sourceURL: data.sourceUrl,
            onOpenURL: onOpenURL
        ) {
            if data.variant == "unavailable" {
                Text(data.message ?? "Meteo non disponibile.")
                    .font(.system(size: 12))
                    .foregroundColor(SpotlightTheme.secondary)
            } else if data.variant == "current", let day = data.days.first {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(day.temperatureC.map { "\(Int($0.rounded()))°C" } ?? "—")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundColor(SpotlightTheme.foreground)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(day.summary).font(.system(size: 13, weight: .medium)).foregroundColor(SpotlightTheme.foreground)
                        if let rain = day.rainPercent {
                            Text("Pioggia \(Int(rain.rounded()))%").font(.system(size: 11)).foregroundColor(SpotlightTheme.secondary)
                        }
                    }
                }
            } else {
                VStack(spacing: 6) {
                    ForEach(data.days) { day in
                        HStack {
                            Text(day.date).font(.system(size: 12, design: .monospaced)).foregroundColor(SpotlightTheme.secondary).frame(width: 82, alignment: .leading)
                            Text(day.summary).font(.system(size: 12)).foregroundColor(SpotlightTheme.foreground).lineLimit(1)
                            Spacer()
                            if let rain = day.rainPercent {
                                Text("\(Int(rain.rounded()))% 💧").font(.system(size: 11)).foregroundColor(SpotlightTheme.accentBlue)
                            }
                            let lo = day.lowC.map { "\(Int($0.rounded()))°" } ?? "—"
                            let hi = day.highC.map { "\(Int($0.rounded()))°" } ?? "—"
                            Text("\(lo) / \(hi)")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundColor(SpotlightTheme.accent)
                        }
                    }
                }
            }
        }
    }
}

// MARK: 3. Palette
struct PaletteArtifactView: View {
    let data: PaletteArtifactData
    let onCopy: (String) -> Void

    var body: some View {
        ArtifactCardFrame(title: data.title, icon: "paintpalette") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 95), spacing: 8)], spacing: 8) {
                ForEach(data.colors) { c in
                    Button {
                        onCopy(c.hex)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color(hex: c.hex))
                                .frame(height: 36)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.15), lineWidth: 0.5))
                            Text(c.label).font(.system(size: 11, weight: .medium)).foregroundColor(SpotlightTheme.foreground).lineLimit(1)
                            Text(c.hex).font(.system(size: 10, design: .monospaced)).foregroundColor(SpotlightTheme.secondary)
                        }
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.04)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: 4. Chart (Line, Bar, Donut)
struct ChartArtifactView: View {
    let data: ChartArtifactData
    let onOpenURL: (String) -> Void
    @StateObject private var selectedIndex = LocalBox(0)

    private let palette: [Color] = [
        Color(red: 0.96, green: 0.72, blue: 0.44),
        Color(red: 0.45, green: 0.78, blue: 1.0),
        Color(red: 0.48, green: 0.88, blue: 0.62),
        Color(red: 0.86, green: 0.55, blue: 0.96),
        Color(red: 1.0, green: 0.54, blue: 0.54),
        Color(red: 0.96, green: 0.88, blue: 0.44),
        Color(red: 0.45, green: 0.90, blue: 0.88),
        Color(red: 0.76, green: 0.76, blue: 0.82)
    ]

    var body: some View {
        ArtifactCardFrame(title: data.title, icon: "chart.bar.xaxis", subtitle: data.note, sourceURL: data.sourceUrl, onOpenURL: onOpenURL) {
            if data.variant == "donut", let series = data.series.first {
                let total = max(1e-9, series.values.reduce(0, +))
                HStack(spacing: 16) {
                    Canvas { ctx, size in
                        let center = CGPoint(x: size.width / 2, y: size.height / 2)
                        let radius = min(size.width, size.height) / 2 - 4
                        var startAngle = -Double.pi / 2
                        for (idx, val) in series.values.enumerated() {
                            let angle = (val / total) * Double.pi * 2
                            var p = Path()
                            p.addArc(center: center, radius: radius, startAngle: .radians(startAngle), endAngle: .radians(startAngle + angle), clockwise: false)
                            ctx.stroke(p, with: .color(palette[idx % palette.count]), lineWidth: 18)
                            startAngle += angle
                        }
                    }
                    .frame(width: 110, height: 110)

                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(data.labels.enumerated()), id: \.offset) { idx, label in
                            let val = series.values[idx]
                            let pct = Int((val / total * 100).rounded())
                            HStack(spacing: 6) {
                                Circle().fill(palette[idx % palette.count]).frame(width: 8, height: 8)
                                Text(label).font(.system(size: 11)).foregroundColor(SpotlightTheme.foreground)
                                Spacer()
                                Text("\(UnitsEngine.formatNumber(val))\(data.unit.isEmpty ? "" : " \(data.unit)") (\(pct)%)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(SpotlightTheme.secondary)
                            }
                        }
                    }
                }
            } else {
                let allVals = data.series.flatMap(\.values)
                let minV = min(0, allVals.min() ?? 0)
                let maxV = max(1e-9, allVals.max() ?? 1)
                let span = max(1e-9, maxV - minV)

                VStack(alignment: .leading, spacing: 8) {
                    Canvas { ctx, size in
                        let h = size.height - 16
                        let w = size.width
                        let count = max(1, data.labels.count)
                        if data.variant == "line" {
                            for (si, s) in data.series.enumerated() {
                                var path = Path()
                                for (i, v) in s.values.enumerated() {
                                    let x = count > 1 ? CGFloat(i) / CGFloat(count - 1) * (w - 16) + 8 : w / 2
                                    let y = h - CGFloat((v - minV) / span) * (h - 12) + 6
                                    if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                                }
                                ctx.stroke(path, with: .color(palette[si % palette.count]), lineWidth: 2)
                            }
                        } else {
                            let groupW = w / CGFloat(count)
                            let barW = max(4, (groupW - 8) / CGFloat(max(1, data.series.count)))
                            for i in 0..<count {
                                for (si, s) in data.series.enumerated() {
                                    let v = s.values[i]
                                    let barH = max(2, CGFloat((v - minV) / span) * (h - 8))
                                    let x = CGFloat(i) * groupW + 4 + CGFloat(si) * barW
                                    let rect = CGRect(x: x, y: h - barH, width: max(3, barW - 2), height: barH)
                                    ctx.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(palette[si % palette.count]))
                                }
                            }
                        }
                    }
                    .frame(height: 130)

                    HStack {
                        ForEach(Array(data.labels.enumerated()), id: \.offset) { idx, label in
                            Button {
                                selectedIndex.value = idx
                            } label: {
                                Text(label)
                                    .font(.system(size: 10, weight: selectedIndex.value == idx ? .bold : .regular))
                                    .foregroundColor(selectedIndex.value == idx ? SpotlightTheme.accent : SpotlightTheme.tertiary)
                                    .lineLimit(1)
                            }
                            .buttonStyle(.plain)
                            if idx < data.labels.count - 1 { Spacer(minLength: 2) }
                        }
                    }

                    if selectedIndex.value < data.labels.count {
                        HStack(spacing: 10) {
                            Text(data.labels[selectedIndex.value]).font(.system(size: 11, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                            ForEach(Array(data.series.enumerated()), id: \.offset) { si, s in
                                HStack(spacing: 4) {
                                    Circle().fill(palette[si % palette.count]).frame(width: 6, height: 6)
                                    Text("\(s.label): \(UnitsEngine.formatNumber(s.values[selectedIndex.value]))\(data.unit.isEmpty ? "" : " \(data.unit)")")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(SpotlightTheme.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: 5. Comparison
struct ComparisonArtifactView: View {
    let data: ComparisonArtifactData
    let onOpenURL: (String) -> Void
    let onCopy: (String) -> Void

    var body: some View {
        ArtifactCardFrame(title: data.title, icon: "square.split.2x1", subtitle: data.note) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(data.options) { opt in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(opt.recommended ? "SCELTA CONSIGLIATA" : "OPZIONE")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(opt.recommended ? SpotlightTheme.accent : SpotlightTheme.tertiary)
                        Text(opt.name).font(.system(size: 13, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                        Text(opt.price).font(.system(size: 11, weight: .medium)).foregroundColor(SpotlightTheme.accentBlue)
                        Text(opt.summary).font(.system(size: 11)).foregroundColor(SpotlightTheme.secondary)
                        ForEach(opt.facts, id: \.label) { f in
                            Text("\(f.label): \(f.value)").font(.system(size: 10)).foregroundColor(SpotlightTheme.secondary)
                        }
                        Divider().background(SpotlightTheme.divider)
                        ForEach(opt.pros, id: \.self) { p in
                            Text("+ \(p)").font(.system(size: 10)).foregroundColor(SpotlightTheme.success)
                        }
                        ForEach(opt.cons, id: \.self) { c in
                            Text("− \(c)").font(.system(size: 10)).foregroundColor(SpotlightTheme.urgent)
                        }
                        if !opt.sourceUrl.isEmpty {
                            Button("Fonte") { onOpenURL(opt.sourceUrl) }
                                .buttonStyle(.plain).font(.system(size: 10)).foregroundColor(SpotlightTheme.accentBlue)
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(opt.recommended ? SpotlightTheme.accentFill : Color.white.opacity(0.03))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(opt.recommended ? SpotlightTheme.accent.opacity(0.45) : SpotlightTheme.cardBorder, lineWidth: 1))
                    )
                }
            }
            Button("Copia confronto") {
                let text = data.options.map { "\($0.name) (\($0.price)): \($0.summary)" }.joined(separator: "\n")
                onCopy(text)
            }
            .buttonStyle(PillButtonStyle())
        }
    }
}

// MARK: 6. Timeline
struct TimelineArtifactView: View {
    let data: TimelineArtifactData
    let onOpenURL: (String) -> Void
    let onCopy: (String) -> Void

    var body: some View {
        ArtifactCardFrame(title: data.title, icon: "timeline.selection", subtitle: data.note) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(data.entries) { e in
                    HStack(alignment: .top, spacing: 10) {
                        Circle()
                            .fill(e.status == "done" ? SpotlightTheme.success : (e.status == "current" ? SpotlightTheme.accent : SpotlightTheme.tertiary))
                            .frame(width: 8, height: 8)
                            .padding(.top, 4)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(e.when).font(.system(size: 10, weight: .semibold)).foregroundColor(SpotlightTheme.accent)
                                Text(e.title).font(.system(size: 12, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                            }
                            Text(e.description).font(.system(size: 11)).foregroundColor(SpotlightTheme.secondary)
                        }
                    }
                }
            }
            Button("Copia cronologia") {
                onCopy(data.entries.map { "[\($0.when)] \($0.title): \($0.description)" }.joined(separator: "\n"))
            }.buttonStyle(PillButtonStyle())
        }
    }
}

// MARK: 7. Interactive Diagram
struct DiagramArtifactView: View {
    let data: DiagramArtifactData
    let onOpenURL: (String) -> Void
    @StateObject private var selectedEdge = LocalBox(0)

    var body: some View {
        let cols = Array(Set(data.nodes.map(\.column))).sorted()
        let rows = Array(Set(data.nodes.map(\.row))).sorted()
        let activeEdge = data.edges.indices.contains(selectedEdge.value) ? data.edges[selectedEdge.value] : nil

        ArtifactCardFrame(title: data.title, icon: "point.3.connected.trianglepath.dotted", subtitle: data.note, sourceURL: data.sourceUrl, onOpenURL: onOpenURL) {
            if let edge = activeEdge {
                HStack {
                    Text("\(edge.from) → \(edge.to)" + (edge.label.isEmpty ? "" : ": \(edge.label)"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(SpotlightTheme.accent)
                    Spacer()
                    Button("Prec.") { selectedEdge.value = (selectedEdge.value - 1 + data.edges.count) % data.edges.count }.buttonStyle(PillButtonStyle())
                    Button("Succ.") { selectedEdge.value = (selectedEdge.value + 1) % data.edges.count }.buttonStyle(PillButtonStyle())
                }
            }

            VStack(spacing: 12) {
                ForEach(rows, id: \.self) { r in
                    HStack(spacing: 12) {
                        ForEach(cols, id: \.self) { c in
                            if let node = data.nodes.first(where: { $0.column == c && $0.row == r }) {
                                let isActive = activeEdge?.from == node.id || activeEdge?.to == node.id
                                Button {
                                    if let idx = data.edges.firstIndex(where: { $0.from == node.id }) {
                                        selectedEdge.value = idx
                                    }
                                } label: {
                                    Text(node.label)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(SpotlightTheme.foreground)
                                        .multilineTextAlignment(.center)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 8)
                                        .frame(maxWidth: .infinity)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8)
                                                .fill(isActive ? SpotlightTheme.accentFill : Color.white.opacity(0.05))
                                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(isActive ? SpotlightTheme.accent : SpotlightTheme.cardBorder, lineWidth: 1))
                                        )
                                }
                                .buttonStyle(.plain)
                            } else {
                                Spacer().frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: 8. Interactive Checklist
struct ChecklistArtifactView: View {
    let data: ChecklistArtifactData
    @Binding var completed: Set<Int>
    let onCopy: (String) -> Void
    let onOpenURL: (String) -> Void

    var body: some View {
        let progress = data.items.isEmpty ? 0.0 : Double(completed.count) / Double(data.items.count)
        ArtifactCardFrame(title: data.title, icon: "checklist", subtitle: data.note, sourceURL: data.sourceUrl, onOpenURL: onOpenURL) {
            ProgressView(value: progress).tint(SpotlightTheme.accent)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(data.items) { item in
                    let done = completed.contains(item.id)
                    Button {
                        if done { completed.remove(item.id) } else { completed.insert(item.id) }
                    } label: {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(done ? SpotlightTheme.success : SpotlightTheme.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.system(size: 12, weight: .medium))
                                    .strikethrough(done)
                                    .foregroundColor(done ? SpotlightTheme.tertiary : SpotlightTheme.foreground)
                                Text(item.description)
                                    .font(.system(size: 11))
                                    .foregroundColor(SpotlightTheme.secondary)
                            }
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack(spacing: 8) {
                Button("Azzera") { completed.removeAll() }.buttonStyle(PillButtonStyle())
                Button("Copia checklist") {
                    let md = data.items.map { item in
                        "[\(completed.contains(item.id) ? "x" : " ")] \(item.title) — \(item.description)"
                    }.joined(separator: "\n")
                    onCopy(md)
                }.buttonStyle(PillButtonStyle())
            }
        }
    }
}

// MARK: 9. Local macOS System Dashboard
struct DashboardArtifactView: View {
    let data: DashboardArtifactData
    let onCopy: (String) -> Void

    var body: some View {
        ArtifactCardFrame(title: data.title, icon: "gauge.with.dots.needle.67percent", subtitle: data.snapshot.map { "Istantanea locale macOS · \($0.capturedAt)" } ?? "Istantanea non disponibile") {
            if let snap = data.snapshot {
                VStack(alignment: .leading, spacing: 8) {
                    if let cpu = snap.cpuPercent {
                        MetricBarRow(label: "CPU (\(snap.cpuCores) core)", valueText: String(format: "%.1f%%", cpu), fraction: cpu / 100.0)
                    }
                    if let used = snap.memoryUsedBytes, let total = snap.memoryTotalBytes, total > 0 {
                        let u = ByteCountFormatter.string(fromByteCount: Int64(used), countStyle: .memory)
                        let t = ByteCountFormatter.string(fromByteCount: Int64(total), countStyle: .memory)
                        MetricBarRow(label: "Memoria", valueText: "\(u) / \(t)", fraction: Double(used) / Double(total))
                    }
                    ForEach(snap.filesystems) { fs in
                        let u = ByteCountFormatter.string(fromByteCount: Int64(fs.usedBytes), countStyle: .file)
                        let t = ByteCountFormatter.string(fromByteCount: Int64(fs.totalBytes), countStyle: .file)
                        MetricBarRow(label: "Disco \(fs.mountPoint)", valueText: "\(u) / \(t)", fraction: fs.usedPercent / 100.0)
                    }
                    if let total = snap.serviceTotal, let running = snap.serviceRunning {
                        Text("Servizi: \(running) attivi / \(total) caricati" + (snap.serviceFailed ?? 0 > 0 ? " (\(snap.serviceFailed!) con errore)" : ""))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(SpotlightTheme.secondary)
                    }
                }
                Button("Copia istantanea") {
                    var lines: [String] = [data.title]
                    if let c = snap.cpuPercent { lines.append(String(format: "CPU: %.1f%% (%d core)", c, snap.cpuCores)) }
                    if let u = snap.memoryUsedBytes, let t = snap.memoryTotalBytes {
                        lines.append("Memoria: \(ByteCountFormatter.string(fromByteCount: Int64(u), countStyle: .memory)) / \(ByteCountFormatter.string(fromByteCount: Int64(t), countStyle: .memory))")
                    }
                    onCopy(lines.joined(separator: "\n"))
                }.buttonStyle(PillButtonStyle())
            }
        }
    }
}

private struct MetricBarRow: View {
    let label: String
    let valueText: String
    let fraction: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label).font(.system(size: 11, weight: .medium)).foregroundColor(SpotlightTheme.foreground)
                Spacer()
                Text(valueText).font(.system(size: 11, design: .monospaced)).foregroundColor(SpotlightTheme.secondary)
            }
            ProgressView(value: min(1.0, max(0.0, fraction))).tint(SpotlightTheme.accent)
        }
    }
}

// MARK: 10. Places
struct PlacesArtifactView: View {
    let data: PlacesArtifactData
    let onOpenURL: (String) -> Void
    let onCopy: (String) -> Void

    var body: some View {
        ArtifactCardFrame(title: data.title, icon: "mappin.and.ellipse", subtitle: data.note) {
            VStack(spacing: 8) {
                ForEach(data.places) { place in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(place.name).font(.system(size: 12, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                            Text(place.category).font(.system(size: 10)).foregroundColor(SpotlightTheme.accent)
                            Spacer()
                            if let r = place.rating {
                                Text(String(format: "★ %.1f (%@)", r, place.ratingSource)).font(.system(size: 11)).foregroundColor(SpotlightTheme.accent)
                            }
                        }
                        Text(place.summary).font(.system(size: 11)).foregroundColor(SpotlightTheme.secondary)
                        Text("\(place.address) · \(place.hours)").font(.system(size: 10)).foregroundColor(SpotlightTheme.tertiary)
                        HStack(spacing: 8) {
                            Button("Vedi mappa") { onOpenURL(place.mapUrl) }.buttonStyle(PillButtonStyle())
                            Button("Copia indirizzo") { onCopy(place.address) }.buttonStyle(PillButtonStyle())
                            if !place.sourceUrl.isEmpty {
                                Button("Fonte") { onOpenURL(place.sourceUrl) }.buttonStyle(PillButtonStyle())
                            }
                        }
                    }
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.03)))
                }
            }
        }
    }
}

// MARK: 11. Configuration Diff
struct DiffArtifactView: View {
    let data: DiffArtifactData
    let onCopy: (String) -> Void

    var body: some View {
        ArtifactCardFrame(title: data.title, icon: "doc.text.magnifyingglass", subtitle: data.note) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(data.files) { file in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(file.path).font(.system(size: 11, weight: .semibold, design: .monospaced)).foregroundColor(SpotlightTheme.foreground)
                            Spacer()
                            Text("+\(file.added)").font(.system(size: 10, design: .monospaced)).foregroundColor(SpotlightTheme.success)
                            Text("-\(file.removed)").font(.system(size: 10, design: .monospaced)).foregroundColor(SpotlightTheme.urgent)
                        }
                        if file.rows.isEmpty {
                            Text("Nessuna modifica").font(.system(size: 11)).foregroundColor(SpotlightTheme.tertiary)
                        } else {
                            VStack(alignment: .leading, spacing: 1) {
                                ForEach(file.rows) { row in
                                    HStack(spacing: 6) {
                                        Text(row.oldLine).frame(width: 24, alignment: .trailing).foregroundColor(SpotlightTheme.tertiary)
                                        Text(row.newLine).frame(width: 24, alignment: .trailing).foregroundColor(SpotlightTheme.tertiary)
                                        Text(row.kind == "added" ? "+" : (row.kind == "removed" ? "-" : " "))
                                            .foregroundColor(row.kind == "added" ? SpotlightTheme.success : (row.kind == "removed" ? SpotlightTheme.urgent : SpotlightTheme.tertiary))
                                        Text(row.text)
                                            .foregroundColor(row.kind == "hunk" ? SpotlightTheme.accentBlue : SpotlightTheme.foreground)
                                        Spacer(minLength: 0)
                                    }
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .padding(.horizontal, 4)
                                    .background(
                                        row.kind == "added" ? SpotlightTheme.success.opacity(0.12)
                                        : (row.kind == "removed" ? SpotlightTheme.urgent.opacity(0.12) : Color.clear)
                                    )
                                }
                            }
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.25)))
                        }
                        HStack(spacing: 8) {
                            Button("Copia configurazione proposta") { onCopy(file.after) }.buttonStyle(PillButtonStyle())
                            Button("Copia diff") { onCopy(file.unifiedDiff) }.buttonStyle(PillButtonStyle())
                        }
                    }
                }
            }
        }
    }
}

// MARK: 12. Image Gallery
struct GalleryArtifactView: View {
    let data: GalleryArtifactData
    let onOpenURL: (String) -> Void
    let onAction: (String, String, String) -> Void
    let statuses: [String: String]

    var body: some View {
        ArtifactCardFrame(title: data.title, icon: "photo.on.rectangle.angled", subtitle: data.note) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(data.images) { img in
                    VStack(alignment: .leading, spacing: 4) {
                        if let path = img.localPreviewPath, let nsImg = NSImage(contentsOfFile: path) {
                            Image(nsImage: nsImg)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(height: 110)
                                .frame(maxWidth: .infinity)
                                .background(Color.black.opacity(0.3))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        } else {
                            ZStack {
                                RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.04))
                                Text(img.unavailableReason ?? "Non disponibile")
                                    .font(.system(size: 10))
                                    .foregroundColor(SpotlightTheme.tertiary)
                            }
                            .frame(height: 110)
                        }
                        Text(img.title).font(.system(size: 11, weight: .semibold)).foregroundColor(SpotlightTheme.foreground).lineLimit(1)
                        Text(img.credit).font(.system(size: 10)).foregroundColor(SpotlightTheme.tertiary).lineLimit(1)
                        HStack(spacing: 6) {
                            if let path = img.localPreviewPath {
                                Button("Salva") { onAction(img.id, path, "save") }.buttonStyle(PillButtonStyle())
                                Button("Sfondo") { onAction(img.id, path, "apply") }.buttonStyle(PillButtonStyle())
                            }
                            Button("Fonte") { onOpenURL(img.sourceUrl) }.buttonStyle(PillButtonStyle())
                        }
                        if let st = statuses[img.id] {
                            Text(st).font(.system(size: 10)).foregroundColor(SpotlightTheme.success)
                        }
                    }
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.03)))
                }
            }
        }
    }
}

struct PillButtonStyle: ButtonStyle {
    var selected: Bool = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(selected ? SpotlightTheme.accent : SpotlightTheme.foreground)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(selected ? SpotlightTheme.accentFill : Color.white.opacity(configuration.isPressed ? 0.14 : 0.08))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(selected ? SpotlightTheme.accent.opacity(0.5) : Color.white.opacity(0.12), lineWidth: 0.75))
            )
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
