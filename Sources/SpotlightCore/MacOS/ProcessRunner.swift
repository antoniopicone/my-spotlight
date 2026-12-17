import Foundation
import AppKit

public struct BoundedProcessResult: Sendable {
    public let stdout: Data
    public let stderr: Data
    public let exitCode: Int32
    public let timedOut: Bool
    public let truncated: Bool
}

/// Safe, bounded subprocess runner (argv-only, no shell expansion, byte cap + deadline).
public enum ProcessRunner {
    public static func run(
        executable: String,
        arguments: [String],
        stdinData: Data? = nil,
        environment: [String: String]? = nil,
        currentDirectory: URL? = nil,
        maxBytes: Int = 512 * 1024,
        timeout: TimeInterval = 3.0
    ) -> BoundedProcessResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        if let dir = currentDirectory { process.currentDirectoryURL = dir }
        if let env = environment { process.environment = env }

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        if let input = stdinData {
            let inPipe = Pipe()
            process.standardInput = inPipe
            inPipe.fileHandleForWriting.writeabilityHandler = { handle in
                handle.writeabilityHandler = nil
                try? handle.write(contentsOf: input)
                try? handle.close()
            }
        }

        let lock = NSLock()
        var outData = Data()
        var errData = Data()
        var truncated = false
        var timedOut = false

        let outHandle = outPipe.fileHandleForReading
        let errHandle = errPipe.fileHandleForReading

        outHandle.readabilityHandler = { handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            lock.lock()
            if outData.count < maxBytes {
                let remaining = maxBytes - outData.count
                if chunk.count <= remaining {
                    outData.append(chunk)
                } else {
                    outData.append(chunk.prefix(remaining))
                    truncated = true
                }
            } else {
                truncated = true
            }
            lock.unlock()
        }

        errHandle.readabilityHandler = { handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            lock.lock()
            if errData.count < 64 * 1024 {
                errData.append(chunk.prefix(64 * 1024 - errData.count))
            }
            lock.unlock()
        }

        do {
            try process.run()
        } catch {
            outHandle.readabilityHandler = nil
            errHandle.readabilityHandler = nil
            return BoundedProcessResult(stdout: Data(), stderr: Data(error.localizedDescription.utf8), exitCode: -1, timedOut: false, truncated: false)
        }

        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.015)
        }
        if process.isRunning {
            timedOut = true
            process.terminate()
            let killBy = Date().addingTimeInterval(0.3)
            while process.isRunning && Date() < killBy {
                Thread.sleep(forTimeInterval: 0.015)
            }
            if process.isRunning {
                kill(process.processIdentifier, SIGKILL)
            }
        }

        process.waitUntilExit()
        outHandle.readabilityHandler = nil
        errHandle.readabilityHandler = nil
        // Drain any remaining buffered bytes
        if let rest = try? outHandle.readToEnd(), !rest.isEmpty {
            lock.lock()
            if outData.count < maxBytes {
                let rem = maxBytes - outData.count
                outData.append(rest.prefix(rem))
                if rest.count > rem { truncated = true }
            } else {
                truncated = true
            }
            lock.unlock()
        }

        lock.lock()
        let finalOut = outData
        let finalErr = errData
        let wasTrunc = truncated
        lock.unlock()

        return BoundedProcessResult(
            stdout: finalOut,
            stderr: finalErr,
            exitCode: process.terminationStatus,
            timedOut: timedOut,
            truncated: wasTrunc
        )
    }

    /// Resolve a binary on standard macOS + Homebrew paths.
    public static func resolveExecutable(_ name: String) -> String? {
        if name.hasPrefix("/") {
            return FileManager.default.isExecutableFile(atPath: name) ? name : nil
        }
        let searchPaths = [
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "/usr/bin",
            "/bin",
            "/usr/sbin",
            "/sbin",
            "\(NSHomeDirectory())/.local/bin",
            "\(NSHomeDirectory())/.cargo/bin"
        ]
        for dir in searchPaths {
            let full = "\(dir)/\(name)"
            if FileManager.default.isExecutableFile(atPath: full) {
                return full
            }
        }
        return nil
    }

    /// Open a command safely in macOS Terminal.app (quoting every argv element).
    public static func openInTerminal(argv: [String]) {
        guard !argv.isEmpty else { return }
        let quoted = argv.map { arg -> String in
            "'" + arg.replacingOccurrences(of: "'", with: "'\\''") + "'"
        }.joined(separator: " ")
        let escapedForAppleScript = quoted
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        tell application "Terminal"
            activate
            do script "\(escapedForAppleScript)"
        end tell
        """
        _ = run(executable: "/usr/bin/osascript", arguments: ["-e", script], timeout: 3.0)
    }
}
