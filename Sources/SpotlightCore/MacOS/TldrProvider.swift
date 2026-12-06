import Foundation

public struct TldrExample: Identifiable, Hashable, Sendable {
    public var id: String { command }
    public let description: String
    public let command: String
}

public struct TldrPage: Hashable, Sendable {
    public let name: String
    public let description: String
    public let examples: [TldrExample]
    public let url: String?
}

/// Looks up concise command cheatsheets via `tldr` (if installed) or falls back to `man` summary.
public enum TldrProvider {
    public static func lookup(_ rawName: String) -> TldrPage? {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard name.range(of: #"^[a-z0-9][a-z0-9._+-]{0,63}$"#, options: .regularExpression) != nil else { return nil }

        if let tldr = ProcessRunner.resolveExecutable("tldr") {
            let res = ProcessRunner.run(executable: tldr, arguments: ["--raw", name], maxBytes: 64 * 1024, timeout: 4.0)
            if res.exitCode == 0, let md = String(data: res.stdout, encoding: .utf8), !md.isEmpty {
                return parseMarkdown(name: name, markdown: md)
            }
        }

        // Fallback: macOS `whatis` / `man -f`
        let res = ProcessRunner.run(executable: "/usr/bin/whatis", arguments: [name], maxBytes: 16 * 1024, timeout: 1.5)
        if res.exitCode == 0, let text = String(data: res.stdout, encoding: .utf8) {
            let first = text.components(separatedBy: .newlines).first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) ?? ""
            if !first.isEmpty {
                return TldrPage(
                    name: name,
                    description: first,
                    examples: [TldrExample(description: "Apri la pagina di manuale completa nel Terminale", command: "man \(name)")],
                    url: nil
                )
            }
        }
        return nil
    }

    private static func parseMarkdown(name: String, markdown: String) -> TldrPage {
        var descLines: [String] = []
        var examples: [TldrExample] = []
        var pendingDesc = ""
        var url: String? = nil

        for raw in markdown.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix(">") {
                let body = line.dropFirst().trimmingCharacters(in: .whitespaces)
                if let m = body.range(of: #"https?://[^>\s]+"#, options: .regularExpression) {
                    url = String(body[m])
                } else if !body.isEmpty {
                    descLines.append(body)
                }
            } else if line.hasPrefix("-") {
                pendingDesc = line.dropFirst().trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: ":"))
            } else if line.hasPrefix("`") && line.hasSuffix("`") && line.count > 2 {
                let cmd = String(line.dropFirst().dropLast())
                    .replacingOccurrences(of: "{{", with: "")
                    .replacingOccurrences(of: "}}", with: "")
                examples.append(TldrExample(description: pendingDesc.isEmpty ? "Example" : pendingDesc, command: cmd))
                pendingDesc = ""
                if examples.count >= 16 { break }
            }
        }

        return TldrPage(
            name: name,
            description: descLines.joined(separator: " "),
            examples: examples,
            url: url
        )
    }
}
