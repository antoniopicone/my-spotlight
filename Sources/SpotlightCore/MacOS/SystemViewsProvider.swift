import Foundation
import AppKit
import CoreAudio
import CoreWLAN
import IOBluetooth

public struct SystemViewResult: Sendable {
    public let rows: [SpotlightRow]
    public let partial: Bool
    public let error: String?
}

/// Native macOS implementations for all 8 colon views (`ports:`, `ssh:`, `docker:`, `services:`, `mounts:`, `audio:`, `wifi:`, `bluetooth:`).
public enum SystemViewsProvider {
    private static let hostRegex = #"^(?:[A-Za-z0-9_][A-Za-z0-9_.-]{0,63}@)?[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$"#

    public static func load(viewName: String, query: String) -> SystemViewResult {
        switch viewName {
        case "ports": return loadPorts(query: query)
        case "ssh": return loadSSH(query: query)
        case "docker": return loadDocker(query: query)
        case "services": return loadServices(query: query)
        case "mounts": return loadMounts(query: query)
        case "audio": return loadAudio(query: query)
        case "wifi": return loadWiFi(query: query)
        case "bluetooth": return loadBluetooth(query: query)
        case "top": return loadTop(query: query)
        default:
            return SystemViewResult(rows: [], partial: false, error: "Unknown view")
        }
    }

    // MARK: - ports: (lsof -i -P -n)
    private static func loadPorts(query: String) -> SystemViewResult {
        let res = ProcessRunner.run(
            executable: "/usr/sbin/lsof",
            arguments: ["-nP", "-iTCP", "-sTCP:LISTEN", "-iUDP"],
            maxBytes: 128 * 1024,
            timeout: 2.0
        )
        let text = String(data: res.stdout, encoding: .utf8) ?? ""
        var rows: [SpotlightRow] = []
        var seen: Set<String> = []

        for line in text.split(separator: "\n").dropFirst() {
            if rows.count >= 200 { break }
            let cols = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard cols.count >= 9 else { continue }
            let proc = cols[0]
            let pid = cols[1]
            let proto = cols[7].uppercased() // TCP or UDP
            let nameField = cols[8]
            let endpoint = nameField.replacingOccurrences(of: "(LISTEN)", with: "").trimmingCharacters(in: .whitespaces)
            guard let colonIdx = endpoint.lastIndex(of: ":") else { continue }
            let port = String(endpoint[endpoint.index(after: colonIdx)...])
            guard Int(port) != nil else { continue }
            let host = String(endpoint[..<colonIdx])
            let cleanHost = (host == "*" || host == "[::]" || host == "0.0.0.0") ? "127.0.0.1" : host
            let url = proto == "TCP" ? "http://\(cleanHost):\(port)" : ""
            let key = "port:\(proto):\(endpoint):\(pid)"
            guard seen.insert(key).inserted else { continue }

            var payload = RowPayload()
            payload.stringValue = endpoint
            payload.url = url
            payload.pid = Int32(pid) ?? 0
            payload.extra = ["port": port, "protocol": proto, "process": proc]

            rows.append(SpotlightRow(
                key: key,
                kind: .ports,
                resultType: .view,
                title: proc.isEmpty ? "Porta \(port)" : proc,
                subtitle: "\(endpoint) · PID \(pid)",
                section: "Porte in ascolto",
                accessory: proto,
                icon: .sfSymbol("network"),
                primaryLabel: url.isEmpty ? "Copia endpoint" : "Apri URL",
                secondaryLabel: "Copia endpoint",
                keywords: "\(port) \(endpoint) \(proto) \(pid)",
                payload: payload
            ))
        }
        return filterViewRows(rows, query: query, noun: "porte in ascolto", partial: res.truncated, exactMatch: { row, q in
            row.payload.extra["port"] == q
        }, allowAbbreviation: true)
    }

