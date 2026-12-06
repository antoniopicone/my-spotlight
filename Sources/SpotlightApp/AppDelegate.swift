import AppKit
import SwiftUI
import SpotlightCore

/// Borderless floating panel that accepts key focus without stealing menu bar ownership.
final class SpotlightPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@main
@MainActor
final class SpotlightAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var panel: SpotlightPanel!
    private var statusItem: NSStatusItem!
    private var viewModel: SpotlightViewModel!
    private let hotkeyManager = GlobalHotkeyManager()
    private var keyMonitor: Any?

    static func main() {
        let app = NSApplication.shared
        let delegate = SpotlightAppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        viewModel = SpotlightViewModel()
        viewModel.onHideRequested = { [weak self] in self?.hidePanel() }
        viewModel.onHotkeyChanged = { [weak self] cfg in self?.registerHotkey(cfg) }
        viewModel.onPositionChanged = { [weak self] in self?.positionPanel() }

        setupStatusItem()
        setupPanel()
        registerHotkey(viewModel.settings.hotkey)
        installKeyboardMonitor()

        // Open on launch (shows Setup Tour on first run, or launcher directly)
        showPanel()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let btn = statusItem.button {
            btn.image = NSImage(systemSymbolName: "sparkle.magnifyingglass", accessibilityDescription: "Spotlight")
            btn.image?.isTemplate = true
        }
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Apri / Chiudi Spotlight", action: #selector(togglePanel), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Impostazioni…", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "Avvia tour iniziale", action: #selector(openTour), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Esci da Spotlight", action: #selector(quitApp), keyEquivalent: "q"))
        for item in menu.items { item.target = self }
        statusItem.menu = menu
    }

    private func setupPanel() {
        let initialWidth: CGFloat = viewModel.settings.previewPane ? 820 : 620
        let initialHeight: CGFloat = 520
        panel = SpotlightPanel(
            contentRect: NSRect(x: 0, y: 0, width: initialWidth, height: initialHeight),
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isMovableByWindowBackground = false
        panel.delegate = self

        let hosting = NSHostingView(rootView: LauncherView(vm: viewModel))
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hosting

        positionPanel()
    }

    private func registerHotkey(_ config: HotkeyConfig) {
        hotkeyManager.register(config) { [weak self] in
            Task { @MainActor in
                self?.togglePanel()
            }
        }
    }

    private func installKeyboardMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.panel.isVisible else { return event }

            // Let SettingsView handle its own key events (except Esc)
            if self.viewModel.activeSurface != .launcher {
                if event.keyCode == 53 { // Escape
                    self.viewModel.handleEscape()
                    return nil
                }
                return event
            }

            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            switch event.keyCode {
            case 53: // Escape
                self.viewModel.handleEscape()
                return nil
            case 125: // Down arrow
                self.viewModel.moveSelection(delta: 1)
                return nil
            case 126: // Up arrow
                self.viewModel.moveSelection(delta: -1)
                return nil
            case 48: // Tab
                self.viewModel.handleTabCompletion()
                return nil
            case 124: // Right arrow (enter folder preview when cursor at end or browsing folder)
                if self.viewModel.isBrowsingFolder || (self.viewModel.selectedRow?.kind == .file && self.viewModel.selectedRow?.payload.isDir == true) {
                    if self.viewModel.enterFolder() { return nil }
                }
                return event
            case 123: // Left arrow (leave folder preview)
                if self.viewModel.isBrowsingFolder {
                    if self.viewModel.leaveFolder() { return nil }
                }
                return event
            case 36, 76: // Return / Enter
                self.viewModel.activateSelected(secondary: flags.contains(.shift))
                return nil
            default:
                // Cmd+, opens Settings directly
                if flags == .command && event.charactersIgnoringModifiers == "," {
                    self.viewModel.activeSurface = .settings
                    return nil
                }
                return event
            }
        }
    }

    private func positionPanel() {
        let screen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens.first
        guard let visible = screen?.visibleFrame else { return }

        let targetW: CGFloat = min(viewModel.settings.previewPane ? 820 : 620, visible.width - 48)
        let targetH: CGFloat = min(540, visible.height - 64)
        let margin: CGFloat = 24

        let usableW = max(0, visible.width - targetW - margin * 2)
        let usableH = max(0, visible.height - targetH - margin * 2)

        let hFrac = CGFloat(viewModel.settings.horizontalPosition) / 100.0
        let vFrac = CGFloat(viewModel.settings.verticalPosition) / 100.0

        let x = visible.minX + margin + usableW * hFrac
        // verticalPosition: 0% is top, 100% is bottom (AppKit Y grows upward)
        let y = visible.maxY - margin - targetH - usableH * vFrac

        panel.setFrame(NSRect(x: round(x), y: round(y), width: round(targetW), height: round(targetH)), display: true)
    }

    @objc private func togglePanel() {
        if panel.isVisible {
            hidePanel()
        } else {
            showPanel()
        }
    }

    private func showPanel() {
        positionPanel()
        viewModel.onLauncherOpened()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private func hidePanel() {
        panel.orderOut(nil)
    }

    @objc private func openSettings() {
        viewModel.activeSurface = .settings
        showPanel()
    }

    @objc private func openTour() {
        viewModel.activeSurface = .tour
        showPanel()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    // Dismiss automatically when user clicks outside Spotlight
    func windowDidResignKey(_ notification: Notification) {
        if panel.isVisible && viewModel.activeSurface == .launcher {
            hidePanel()
        }
    }
}
