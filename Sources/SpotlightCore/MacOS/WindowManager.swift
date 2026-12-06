import Foundation
import AppKit
import CoreGraphics
import ApplicationServices

public struct OpenWindowInfo: Identifiable, Hashable, Sendable {
    public var id: String { "window:\(windowId)" }
    public let windowId: UInt32
    public let pid: Int32
    public let appName: String
    public let appPath: String
    public let bundleId: String
    public let title: String
}

/// Lists live macOS windows and switches focus to them.
public enum WindowManager {
    public static func listOpenWindows(excludingSelf: Bool = true) -> [OpenWindowInfo] {
        let myPid = ProcessInfo.processInfo.processIdentifier
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        var runningByPid: [Int32: NSRunningApplication] = [:]
        for app in NSWorkspace.shared.runningApplications {
            runningByPid[app.processIdentifier] = app
        }

        var out: [OpenWindowInfo] = []
        var seen: Set<String> = []

        for entry in list {
            guard let layer = entry[kCGWindowLayer as String] as? Int, layer == 0,
                  let pid = entry[kCGWindowOwnerPID as String] as? Int32,
                  let winId = entry[kCGWindowNumber as String] as? UInt32 else { continue }
            if excludingSelf && pid == myPid { continue }

            let bounds = entry[kCGWindowBounds as String] as? [String: Any]
            let w = bounds?["Width"] as? Double ?? 0
            let h = bounds?["Height"] as? Double ?? 0
            if w < 60 || h < 40 { continue }

            let ownerName = (entry[kCGWindowOwnerName as String] as? String) ?? ""
            let rawTitle = (entry[kCGWindowName as String] as? String) ?? ""
            let running = runningByPid[pid]
            if running?.activationPolicy != .regular { continue }

            let appName = running?.localizedName ?? ownerName
            guard !appName.isEmpty else { continue }

            let title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            let displayTitle = title.isEmpty ? appName : title
            let dedupKey = "\(pid):\(displayTitle)"
            guard seen.insert(dedupKey).inserted else { continue }

            out.append(OpenWindowInfo(
                windowId: winId,
                pid: pid,
                appName: appName,
                appPath: running?.bundleURL?.path ?? "",
                bundleId: running?.bundleIdentifier ?? "",
                title: displayTitle
            ))
        }
        return out
    }

    public static func focusWindow(pid: Int32, title: String) {
        guard let app = NSRunningApplication(processIdentifier: pid) else { return }
        app.activate(options: [.activateAllWindows])

        // If Accessibility permission is granted, raise the specific matching window.
        if AXIsProcessTrusted() {
            let axApp = AXUIElementCreateApplication(pid)
            var windowsRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &windowsRef) == .success,
               let windows = windowsRef as? [AXUIElement] {
                for win in windows {
                    var titleRef: CFTypeRef?
                    if AXUIElementCopyAttributeValue(win, kAXTitleAttribute as CFString, &titleRef) == .success,
                       let winTitle = titleRef as? String,
                       winTitle == title {
                        AXUIElementPerformAction(win, kAXRaiseAction as CFString)
                        AXUIElementSetAttributeValue(win, kAXMainAttribute as CFString, kCFBooleanTrue)
                        break
                    }
                }
            }
        }
    }

    public static func closeWindow(pid: Int32, title: String) {
        guard AXIsProcessTrusted() else { return }
        let axApp = AXUIElementCreateApplication(pid)
        var windowsRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &windowsRef) == .success,
           let windows = windowsRef as? [AXUIElement] {
            for win in windows {
                var titleRef: CFTypeRef?
                if AXUIElementCopyAttributeValue(win, kAXTitleAttribute as CFString, &titleRef) == .success,
                   let winTitle = titleRef as? String,
                   winTitle == title {
                    var closeBtn: CFTypeRef?
                    if AXUIElementCopyAttributeValue(win, kAXCloseButtonAttribute as CFString, &closeBtn) == .success,
                       let btn = closeBtn {
                        AXUIElementPerformAction(btn as! AXUIElement, kAXPressAction as CFString)
                    }
                    break
                }
            }
        }
    }
}