    // MARK: - ssh: (~/.ssh/config + ~/.ssh/known_hosts)
    private static func loadSSH(query: String) -> SystemViewResult {
        var entries: [(name: String, source: String)] = []
        var seen: Set<String> = []

        func parseSSHConfig(_ path: String, depth: Int = 0) {
            guard depth < 3, let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
                  data.count <= 64 * 1024,
                  let text = String(data: data, encoding: .utf8) else { return }
            for rawLine in text.components(separatedBy: .newlines) {
                let line = rawLine.trimmingCharacters(in: .whitespaces)
                if line.isEmpty || line.hasPrefix("#") { continue }
                let parts = line.split(whereSeparator: \.isWhitespace).map(String.init)
                guard parts.count >= 2 else { continue }
                let directive = parts[0].lowercased()
                if directive == "host" {
                    for alias in parts.dropFirst() {
                        if alias.contains("*") || alias.contains("?") || alias.hasPrefix("!") { continue }
                        if alias.range(of: #"^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$"#, options: .regularExpression) != nil {
                            if seen.insert(alias).inserted {
                                entries.append((alias, "config"))
                            }
                        }
                    }
                } else if directive == "include" {
                    let pattern = parts[1].hasPrefix("/") ? parts[1] : "\(NSHomeDirectory())/.ssh/\(parts[1])"
                    let expanded = (pattern as NSString).expandingTildeInPath
                    if FileManager.default.fileExists(atPath: expanded) {
                        parseSSHConfig(expanded, depth: depth + 1)
                    }
                }
            }
        }

        parseSSHConfig("\(NSHomeDirectory())/.ssh/config")

        if let data = try? Data(contentsOf: URL(fileURLWithPath: "\(NSHomeDirectory())/.ssh/known_hosts")),
           data.count <= 256 * 1024,
           let text = String(data: data, encoding: .utf8) {
            for line in text.components(separatedBy: .newlines) {
                if entries.count >= 200 { break }
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty || trimmed.hasPrefix("#") || trimmed.hasPrefix("|") || trimmed.hasPrefix("@") { continue }
                guard let hostField = trimmed.split(whereSeparator: \.isWhitespace).first else { continue }
                for rawHost in hostField.split(separator: ",") {
                    var h = String(rawHost)
                    if h.hasPrefix("[") {
                        h = String(h.dropFirst().prefix(while: { $0 != "]" }))
                    }
                    if h.range(of: #"^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$"#, options: .regularExpression) != nil {
                        if seen.insert(h).inserted {
                            entries.append((h, "known_hosts"))
                        }
                    }
                }
            }
        }

        var rows = entries.map { e -> SpotlightRow in
            var payload = RowPayload()
            payload.stringValue = e.name
            payload.terminalArgv = ["ssh", e.name]
            payload.holdOnExitCode = 255
            return SpotlightRow(
                key: "ssh:\(e.name)",
                kind: .ssh,
                resultType: .view,
                title: e.name,
                subtitle: "\(e.source == "known_hosts" ? "Host noto" : "Host salvato") · ssh \(e.name)",
                section: "Host SSH",
                accessory: "SSH",
                icon: .sfSymbol("terminal"),
                primaryLabel: "Connetti",
                secondaryLabel: "Copia comando",
                payload: payload
            )
        }

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = filterViewRows(rows, query: trimmed, noun: "host SSH", partial: false, exactMatch: { r, q in
            r.title.lowercased() == q
        })

        var out = filtered.rows.filter { $0.kind != .noop }
        let exactExists = out.contains { $0.title.lowercased() == trimmed.lowercased() }
        if !trimmed.isEmpty && !exactExists && trimmed.range(of: hostRegex, options: .regularExpression) != nil {
            var payload = RowPayload()
            payload.stringValue = trimmed
            payload.terminalArgv = ["ssh", trimmed]
            payload.holdOnExitCode = 255
            out.append(SpotlightRow(
                key: "ssh.direct:\(trimmed)",
                kind: .ssh,
                resultType: .view,
                title: "Connetti a \(trimmed)",
                subtitle: "ssh \(trimmed)",
                section: "Host SSH",
                accessory: "SSH",
                icon: .sfSymbol("terminal"),
                primaryLabel: "Connetti",
                secondaryLabel: "Copia comando",
                payload: payload
            ))
        }
        if out.isEmpty {
            rows = [SpotlightRow(key: "ssh.empty", kind: .noop, resultType: .noop, title: "Nessun host SSH salvato · digita un hostname", section: "Host SSH", icon: .sfSymbol("terminal"), primaryLabel: "")]
            return SystemViewResult(rows: rows, partial: false, error: nil)
        }
        return SystemViewResult(rows: out, partial: false, error: nil)
    }

