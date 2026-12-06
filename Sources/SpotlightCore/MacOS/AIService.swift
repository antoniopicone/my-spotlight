import Foundation
import AppKit

public enum AIServiceError: Error, LocalizedError {
    case message(String)
    public var errorDescription: String? {
        switch self { case .message(let m): return m }
    }
}

/// Streams structured answers from installed Claude or Codex CLIs, validates all 12 artifact types,
/// enriches local Dashboard snapshots, and handles safe Gallery image downloads & macOS wallpaper apply.
public final class AIService: @unchecked Sendable {
    public static let shared = AIService()

    private let lock = NSLock()
    private var activeProcess: Process?

    public func availableProviders() -> [String] {
        var out: [String] = []
        if ProcessRunner.resolveExecutable("claude") != nil { out.append("claude") }
        if ProcessRunner.resolveExecutable("codex") != nil { out.append("codex") }
        return out
    }

    public func cancel() {
        lock.lock()
        let proc = activeProcess
        activeProcess = nil
        lock.unlock()
        if let proc, proc.isRunning {
            proc.terminate()
        }
    }

    public func ask(
        query: String,
        settings: SpotlightSettings,
        onProgress: @escaping @Sendable (String) -> Void
    ) async throws -> AIResponse {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 512 else {
            throw AIServiceError.message("La richiesta AI deve contenere tra 1 e 512 caratteri")
        }

        let provider = settings.aiProvider == "codex" ? "codex" : "claude"
        guard let binary = ProcessRunner.resolveExecutable(provider) else {
            throw AIServiceError.message("CLI \(provider) non installata. Installa e accedi a `\(provider)` prima di usarla.")
        }

        let weatherRequest = WeatherIntent.isWeather(trimmed)
        let schemaName = weatherRequest ? "ai-weather-result.schema" : "ai-result.schema"
        guard let schemaURL = Bundle.module.url(forResource: schemaName, withExtension: "json", subdirectory: "Resources")
            ?? Bundle.module.url(forResource: schemaName, withExtension: "json") else {
            throw AIServiceError.message("Risorsa schema AI mancante")
        }
        let schemaString = try String(contentsOf: schemaURL, encoding: .utf8)

        let prompt = buildPrompt(
            query: trimmed,
            weatherRequest: weatherRequest,
            webSearch: settings.aiWebSearch,
            weatherLocation: settings.artifactSettings.weather.defaultLocation
        )

        var tempDir: URL? = nil
        defer {
            if let dir = tempDir { try? FileManager.default.removeItem(at: dir) }
        }

        var args: [String]
        if provider == "claude" {
            let tools = settings.aiWebSearch ? "WebSearch,WebFetch" : ""
            args = [
                "--safe-mode",
                "--tools", tools,
                "--no-session-persistence",
                "--output-format", "stream-json",
                "--verbose",
                "--include-partial-messages",
                "--json-schema", schemaString,
                "-p"
            ]
            if settings.aiWebSearch { args += ["--allowedTools", tools] }
            if !settings.aiModel.isEmpty { args += ["--model", settings.aiModel] }
            if !settings.aiEffort.isEmpty && settings.aiEffort != "ultra" {
                args += ["--effort", settings.aiEffort]
            }
        } else {
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("spotlight-ai-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            tempDir = dir
            let codexSchemaURL = dir.appendingPathComponent("schema.json")
            if let obj = try? JSONSerialization.jsonObject(with: Data(schemaString.utf8)) {
                let adapted = adaptSchemaForCodex(obj)
                if let adaptedData = try? JSONSerialization.data(withJSONObject: adapted) {
                    try adaptedData.write(to: codexSchemaURL)
                }
            }
            args = [
                "exec", "--ephemeral", "--ignore-user-config",
                "-c", "project_doc_max_bytes=0",
                "--json", "--skip-git-repo-check",
                "--sandbox", "read-only",
                "--disable", "shell_tool", "--disable", "unified_exec",
                "--disable", "apps", "--disable", "plugins",
                "--disable", "browser_use", "--disable", "computer_use",
                "--disable", "image_generation",
                "-c", "web_search=\"\(settings.aiWebSearch ? "live" : "disabled")\"",
                "--output-schema", codexSchemaURL.path,
                "-"
            ]
            if !settings.aiModel.isEmpty { args += ["--model", settings.aiModel] }
            if !settings.aiEffort.isEmpty { args += ["-c", "model_reasoning_effort=\"\(settings.aiEffort)\""] }
        }

        let finalObject = try await runStreamingCLI(
            binary: binary,
            arguments: args,
            stdinText: prompt,
            provider: provider,
            workingDirectory: tempDir,
            onProgress: onProgress
        )

        var response = try parseAndValidate(
            rawObject: finalObject,
            allowWeather: settings.aiWebSearch,
            weatherRequest: weatherRequest
        )

        // Enrich local dashboard & fetch gallery previews safely
        var enrichedArtifacts: [AIArtifact] = []
        for artifact in response.artifacts {
            switch artifact {
            case .dashboard(var d):
                d.snapshot = SystemMetrics.snapshot(focus: d.focus)
                enrichedArtifacts.append(.dashboard(d))
            case .gallery(var g):
                g.images = await fetchGalleryPreviews(g.images)
                enrichedArtifacts.append(.gallery(g))
            default:
                enrichedArtifacts.append(artifact)
            }
        }
        response = AIResponse(
            kind: response.kind,
            text: response.text,
            commands: response.commands,
            artifacts: enrichedArtifacts,
            warnings: response.warnings
        )
        return response
    }

    // MARK: - Gallery Save & Apply Wallpaper (explicit user click only)
    public func saveGalleryImage(localPath: String, id: String) throws -> URL {
        SpotlightPaths.ensureDirectories()
        let pics = SpotlightPaths.savedPicturesDirectory
        try FileManager.default.createDirectory(at: pics, withIntermediateDirectories: true)
        let safeId = id.filter { $0.isLetter || $0.isNumber }
        let dest = pics.appendingPathComponent("\(safeId.isEmpty ? UUID().uuidString : safeId).jpg")
        if !FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.copyItem(at: URL(fileURLWithPath: localPath), to: dest)
        }
        return dest
    }