    // MARK: - docker: (docker or podman ps -a)
    private static func loadDocker(query: String) -> SystemViewResult {
        let bin = ProcessRunner.resolveExecutable("docker") ?? ProcessRunner.resolveExecutable("podman")
        guard let executable = bin else {
            return SystemViewResult(rows: [
                SpotlightRow(key: "docker.unavail", kind: .noop, resultType: .noop, title: "Docker / Podman non installato", section: "Container Docker", icon: .sfSymbol("shippingbox"), primaryLabel: "")
            ], partial: false, error: nil)
        }
        let binName = URL(fileURLWithPath: executable).lastPathComponent
        let res = ProcessRunner.run(
            executable: executable,
            arguments: ["ps", "-a", "--format", "{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.State}}\t{{.Status}}\t{{.Ports}}"],
            maxBytes: 256 * 1024,
            timeout: 3.0
        )
        guard res.exitCode == 0 else {
            return SystemViewResult(rows: [
                SpotlightRow(key: "docker.err", kind: .noop, resultType: .noop, title: "Demone \(binName.capitalized) non disponibile · avvia l'app o la VM", section: "Container Docker", icon: .sfSymbol("shippingbox"), primaryLabel: "")
            ], partial: false, error: nil)
        }
        let text = String(data: res.stdout, encoding: .utf8) ?? ""
        var rows: [SpotlightRow] = []
        for line in text.split(separator: "\n") {
            let cols = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard cols.count >= 5 else { continue }
            let cid = cols[0], name = cols[1], image = cols[2], state = cols[3], status = cols[4]
            let ports = cols.count > 5 ? cols[5] : ""
            var payload = RowPayload()
            payload.stringValue = cid
            payload.terminalArgv = [executable, "logs", "--follow", "--tail", "100", cid]
            rows.append(SpotlightRow(
                key: "docker:\(cid)",
                kind: .docker,
                resultType: .view,
                title: name.isEmpty ? String(cid.prefix(12)) : name,
                subtitle: "\(image) · \(status)" + (ports.isEmpty ? "" : " · \(ports)"),
                section: "Container Docker",
                accessory: state,
                icon: .sfSymbol("shippingbox"),
                primaryLabel: "Segui log",
                secondaryLabel: "Copia ID",
                keywords: "\(cid) \(image) \(status) \(ports)",
                payload: payload
            ))
        }
        return filterViewRows(rows, query: query, noun: "container", partial: res.truncated)
    }

    // MARK: - services: (launchctl list)
    private static func loadServices(query: String) -> SystemViewResult {
        let res = ProcessRunner.run(executable: "/bin/launchctl", arguments: ["list"], maxBytes: 256 * 1024, timeout: 2.0)
        let text = String(data: res.stdout, encoding: .utf8) ?? ""
        var rows: [SpotlightRow] = []
        for line in text.split(separator: "\n").dropFirst() {
            if rows.count >= 200 { break }
            let cols = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard cols.count >= 3 else { continue }
            let pid = cols[0]
            let status = cols[1]
            let label = cols[2]
            let stateText = pid != "-" ? "attivo (PID \(pid))" : (status == "0" ? "inattivo" : "uscita \(status)")
            var payload = RowPayload()
            payload.stringValue = label
            payload.terminalArgv = ["/usr/bin/log", "stream", "--predicate", "subsystem == \"\(label)\" OR process == \"\(label)\"", "--info"]
            rows.append(SpotlightRow(
                key: "service:\(label)",
                kind: .services,
                resultType: .view,
                title: label,
                subtitle: stateText,
                section: "Servizi e demoni",
                accessory: pid != "-" ? "Attivo" : "Caricato",
                icon: .sfSymbol("gearshape.2"),
                primaryLabel: "Segui log",
                secondaryLabel: "Copia nome",
                keywords: "\(stateText) \(pid)",
                payload: payload
            ))
        }
        return filterViewRows(rows, query: query, noun: "servizi", partial: res.truncated)
    }

    // MARK: - mounts: (df -h)
    private static func loadMounts(query: String) -> SystemViewResult {
        let res = ProcessRunner.run(executable: "/bin/df", arguments: ["-hY"], maxBytes: 128 * 1024, timeout: 2.0)
        let text = String(data: res.stdout, encoding: .utf8) ?? ""
        var rows: [SpotlightRow] = []
        for line in text.split(separator: "\n").dropFirst() {
            let cols = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard cols.count >= 10 else { continue }
            let source = cols[0]
            let fstype = cols[1]
            let size = cols[2]
            let used = cols[3]
            let avail = cols[4]
            let cap = cols[5]
            let mountPoint = cols[9...].joined(separator: " ")
            if mountPoint.hasPrefix("/System/Volumes/VM") || mountPoint.hasPrefix("/System/Volumes/Preboot") { continue }
            var payload = RowPayload()
            payload.path = mountPoint
            payload.stringValue = mountPoint
            rows.append(SpotlightRow(
                key: "mount:\(mountPoint)",
                kind: .mounts,
                resultType: .view,
                title: mountPoint,
                subtitle: "\(source) · \(used) / \(size) (\(cap), \(avail) liberi)",
                section: "Volumi montati",
                accessory: fstype,
                icon: .sfSymbol("externaldrive"),
                primaryLabel: "Apri nel Finder",
                secondaryLabel: "Copia percorso",
                keywords: "\(source) \(fstype)",
                payload: payload
            ))
        }
        return filterViewRows(rows, query: query, noun: "volumi montati", partial: res.truncated)
    }