    public func applyWallpaper(localPath: String, id: String) throws -> URL {
        let saved = try saveGalleryImage(localPath: localPath, id: id)
        for screen in NSScreen.screens {
            try NSWorkspace.shared.setDesktopImageURL(saved, for: screen, options: [:])
        }
        return saved
    }

    // MARK: - Streaming Subprocess
    private func runStreamingCLI(
        binary: String,
        arguments: [String],
        stdinText: String,
        provider: String,
        workingDirectory: URL?,
        onProgress: @escaping @Sendable (String) -> Void
    ) async throws -> Any {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: binary)
                proc.arguments = arguments
                if let wd = workingDirectory { proc.currentDirectoryURL = wd }

                let inPipe = Pipe()
                let outPipe = Pipe()
                let errPipe = Pipe()
                proc.standardInput = inPipe
                proc.standardOutput = outPipe
                proc.standardError = errPipe

                self.lock.lock()
                self.activeProcess?.terminate()
                self.activeProcess = proc
                self.lock.unlock()

                var buffer = Data()
                var finalPayload: Any? = nil
                var stderrText = ""
                let outHandle = outPipe.fileHandleForReading
                let errHandle = errPipe.fileHandleForReading

                errHandle.readabilityHandler = { h in
                    let chunk = h.availableData
                    if chunk.isEmpty { h.readabilityHandler = nil; return }
                    if stderrText.count < 4096, let s = String(data: chunk, encoding: .utf8) {
                        stderrText += s
                    }
                }

                outHandle.readabilityHandler = { h in
                    let chunk = h.availableData
                    if chunk.isEmpty { h.readabilityHandler = nil; return }
                    buffer.append(chunk)
                    while let nl = buffer.firstIndex(of: 0x0A) {
                        let lineData = buffer.subdata(in: 0..<nl)
                        buffer.removeSubrange(0...nl)
                        if let line = String(data: lineData, encoding: .utf8), !line.isEmpty {
                            let (prog, fin) = self.parseStreamLine(line, provider: provider)
                            if !prog.isEmpty { onProgress(prog) }
                            if let fin { finalPayload = fin }
                        }
                    }
                }

                do {
                    try proc.run()
                    try? inPipe.fileHandleForWriting.write(contentsOf: Data(stdinText.utf8))
                    try? inPipe.fileHandleForWriting.close()
                } catch {
                    continuation.resume(throwing: AIServiceError.message("Failed to launch \(provider): \(error.localizedDescription)"))
                    return
                }