    // MARK: - audio: (CoreAudio outputs & inputs)
    private static func loadAudio(query: String) -> SystemViewResult {
        let devices = SystemAudioHelper.listDevices()
        let sorted = devices.sorted { a, b in
            if a.isOutput != b.isOutput { return a.isOutput }
            if a.isDefault != b.isDefault { return a.isDefault }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
        let rows = sorted.map { dev -> SpotlightRow in
            var payload = RowPayload()
            payload.stringValue = dev.uid
            payload.extra = [
                "deviceID": String(dev.deviceID),
                "isInput": dev.isOutput ? "false" : "true",
                "isDefault": dev.isDefault ? "true" : "false"
            ]
            return SpotlightRow(
                key: "audio:\(dev.isOutput ? "out" : "in"):\(dev.uid)",
                kind: .audio,
                resultType: .view,
                title: dev.name,
                subtitle: (dev.isDefault ? "Predefinito" : "Disponibile") + (dev.muted ? " · Muto" : ""),
                section: dev.isOutput ? "Uscite audio" : "Ingressi audio",
                accessory: dev.isOutput ? "Uscita" : "Ingresso",
                icon: .sfSymbol(dev.isOutput ? "speaker.wave.2" : "mic"),
                primaryLabel: dev.isDefault ? "Predefinito attuale" : "Imposta predefinito",
                secondaryLabel: "Copia nome",
                keywords: dev.isOutput ? "altoparlante cuffie uscita speaker headphones output" : "microfono ingresso mic input",
                payload: payload
            )
        }
        return filterViewRows(rows, query: query, noun: "dispositivi audio", partial: false)
    }

    // MARK: - wifi: (CoreWLAN)
    private static func loadWiFi(query: String) -> SystemViewResult {
        var rows: [SpotlightRow] = []
        if let iface = CWWiFiClient.shared().interface() {
            let currentSSID = iface.ssid() ?? ""
            if let networks = try? iface.scanForNetworks(withName: nil) {
                var seen: Set<String> = []
                let sorted = networks.sorted { $0.rssiValue > $1.rssiValue }
                for net in sorted {
                    guard let ssid = net.ssid, !ssid.isEmpty, seen.insert(ssid).inserted else { continue }
                    let connected = ssid == currentSSID
                    let signalPct = max(0, min(100, (net.rssiValue + 100) * 2))
                    var payload = RowPayload()
                    payload.stringValue = ssid
                    payload.extra = ["connected": connected ? "true" : "false", "interface": iface.interfaceName ?? "en0"]
                    rows.append(SpotlightRow(
                        key: "wifi:\(ssid)",
                        kind: .wifi,
                        resultType: .view,
                        title: ssid,
                        subtitle: "\(connected ? "Connesso" : "Disponibile") · segnale \(signalPct)%",
                        section: "Reti Wi-Fi",
                        accessory: connected ? "Connesso" : "Wi-Fi",
                        icon: .sfSymbol("wifi"),
                        primaryLabel: connected ? "Impostazioni Wi-Fi" : "Connetti",
                        secondaryLabel: "Copia SSID",
                        payload: payload
                    ))
                }
            } else if !currentSSID.isEmpty {
                var payload = RowPayload()
                payload.stringValue = currentSSID
                payload.extra = ["connected": "true"]
                rows.append(SpotlightRow(
                    key: "wifi:\(currentSSID)",
                    kind: .wifi,
                    resultType: .view,
                    title: currentSSID,
                    subtitle: "Connesso · \(iface.rssiValue()) dBm",
                    section: "Reti Wi-Fi",
                    accessory: "Connesso",
                    icon: .sfSymbol("wifi"),
                    primaryLabel: "Impostazioni Wi-Fi",
                    secondaryLabel: "Copia SSID",
                    payload: payload
                ))
            }
        }
        let filtered = filterViewRows(rows, query: query, noun: "reti Wi-Fi", partial: false)
        var out = filtered.rows.filter { $0.kind != .noop }
        if query.trimmingCharacters(in: .whitespaces).isEmpty {
            var p = RowPayload(); p.url = "x-apple.systempreferences:com.apple.wifi-settings-extension"
            out.append(SpotlightRow(
                key: "wifi.manage",
                kind: .url,
                resultType: .view,
                title: out.isEmpty ? "Apri Impostazioni Wi-Fi…" : "Gestisci Wi-Fi…",
                subtitle: "Impostazioni di Sistema → Wi-Fi",
                section: "Reti Wi-Fi",
                icon: .sfSymbol("wifi"),
                primaryLabel: "Apri Impostazioni",
                payload: p
            ))
        }
        return SystemViewResult(rows: out.isEmpty ? filtered.rows : out, partial: false, error: nil)
    }

    // MARK: - bluetooth: (IOBluetooth)
    private static func loadBluetooth(query: String) -> SystemViewResult {
        var rows: [SpotlightRow] = []
        if let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] {
            for dev in paired {
                let name = dev.name ?? dev.addressString ?? "Dispositivo Bluetooth"
                let addr = dev.addressString ?? name
                let connected = dev.isConnected()
                var payload = RowPayload()
                payload.stringValue = addr
                payload.extra = ["connected": connected ? "true" : "false"]
                rows.append(SpotlightRow(
                    key: "bluetooth:\(addr)",
                    kind: .bluetooth,
                    resultType: .view,
                    title: name,
                    subtitle: "\(connected ? "Connesso" : "Abbinato") · \(addr)",
                    section: "Dispositivi Bluetooth abbinati",
                    accessory: connected ? "Connesso" : "Bluetooth",
                    icon: .sfSymbol("wave.3.right"),
                    primaryLabel: connected ? "Disconnetti" : "Connetti",
                    secondaryLabel: "Copia indirizzo",
                    confirm: connected,
                    keywords: addr,
                    payload: payload
                ))
            }
        }
        let filtered = filterViewRows(rows, query: query, noun: "dispositivi Bluetooth", partial: false)
        var out = filtered.rows.filter { $0.kind != .noop }
        if query.trimmingCharacters(in: .whitespaces).isEmpty {
            var p = RowPayload(); p.url = "x-apple.systempreferences:com.apple.BluetoothSettings"
            out.append(SpotlightRow(
                key: "bluetooth.manage",
                kind: .url,
                resultType: .view,
                title: out.isEmpty ? "Apri Impostazioni Bluetooth…" : "Abbina un altro dispositivo…",
                subtitle: "Impostazioni di Sistema → Bluetooth",
                section: "Dispositivi Bluetooth abbinati",
                icon: .sfSymbol("wave.3.right"),
                primaryLabel: "Apri Impostazioni",
                payload: p
            ))
        }
        return SystemViewResult(rows: out.isEmpty ? filtered.rows : out, partial: false, error: nil)
    }

    // MARK: - top: (/bin/ps -axo user=,pid=,%cpu=,%mem=,comm= -r)
    private static func loadTop(query: String) -> SystemViewResult {
        let res = ProcessRunner.run(
            executable: "/bin/ps",
            arguments: ["-axo", "user=,pid=,%cpu=,%mem=,comm=", "-r"],
            environment: ["LC_ALL": "C"],
            maxBytes: 256 * 1024,
            timeout: 2.0
        )
        let text = String(data: res.stdout, encoding: .utf8) ?? ""
        var rows: [SpotlightRow] = []
        var seen: Set<String> = []

        for line in text.split(separator: "\n") {
            if rows.count >= 200 { break }
            let cols = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard cols.count >= 5, Int32(cols[1]) != nil else { continue }
            let user = cols[0]
            let pid = cols[1]
            let cpu = cols[2]
            let mem = cols[3]
            let fullCommand = cols[4...].joined(separator: " ")
            let baseName = URL(fileURLWithPath: fullCommand).lastPathComponent
            let displayName = baseName.isEmpty ? fullCommand : baseName
            let key = "top:\(pid)"
            guard seen.insert(key).inserted else { continue }

            var payload = RowPayload()
            payload.stringValue = fullCommand
            payload.pid = Int32(pid) ?? 0
            payload.terminalArgv = ["/bin/ps", "-p", pid]
            payload.extra = ["user": user, "cpu": cpu, "mem": mem, "command": fullCommand]

            rows.append(SpotlightRow(
                key: key,
                kind: .top,
                resultType: .view,
                title: displayName,
                subtitle: "\(user) · PID \(pid) · CPU \(cpu)% · MEM \(mem)%",
                section: "Processi attivi",
                accessory: "CPU \(cpu)%",
                icon: fullCommand.contains(".app/")
                    ? .appPath(String(fullCommand[..<fullCommand.range(of: ".app/")!.upperBound].dropLast()))
                    : .sfSymbol("cpu"),
                primaryLabel: "Termina processo",
                secondaryLabel: "Copia comando",
                confirm: true,
                keywords: "\(user) \(displayName) \(fullCommand) \(pid)",
                payload: payload
            ))
        }
        return filterViewRows(rows, query: query, noun: "processi attivi", partial: res.truncated, exactMatch: { row, q in
            String(row.payload.pid) == q
        })
    }

    // MARK: - Actions
    public static func performBluetoothAction(address: String, disconnect: Bool) {
        DispatchQueue.global(qos: .userInitiated).async {
            guard let dev = IOBluetoothDevice(addressString: address) else { return }
            if disconnect {
                dev.closeConnection()
            } else {
                dev.openConnection()
            }
        }
    }

    public static func performWiFiAction(ssid: String, interface: String, connected: Bool) {
        if connected {
            if let u = URL(string: "x-apple.systempreferences:com.apple.wifi-settings-extension") {
                NSWorkspace.shared.open(u)
            }
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            _ = ProcessRunner.run(executable: "/usr/sbin/networksetup", arguments: ["-setairportnetwork", interface, ssid], timeout: 5.0)
        }
    }

    // MARK: - Filtering helper
    private static func filterViewRows(
        _ rows: [SpotlightRow],
        query: String,
        noun: String,
        partial: Bool,
        exactMatch: ((SpotlightRow, String) -> Bool)? = nil,
        allowAbbreviation: Bool = false
    ) -> SystemViewResult {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let out: [SpotlightRow]
        if q.isEmpty {
            out = rows
        } else {
            var scored: [(SpotlightRow, Double, Int)] = []
            for (idx, r) in rows.enumerated() {
                if let exact = exactMatch, exact(r, q) {
                    scored.append((r, 1100, idx))
                    continue
                }
                let cand = FuzzyCandidate(title: r.title, subtitle: r.subtitle, keywords: r.keywords, accessory: r.accessory)
                if let m = FuzzyEngine.match(cand, query: q) {
                    scored.append((r, m.score, idx))
                } else if allowAbbreviation && !q.contains(" ") && FuzzyEngine.subsequence(q, in: r.title.lowercased()) {
                    scored.append((r, 100, idx))
                }
            }
            out = scored.sorted { a, b in a.1 != b.1 ? a.1 > b.1 : a.2 < b.2 }.map(\.0)
        }
        if out.isEmpty {
            return SystemViewResult(rows: [
                SpotlightRow(
                    key: "view.empty.\(noun)",
                    kind: .noop,
                    resultType: .noop,
                    title: q.isEmpty ? "Nessun elemento (\(noun))" : "Nessun risultato per \(noun)",
                    section: noun.capitalized,
                    icon: .sfSymbol("info.circle"),
                    primaryLabel: ""
                )
            ], partial: partial, error: nil)
        }
        return SystemViewResult(rows: out, partial: partial, error: nil)
    }
}