                let deadline = Date().addingTimeInterval(120)
                while proc.isRunning && Date() < deadline {
                    Thread.sleep(forTimeInterval: 0.05)
                }
                if proc.isRunning {
                    proc.terminate()
                }
                proc.waitUntilExit()
                outHandle.readabilityHandler = nil
                errHandle.readabilityHandler = nil

                if !buffer.isEmpty, let line = String(data: buffer, encoding: .utf8) {
                    let (_, fin) = self.parseStreamLine(line, provider: provider)
                    if let fin { finalPayload = fin }
                }

                self.lock.lock()
                if self.activeProcess === proc { self.activeProcess = nil }
                self.lock.unlock()

                if let fin = finalPayload {
                    continuation.resume(returning: fin)
                } else {
                    let msg = stderrText.trimmingCharacters(in: .whitespacesAndNewlines)
                    continuation.resume(throwing: AIServiceError.message(msg.isEmpty ? "AI request did not return a structured answer." : String(msg.prefix(240))))
                }
            }
        }
    }

    private func parseStreamLine(_ line: String, provider: String) -> (String, Any?) {
        guard let data = line.data(using: .utf8),
              let event = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return ("", nil)
        }
        if provider == "claude" {
            if (event["type"] as? String) == "result" {
                return ("", event["structured_output"] ?? event["result"])
            }
            if (event["type"] as? String) == "stream_event",
               let stream = event["event"] as? [String: Any],
               let delta = stream["delta"] as? [String: Any] {
                if (delta["type"] as? String) == "thinking_delta", let t = delta["thinking"] as? String {
                    return (String(t.prefix(512)), nil)
                }
                if (delta["type"] as? String) == "text_delta", let t = delta["text"] as? String {
                    return (String(t.prefix(512)), nil)
                }
            }
            return ("", nil)
        } else {
            guard let item = event["item"] as? [String: Any] else { return ("", nil) }
            let eType = event["type"] as? String ?? ""
            let iType = item["type"] as? String ?? ""
            if eType == "item.completed" && iType == "agent_message" {
                return ("", item["text"])
            }
            if iType == "reasoning" && (eType == "item.updated" || eType == "item.completed") {
                if let txt = item["text"] as? String { return (String(txt.prefix(1024)), nil) }
            }
            if eType == "item.started" && iType == "web_search" {
                return ("Ricerca sul web in corso…\n", nil)
            }
            return ("", nil)
        }
    }

    private func parseAndValidate(rawObject: Any, allowWeather: Bool, weatherRequest: Bool) throws -> AIResponse {
        var dict: [String: Any]?
        if let d = rawObject as? [String: Any] {
            dict = d
        } else if let s = rawObject as? String, let data = s.data(using: .utf8) {
            dict = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        }
        guard let value = dict,
              let kind = value["kind"] as? String, ["answer", "command", "steps"].contains(kind),
              var body = value["text"] as? String,
              let rawCommands = value["commands"] as? [[String: Any]], rawCommands.count <= 6 else {
            throw AIServiceError.message("AI returned an invalid structured response.")
        }

        if body.count > 16384 { body = String(body.prefix(16384)) + "…" }
        if !body.contains("\n") && body.contains("\\n") {
            body = body.replacingOccurrences(of: "\\n", with: "\n")
        }

        var commands: [AICommandItem] = []
        for c in rawCommands {
            guard let cmd = c["command"] as? String, !cmd.trimmingCharacters(in: .whitespaces).isEmpty,
                  let exp = c["explanation"] as? String else { continue }
            commands.append(AICommandItem(command: cmd.trimmingCharacters(in: .whitespacesAndNewlines), explanation: String(exp.prefix(1024))))
        }

        var rawArtifacts = (value["artifacts"] as? [[String: Any]]) ?? []
        if weatherRequest, let w = value["weather"] as? [String: Any], (w["type"] as? String) == "weather" {
            rawArtifacts = [w]
        }

        var validated: [AIArtifact] = []
        var warnings: [String] = []
        for item in rawArtifacts.prefix(2) {
            do {
                if let art = try ArtifactValidator.validate(item, allowWeather: allowWeather, weatherRequest: weatherRequest) {
                    validated.append(art)
                }
            } catch {
                let typeName = (item["type"] as? String ?? "Artifact").capitalized
                if typeName != "Weather" {
                    warnings.append("\(typeName) card could not be displayed: \(error.localizedDescription)")
                }
            }
        }

        if weatherRequest && !validated.contains(where: { if case .weather = $0 { return true }; return false }) {
            let msg = !allowWeather
                ? "Attiva la ricerca web AI nelle Impostazioni per ottenere il meteo in tempo reale."
                : "Nessun dato meteo verificato restituito. Consulta la risposta sopra per i dettagli."
            validated.append(.weather(WeatherArtifactData(
                variant: "unavailable", location: "Meteo", sourceUrl: "", retrievedAt: "", days: [], message: msg
            )))
        }

        return AIResponse(kind: kind, text: body, commands: commands, artifacts: validated, warnings: warnings)
    }

    private func fetchGalleryPreviews(_ images: [GalleryImageData]) async -> [GalleryImageData] {
        SpotlightPaths.ensureDirectories()
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8.0
        config.timeoutIntervalForResource = 10.0
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }

        var results = images
        for i in results.indices {
            guard let url = URL(string: results[i].imageUrl), url.scheme == "https" else {
                results[i].unavailableReason = "Invalid image URL"
                continue
            }
            let cacheFile = SpotlightPaths.galleryCacheDirectory.appendingPathComponent("\(results[i].id).jpg")
            if FileManager.default.fileExists(atPath: cacheFile.path) {
                results[i].localPreviewPath = cacheFile.path
                continue
            }
            do {
                let (data, resp) = try await session.data(from: url)
                guard let http = resp as? HTTPURLResponse, http.statusCode == 200,
                      data.count <= 8 * 1024 * 1024,
                      let img = NSImage(data: data),
                      let tiff = img.tiffRepresentation,
                      let rep = NSBitmapImageRep(data: tiff),
                      let jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85]) else {
                    results[i].unavailableReason = "Preview unavailable"
                    continue
                }
                try jpeg.write(to: cacheFile, options: .atomic)
                results[i].localPreviewPath = cacheFile.path
            } catch {
                results[i].unavailableReason = "Download failed"
            }
        }
        return results
    }

    private func adaptSchemaForCodex(_ value: Any) -> Any {
        if let dict = value as? [String: Any] {
            var out: [String: Any] = [:]
            for (k, v) in dict where k != "maxLength" {
                out[k] = adaptSchemaForCodex(v)
            }
            if let types = out["type"] as? [String] {
                out.removeValue(forKey: "type")
                out["anyOf"] = types.map { ["type": $0] }
            }
            if var props = out["properties"] as? [String: Any] {
                let req = Set((out["required"] as? [String]) ?? [])
                for (name, propSchema) in props where !req.contains(name) {
                    props[name] = ["anyOf": [propSchema, ["type": "null"]]]
                }
                out["properties"] = props
                out["required"] = Array(props.keys)
            }
            return out
        }
        if let arr = value as? [Any] {
            return arr.map { adaptSchemaForCodex($0) }
        }
        return value
    }

    private func buildPrompt(query: String, weatherRequest: Bool, webSearch: Bool, weatherLocation: String) -> String {
        var prompt = """
        Follow an explicit output-language request; otherwise answer in the language of the user's question. \
        Return one structured result matching the JSON schema. \
        Write the text field as concise Markdown with short paragraphs and clear lists. \
        Put runnable macOS shell commands in the commands field rather than repeating them in the text. \
        Choose kind=answer for information (commands=[]), kind=command for one terminal command, or kind=steps for up to six commands. \
        Include visual artifacts when helpful (map, palette, chart, comparison, timeline, diagram, checklist, dashboard, places, diff, gallery). \
        For computer CPU, memory, disk or service status questions, include a dashboard artifact; Spotlight fills it locally AFTER your answer. \
        Never execute commands or claim a file was changed.
        """
        if weatherRequest && webSearch {
            prompt += " This is a WEATHER REQUEST. Fill the required weather field using web search with a real HTTPS sourceUrl."
        } else if weatherRequest {
            prompt += " This is a WEATHER REQUEST but web search is disabled. Set weather to {\"type\":\"unavailable\"} and explain that live weather requires AI web search."
        }
        if !weatherLocation.isEmpty && webSearch {
            prompt += " Saved default weather location: \(weatherLocation) (explicit place in question wins)."
        }
        prompt += "\n\nCurrent UTC time: \(ArtifactValidator.isoTimestamp())\n\nUser request: \(query)"
        return prompt
    }
}
