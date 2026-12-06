import Foundation
import AppKit
import Combine
import SpotlightCore

public enum ActiveSurface: Equatable {
    case launcher
    case settings
    case tour
}

public struct FolderStackFrame {
    public let path: String
    public let entries: [FolderEntry]
    public let index: Int
}

@MainActor
public final class SpotlightViewModel: ObservableObject {
    // MARK: - Published UI State
    @Published public var query: String = "" {
        didSet {
            if query != oldValue {
                onQueryChanged()
            }
        }
    }
    @Published public var rows: [SpotlightRow] = []
    @Published public var selectedIndex: Int = 0 {
        didSet {
            if selectedIndex != oldValue {
                onSelectionChanged()
            }
        }
    }
    @Published public var armedKey: String = ""
    @Published public var toastMessage: String = ""
    @Published public var activeSurface: ActiveSurface = .launcher

    // Settings
    @Published public var settings: SpotlightSettings
    @Published public var settingsError: String = ""

    // Preview & Folder Browsing
    @Published public var previewContent: PreviewContent = .empty
    @Published public var folderPath: String = ""
    @Published public var folderEntries: [FolderEntry] = []
    @Published public var folderIndex: Int = 0
    @Published public var folderTruncated: Bool = false
    private var folderStack: [FolderStackFrame] = []

    // AI Session (persists across hide/show until query cleared)
    @Published public var aiActive: Bool = false
    @Published public var aiBusy: Bool = false
    @Published public var aiQuery: String = ""
    @Published public var aiProgress: String = ""
    @Published public var aiError: String = ""
    @Published public var aiResponse: AIResponse? = nil
    @Published public var checklistState: [String: Set<Int>] = [:]
    @Published public var galleryStatus: [String: String] = [:]

    // Callbacks to AppDelegate
    public var onHideRequested: (() -> Void)?
    public var onHotkeyChanged: ((HotkeyConfig) -> Void)?
    public var onPositionChanged: (() -> Void)?

    // Services & Caches
    public let clipboardManager: ClipboardManager
    private let settingsStore = SettingsStore()
    private let frecencyStore = FrecencyPersistence()
    private let currencyStore = CurrencyRateStore()
    private var usage: FrecencyStoreData
    private var apps: [DiscoveredApp] = []
    private var openWindows: [OpenWindowInfo] = []
    private var toggleStates: [String: Bool] = [:]
    private var cachedCurrencyRates: [String: ExchangeRate] = [:]

    // Async Provider State
    private var fileRowsCache: [FileCandidate] = []
    private var fileQueryFor: String = ""
    private var suggestionCache: [String] = []
    private var suggestionFor: String = ""
    private var activeViewName: String = ""
    private var activeViewRows: [SpotlightRow] = []
    private var activeViewLoading: Bool = false
    private var tldrPageCache: TldrPage? = nil
    private var tldrFor: String = ""
    private var pinnedKey: String = ""

    // Debounce / Async tasks
    private var fileTask: Task<Void, Never>?
    private var suggestTask: Task<Void, Never>?
    private var currencyTask: Task<Void, Never>?
    private var viewTask: Task<Void, Never>?
    private var tldrTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?
    private var aiTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    public init() {
        let loadedSettings = settingsStore.load()
        self.settings = loadedSettings
        self.usage = frecencyStore.load()
        self.clipboardManager = ClipboardManager()
        self.clipboardManager.startMonitoring()

        if !loadedSettings.tourCompleted {
            self.activeSurface = .tour
        }

        Task { [weak self] in
            guard let self else { return }
            let rates = await self.currencyStore.cachedRates()
            self.cachedCurrencyRates = rates
        }
        refreshEnvironment()
    }

    public func onLauncherOpened() {
        armedKey = ""
        refreshEnvironment()
        rebuildRows()
    }

    public func refreshEnvironment() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let scannedApps = AppDiscovery.scan()
            let windows = WindowManager.listOpenWindows()
            let toggles = SystemCommands.shared.probeToggleStates()
            DispatchQueue.main.async {
                guard let self else { return }
                self.apps = scannedApps
                self.openWindows = windows
                self.toggleStates = toggles
                self.rebuildRows()
            }
        }
    }

    // MARK: - Settings Mutations
    public func updateSettings(_ mutate: (inout SpotlightSettings) -> Void) {
        let oldHotkey = settings.hotkey
        let oldVert = settings.verticalPosition
        let oldHoriz = settings.horizontalPosition
        mutate(&settings)
        settings.normalize()
        do {
            try settingsStore.save(settings)
            settingsError = ""
        } catch {
            settingsError = error.localizedDescription
        }
        if settings.hotkey != oldHotkey {
            onHotkeyChanged?(settings.hotkey)
        }
        if settings.verticalPosition != oldVert || settings.horizontalPosition != oldHoriz {
            onPositionChanged?()
        }
        rebuildRows()
    }

    public func resetLearningData() {
        usage = FrecencyStoreData()
        frecencyStore.reset()
        showToast("Dati di apprendimento azzerati")
        rebuildRows()
    }

    public func openDataFolder() {
        SpotlightPaths.ensureDirectories()
        NSWorkspace.shared.open(SpotlightPaths.appSupportDirectory)
        onHideRequested?()
    }

    public func openSettingsFile() {
        SpotlightPaths.ensureDirectories()
        if !FileManager.default.fileExists(atPath: SpotlightPaths.settingsURL.path) {
            try? settingsStore.save(settings)
        }
        NSWorkspace.shared.open(SpotlightPaths.settingsURL)
        onHideRequested?()
    }

    // MARK: - Query & Navigation
    private func onQueryChanged() {
        armedKey = ""
        pinnedKey = ""
        resetFolderBrowsing()
        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            cancelAI()
        }
        scheduleAsyncProviders()
        rebuildRows()
    }

    private func onSelectionChanged() {
        armedKey = ""
        resetFolderBrowsing()
        schedulePreview()
    }

    public var isBrowsingFolder: Bool { !folderPath.isEmpty }

    public var selectedRow: SpotlightRow? {
        guard rows.indices.contains(selectedIndex) else { return nil }
        return rows[selectedIndex]
    }

    public var showPreviewPane: Bool {
        settings.previewPane && !aiActive && activeSurface == .launcher && !rows.isEmpty
    }

    public func moveSelection(delta: Int) {
        if isBrowsingFolder {
            guard !folderEntries.isEmpty else { return }
            folderIndex = (folderIndex + delta + folderEntries.count) % folderEntries.count
            return
        }
        guard !rows.isEmpty else { return }
        var next = (selectedIndex + delta + rows.count) % rows.count
        for _ in 0..<rows.count {
            if rows[next].kind != .noop { break }
            next = (next + (delta >= 0 ? 1 : -1) + rows.count) % rows.count
        }
        selectedIndex = next
        if rows.indices.contains(next) {
            pinnedKey = rows[next].id
        }
    }

    @discardableResult
    public func enterFolder() -> Bool {
        guard showPreviewPane else { return false }
        let targetPath: String
        if isBrowsingFolder {
            guard folderEntries.indices.contains(folderIndex), folderEntries[folderIndex].isDir else { return false }
            targetPath = folderEntries[folderIndex].path
        } else {
            guard let row = selectedRow, row.kind == .file, row.payload.isDir else { return false }
            targetPath = row.payload.path
        }

        let result = FileSearchProvider.browseDirectory(path: targetPath)
        folderStack.append(FolderStackFrame(path: folderPath, entries: folderEntries, index: folderIndex))
        folderPath = targetPath
        folderEntries = result.entries
        folderTruncated = result.truncated
        folderIndex = 0
        return true
    }

    @discardableResult
    public func leaveFolder() -> Bool {
        guard let prev = folderStack.popLast() else { return false }
        folderPath = prev.path
        folderEntries = prev.entries
        folderIndex = prev.index
        folderTruncated = false
        return true
    }

    public func resetFolderBrowsing() {
        folderStack = []
        folderPath = ""
        folderEntries = []
        folderIndex = 0
        folderTruncated = false
    }

    public func handleTabCompletion() {
        if isBrowsingFolder {
            if folderEntries.indices.contains(folderIndex), folderEntries[folderIndex].isDir {
                query = FileSearchProvider.abbreviateHome(folderEntries[folderIndex].path) + "/"
            }
            return
        }
        let completion = QueryParser.completionText(for: selectedRow)
        if !completion.isEmpty {
            query = completion
        }
    }

    public func handleEscape() {
        if activeSurface != .launcher {
            if activeSurface == .tour {
                updateSettings { $0.tourCompleted = true }
            }
            activeSurface = .launcher
            return
        }
        if isBrowsingFolder {
            resetFolderBrowsing()
            return
        }
        if aiActive {
            cancelAI()
            query = ""
            return
        }
        if !query.isEmpty {
            query = ""
            return
        }
        onHideRequested?()
    }

    // MARK: - Row Activation (Enter / Shift+Enter)
    public func activateSelected(secondary: Bool = false) {
        if isBrowsingFolder {
            guard folderEntries.indices.contains(folderIndex) else { return }
            let entry = folderEntries[folderIndex]
            if secondary {
                AppDiscovery.revealInFinder(path: entry.path)
            } else {
                NSWorkspace.shared.open(URL(fileURLWithPath: entry.path))
            }
            onHideRequested?()
            return
        }

        guard let row = selectedRow, row.kind != .noop else { return }
        activate(row: row, secondary: secondary)
    }

    public func activate(row: SpotlightRow, secondary: Bool = false) {
        // Two-step confirmation for destructive commands
        if row.confirm && !secondary {
            if armedKey != row.id {
                armedKey = row.id
                return
            }
            armedKey = ""
        }

        // Record learning signal
        if settings.learningEnabled && (row.resultType == .app || row.resultType == .window || row.resultType == .action || row.resultType == .file) {
            let parsed = QueryParser.parse(query)
            let ctxKeys = QueryParser.contextKeys(for: parsed)
            let meta: FrecencyMeta? = row.kind == .file
                ? FrecencyMeta(path: row.payload.path, name: row.title, dir: row.payload.dir, isDir: row.payload.isDir)
                : nil
            usage = FrecencyEngine.bump(store: usage, id: row.stableId, contextKeys: ctxKeys, meta: meta)
            let snapshot = usage
            DispatchQueue.global(qos: .utility).async { [frecencyStore] in
                frecencyStore.save(snapshot)
            }
        }

        switch row.kind {
        case .app:
            if secondary {
                AppDiscovery.revealInFinder(path: row.payload.path)
            } else {
                AppDiscovery.launch(path: row.payload.path)
            }
            onHideRequested?()

        case .window:
            if secondary {
                WindowManager.closeWindow(pid: row.payload.pid, title: row.payload.windowTitle)
                refreshEnvironment()
            } else {
                WindowManager.focusWindow(pid: row.payload.pid, title: row.payload.windowTitle)
                onHideRequested?()
            }

        case .file:
            if secondary {
                AppDiscovery.revealInFinder(path: row.payload.path)
            } else {
                NSWorkspace.shared.open(URL(fileURLWithPath: row.payload.path))
            }
            onHideRequested?()

        case .action:
            let key = row.payload.stringValue
            let isToggle = SystemCommands.shared.execute(key: key)
            if isToggle {
                // Keep launcher open and refresh live toggle state
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                    self?.refreshEnvironment()
                }
            } else {
                onHideRequested?()
            }

        case .spotlightSettings:
            if secondary {
                openSettingsFile()
            } else {
                activeSurface = .settings
            }

        case .spotlightData:
            openDataFolder()

        case .spotlightTour:
            activeSurface = .tour

        case .quicklink, .url, .web:
            if secondary {
                clipboardManager.copyToPasteboard(row.payload.url)
                showToast("URL copiato")
            } else if let u = URL(string: row.payload.url) {
                NSWorkspace.shared.open(u)
                onHideRequested?()
            }

        case .spotifyJam:
            if secondary {
                clipboardManager.copyToPasteboard(row.payload.url)
                showToast("Link di invito copiato")
            } else {
                ReminderCalendarProvider.openSpotifyJam(urlString: row.payload.url)
                onHideRequested?()
            }

        case .calc, .unit, .currency:
            let text = secondary ? row.title : row.payload.stringValue
            clipboardManager.copyToPasteboard(text)
            showToast("Copiato: \(text)")
            onHideRequested?()

        case .clipboard:
            if let entry = clipboardManager.allEntries().first(where: { $0.id == row.payload.clipboardId }) {
                if secondary {
                    clipboardManager.removeEntry(id: entry.id)
                    showToast("Rimosso dalla cronologia")
                    rebuildRows()
                } else {
                    clipboardManager.copyEntry(entry)
                    showToast("Copiato negli appunti")
                    onHideRequested?()
                }
            }

        case .reminder:
            guard let due = row.payload.date else { return }
            let msg = row.payload.stringValue
            ReminderCalendarProvider.createReminder(title: msg, dueDate: due) { [weak self] result in
                switch result {
                case .success(let info):
                    self?.showToast(info)
                    self?.query = ""
                    self?.onHideRequested?()
                case .failure(let err):
                    self?.showToast(err.localizedDescription)
                }
            }

        case .calendar:
            guard let start = row.payload.date, let end = row.payload.endDate else { return }
            let event = ParsedEvent(
                title: row.payload.stringValue,
                start: start,
                end: end,
                durationMinutes: row.payload.durationMinutes,
                allDay: row.payload.allDay,
                label: row.subtitle
            )
            ReminderCalendarProvider.createCalendarEvent(event) { [weak self] result in
                switch result {
                case .success(let info):
                    self?.showToast(info)
                    self?.query = ""
                    self?.onHideRequested?()
                case .failure(let err):
                    self?.showToast(err.localizedDescription)
                }
            }

        case .view:
            query = row.payload.query

        case .ports:
            if secondary || row.payload.url.isEmpty {
                clipboardManager.copyToPasteboard(row.payload.stringValue)
                showToast("Copiato: \(row.payload.stringValue)")
            } else if let u = URL(string: row.payload.url) {
                NSWorkspace.shared.open(u)
                onHideRequested?()
            }

        case .ssh:
            if secondary {
                clipboardManager.copyToPasteboard("ssh \(row.payload.stringValue)")
                showToast("Comando SSH copiato")
            } else {
                ProcessRunner.openInTerminal(argv: row.payload.terminalArgv)
                onHideRequested?()
            }

        case .docker, .services:
            if secondary {
                clipboardManager.copyToPasteboard(row.payload.stringValue)
                showToast("Copiato: \(row.payload.stringValue)")
            } else {
                ProcessRunner.openInTerminal(argv: row.payload.terminalArgv)
                onHideRequested?()
            }

        case .mounts:
            if secondary {
                clipboardManager.copyToPasteboard(row.payload.path)
                showToast("Percorso copiato")
            } else {
                NSWorkspace.shared.open(URL(fileURLWithPath: row.payload.path))
                onHideRequested?()
            }

        case .audio:
            if secondary {
                clipboardManager.copyToPasteboard(row.title)
                showToast("Copiato: \(row.title)")
            } else if let rawId = row.payload.extra["deviceID"], let devId = UInt32(rawId) {
                let isInput = row.payload.extra["isInput"] == "true"
                SystemAudioHelper.setDefaultDevice(devId, isInput: isInput)
                showToast("\(isInput ? "Ingresso" : "Uscita") impostato su \(row.title)")
                loadViewAsync(name: "audio", filterText: QueryParser.parse(query).text)
            }

        case .wifi:
            if secondary {
                clipboardManager.copyToPasteboard(row.payload.stringValue)
                showToast("SSID copiato")
            } else {
                let connected = row.payload.extra["connected"] == "true"
                let iface = row.payload.extra["interface"] ?? "en0"
                SystemViewsProvider.performWiFiAction(ssid: row.payload.stringValue, interface: iface, connected: connected)
                onHideRequested?()
            }

        case .bluetooth:
            if secondary {
                clipboardManager.copyToPasteboard(row.payload.stringValue)
                showToast("Indirizzo copiato")
            } else {
                let disconnect = row.payload.extra["connected"] == "true"
                SystemViewsProvider.performBluetoothAction(address: row.payload.stringValue, disconnect: disconnect)
                showToast(disconnect ? "Disconnessione da \(row.title)…" : "Connessione a \(row.title)…")
                onHideRequested?()
            }

        case .top:
            if secondary {
                clipboardManager.copyToPasteboard(row.payload.stringValue)
                showToast("Comando copiato")
            } else {
                let pid = row.payload.pid
                guard pid > 0 else { return }
                let rc = Darwin.kill(pid, SIGTERM)
                if rc == 0 {
                    showToast("Terminato \(row.title) (PID \(pid))")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                        guard let self else { return }
                        self.loadViewAsync(name: "top", filterText: QueryParser.parse(self.query).text)
                    }
                } else {
                    showToast("Permesso negato per PID \(pid)")
                }
            }

        case .tldr:
            if secondary {
                clipboardManager.copyToPasteboard(row.payload.stringValue)
                showToast("Comando copiato")
            } else {
                ProcessRunner.openInTerminal(argv: ["man", row.payload.stringValue])
                onHideRequested?()
            }

        case .aiPrompt:
            submitAI(prompt: row.payload.stringValue)

        case .noop:
            break
        }
    }

    // MARK: - Ask AI
    public func submitAI(prompt: String) {
        guard settings.aiEnabled else {
            activeSurface = .settings
            showToast("Abilita Chiedi all'AI nelle Impostazioni")
            return
        }
        let cleaned = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        aiTask?.cancel()
        AIService.shared.cancel()

        aiActive = true
        aiBusy = true
        aiQuery = cleaned
        aiProgress = ""
        aiError = ""
        aiResponse = nil
        galleryStatus = [:]

        let currentSettings = settings
        aiTask = Task { [weak self] in
            guard let strongSelf = self else { return }
            do {
                let resp = try await AIService.shared.ask(query: cleaned, settings: currentSettings) { chunk in
                    Task { @MainActor [weak strongSelf] in
                        guard let vm = strongSelf, vm.aiBusy else { return }
                        vm.aiProgress = String((vm.aiProgress + chunk).suffix(4096))
                    }
                }
                guard !Task.isCancelled else { return }
                strongSelf.aiResponse = resp
                strongSelf.aiBusy = false
            } catch {
                guard !Task.isCancelled else { return }
                strongSelf.aiError = error.localizedDescription
                strongSelf.aiBusy = false
            }
        }
    }

    public func cancelAI() {
        aiTask?.cancel()
        aiTask = nil
        AIService.shared.cancel()
        aiActive = false
        aiBusy = false
        aiProgress = ""
        aiError = ""
        aiResponse = nil
        aiQuery = ""
    }

    public func performGalleryAction(id: String, localPath: String, action: String) {
        do {
            if action == "apply" {
                let dest = try AIService.shared.applyWallpaper(localPath: localPath, id: id)
                galleryStatus[id] = "Impostato e salvato in \(dest.lastPathComponent)"
                showToast("Sfondo aggiornato")
            } else {
                let dest = try AIService.shared.saveGalleryImage(localPath: localPath, id: id)
                galleryStatus[id] = "Salvato in ~/Pictures/Spotlight/\(dest.lastPathComponent)"
                showToast("Immagine salvata")
            }
        } catch {
            galleryStatus[id] = "Errore: \(error.localizedDescription)"
        }
    }

    public func copyText(_ text: String) {
        clipboardManager.copyToPasteboard(text)
        showToast("Copiato negli appunti")
    }

    public func openURL(_ urlString: String) {
        if let u = URL(string: urlString) {
            NSWorkspace.shared.open(u)
            onHideRequested?()
        }
    }

    public func showToast(_ message: String) {
        toastTask?.cancel()
        toastMessage = message
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled else { return }
            self?.toastMessage = ""
        }
    }

    // MARK: - Async Provider Scheduling
    private func scheduleAsyncProviders() {
        let parsed = QueryParser.parse(query)

        // 1. Colon System View (`ports:`, `ssh:`, `docker:`, etc.)
        if QueryParser.isView(parsed.filter) {
            loadViewAsync(name: parsed.filter, filterText: parsed.text)
            return
        } else {
            activeViewName = ""
            activeViewRows = []
            activeViewLoading = false
            viewTask?.cancel()
        }

        // 2. Files (when filtered, path-like, or always-included)
        let wantFiles = settings.fileSearch && (
            parsed.filter == "file"
            || FileSearchProvider.isPathLike(parsed.text)
            || (parsed.filter.isEmpty && settings.fileSearchAlways && parsed.text.count >= 2)
        )
        if wantFiles && !parsed.text.isEmpty {
            let q = parsed.text
            if q != fileQueryFor {
                fileTask?.cancel()
                fileTask = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 120_000_000)
                    guard !Task.isCancelled else { return }
                    let hits = await Task.detached(priority: .userInitiated) {
                        FileSearchProvider.search(query: q, limit: 50)
                    }.value
                    guard !Task.isCancelled else { return }
                    await MainActor.run {
                        self?.fileQueryFor = q
                        self?.fileRowsCache = hits
                        self?.rebuildRows()
                    }
                }
            }
        } else {
            fileTask?.cancel()
            fileRowsCache = []
            fileQueryFor = ""
        }

        // 3. Currency live rates
        if settings.currencyRates && (parsed.filter.isEmpty || parsed.filter == "unit" || parsed.filter == "calc") {
            if let cq = CurrencyEngine.parse(parsed.text, defaultCurrency: settings.defaultCurrency) {
                currencyTask?.cancel()
                currencyTask = Task { [weak self] in
                    guard let self else { return }
                    let updated = await self.currencyStore.fetchRates(for: cq)
                    guard !Task.isCancelled else { return }
                    self.cachedCurrencyRates = updated
                    self.rebuildRows()
                }
            }
        }

        // 4. Web suggestions (opt-in)
        if settings.webSuggestions && settings.maxSuggestions > 0
            && (parsed.filter.isEmpty || parsed.filter == "web")
            && parsed.text.count >= 2 && WebEngine.bang(parsed.text) == nil {
            let q = parsed.text
            if q != suggestionFor {
                suggestTask?.cancel()
                suggestTask = Task { [weak self] in
                    guard let self else { return }
                    try? await Task.sleep(nanoseconds: 200_000_000)
                    guard !Task.isCancelled else { return }
                    let list = await WebEngine.fetchSuggestions(query: q, engineKey: self.settings.searchEngine, limit: self.settings.maxSuggestions)
                    guard !Task.isCancelled else { return }
                    self.suggestionFor = q
                    self.suggestionCache = list
                    self.rebuildRows()
                }
            }
        } else {
            suggestTask?.cancel()
            suggestionCache = []
            suggestionFor = ""
        }

        // 5. tldr / man
        if parsed.filter == "tldr" && !parsed.text.isEmpty {
            let cmd = parsed.text.split(separator: " ").first.map(String.init) ?? ""
            if cmd != tldrFor {
                tldrTask?.cancel()
                tldrTask = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 140_000_000)
                    guard !Task.isCancelled else { return }
                    let page = await Task.detached(priority: .userInitiated) { TldrProvider.lookup(cmd) }.value
                    guard !Task.isCancelled else { return }
                    self?.tldrFor = cmd
                    self?.tldrPageCache = page
                    self?.rebuildRows()
                }
            }
        } else {
            tldrTask?.cancel()
            tldrPageCache = nil
            tldrFor = ""
        }
    }

    private func loadViewAsync(name: String, filterText: String) {
        activeViewName = name
        activeViewLoading = true
        viewTask?.cancel()
        viewTask = Task { [weak self] in
            let res = await Task.detached(priority: .userInitiated) {
                SystemViewsProvider.load(viewName: name, query: filterText)
            }.value
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.activeViewName == name else { return }
                self.activeViewRows = res.rows
                self.activeViewLoading = false
                self.rebuildRows()
            }
        }
    }

    // MARK: - Unified Row Builder
    public func rebuildRows() {
        let parsed = QueryParser.parse(query)
        let nowMs = Date().timeIntervalSince1970 * 1000
        let ctxKey = QueryParser.contextKey(for: parsed)

        func applyBonuses(_ row: inout SpotlightRow) {
            let b = FrecencyEngine.bonuses(store: usage, id: row.stableId, contextKey: ctxKey, now: nowMs, enabled: settings.learningEnabled)
            row.recencyBonus = b.recency
            row.frequencyBonus = b.frequency
            row.contextBonus = b.context
        }

        // Dedicated colon system views
        if QueryParser.isView(parsed.filter) {
            if activeViewLoading && activeViewRows.isEmpty {
                let info = QueryParser.viewDetails(parsed.filter)
                setRows([SpotlightRow(
                    key: "view.loading",
                    kind: .noop,
                    resultType: .noop,
                    title: "Caricamento \(info?.title.lowercased() ?? parsed.filter)…",
                    section: info?.title ?? parsed.filter,
                    icon: .sfSymbol(info?.sfSymbol ?? "gearshape"),
                    primaryLabel: ""
                )])
            } else {
                setRows(activeViewRows)
            }
            return
        }

        // Dedicated `ai:` filter
        if parsed.filter == "ai" {
            var p = RowPayload(); p.stringValue = parsed.text
            let title = parsed.text.isEmpty ? "Chiedi qualsiasi cosa all'AI…" : "Chiedi all'AI: \(parsed.text)"
            let subtitle = settings.aiEnabled
                ? "Premi Invio per inviare tramite \(settings.aiProvider.capitalized) CLI"
                : "Chiedi all'AI disattivato — premi Invio per aprire le impostazioni AI"
            setRows([SpotlightRow(
                key: "ai:prompt",
                kind: .aiPrompt,
                resultType: .intent,
                title: title,
                subtitle: subtitle,
                section: "Chiedi all'AI",
                accessory: settings.aiProvider.capitalized,
                icon: .sfSymbol("sparkles"),
                primaryLabel: settings.aiEnabled ? "Chiedi all'AI" : "Configura AI",
                payload: p
            )])
            return
        }

        // Dedicated `tldr:` / `man` filter
        if parsed.filter == "tldr" {
            if let page = tldrPageCache, tldrFor == (parsed.text.split(separator: " ").first.map(String.init) ?? "") {
                var p = RowPayload(); p.stringValue = page.name
                var list = [SpotlightRow(
                    key: "tldr:\(page.name)",
                    kind: .tldr,
                    resultType: .intent,
                    title: page.name,
                    subtitle: page.description,
                    section: "Manuale / tldr",
                    accessory: "\(page.examples.count) esempi",
                    icon: .sfSymbol("book.pages"),
                    primaryLabel: "Apri pagina man",
                    secondaryLabel: "Copia comando",
                    payload: p
                )]
                for (idx, ex) in page.examples.enumerated() {
                    var ep = RowPayload(); ep.stringValue = ex.command
                    list.append(SpotlightRow(
                        key: "tldr.ex:\(idx)",
                        kind: .calc,
                        resultType: .intent,
                        title: ex.command,
                        subtitle: ex.description,
                        section: "Esempi",
                        accessory: "Copia",
                        icon: .sfSymbol("terminal"),
                        primaryLabel: "Copia comando",
                        payload: ep
                    ))
                }
                setRows(list)
            } else {
                setRows([SpotlightRow(
                    key: "tldr.wait",
                    kind: .noop,
                    resultType: .noop,
                    title: parsed.text.isEmpty ? "Digita un comando (es. man tar)" : "Ricerca di \(parsed.text)…",
                    section: "Manuale / tldr",
                    icon: .sfSymbol("book.pages"),
                    primaryLabel: ""
                )])
            }
            return
        }

        // Empty query: show top frecent apps + quick macOS actions
        if parsed.raw.isEmpty {
            var initial: [SpotlightRow] = []
            for app in apps {
                var p = RowPayload(); p.path = app.path; p.bundleId = app.bundleId
                var row = SpotlightRow(
                    key: "app:\(app.path)",
                    stableId: app.stableId,
                    kind: .app,
                    resultType: .app,
                    title: app.name,
                    subtitle: "",
                    section: "Applicazioni",
                    accessory: "Applicazione",
                    icon: .appPath(app.path),
                    primaryLabel: "Apri",
                    secondaryLabel: "Mostra nel Finder",
                    textMatch: 100,
                    payload: p
                )
                applyBonuses(&row)
                initial.append(row)
            }
            let topApps = Array(RankingEngine.rank(initial, limit: settings.maxApps))
            var quickActions: [SpotlightRow] = []
            for key in ["spotlight.settings", "app.darkmode", "dev.wifi", "cap.region"] {
                if let def = SystemCommands.commands.first(where: { $0.key == key }) {
                    quickActions.append(makeCommandRow(def, score: 100))
                }
            }
            setRows(topApps + quickActions)
            return
        }

        var collected: [SpotlightRow] = []
        let filter = parsed.filter
        let text = parsed.text

        // 1. View completions (when no active filter)
        if filter.isEmpty {
            for viewName in QueryParser.viewCompletions(text) {
                guard let info = QueryParser.viewDetails(viewName) else { continue }
                var p = RowPayload(); p.query = "\(viewName): "
                collected.append(SpotlightRow(
                    key: "view:\(viewName)",
                    kind: .view,
                    resultType: .view,
                    title: "\(viewName):",
                    subtitle: info.title,
                    section: "Viste",
                    accessory: "Vista",
                    icon: .sfSymbol(info.sfSymbol),
                    primaryLabel: "Apri vista",
                    textMatch: viewName == text.lowercased() ? FuzzyEngine.matchExact : FuzzyEngine.matchPrefix,
                    payload: p
                ))
            }
        }

        // 2. Calculator
        if (filter.isEmpty || filter == "calc"), let calc = CalcEngine.evaluate(text) {
            var p = RowPayload(); p.stringValue = calc.copyText
            collected.append(SpotlightRow(
                key: "calc:\(text)",
                kind: .calc,
                resultType: .intent,
                title: calc.text,
                subtitle: "= \(text)",
                section: "Calcolatrice",
                accessory: "Risultato",
                icon: .sfSymbol("equal.square.fill"),
                primaryLabel: "Copia risultato",
                secondaryLabel: "Copia formattato",
                textMatch: FuzzyEngine.matchExact,
                payload: p
            ))
        }

        // 3. Unit Conversion
        if (filter.isEmpty || filter == "unit"), let conv = UnitsEngine.convert(text) {
            var p = RowPayload()
            p.stringValue = conv.copyText
            p.relatedTexts = UnitsEngine.related(conv)
            let familyLabel: [String: String] = [
                "length": "Lunghezza", "mass": "Massa", "data": "Dati", "duration": "Durata",
                "speed": "Velocità", "volume": "Volume", "area": "Area", "temperature": "Temperatura"
            ]
            collected.append(SpotlightRow(
                key: "unit:\(text)",
                kind: .unit,
                resultType: .intent,
                title: conv.text,
                subtitle: conv.detail,
                section: "Conversione",
                accessory: familyLabel[conv.family] ?? conv.family.capitalized,
                icon: .sfSymbol("arrow.left.arrow.right"),
                primaryLabel: "Copia valore",
                secondaryLabel: "Copia con unità",
                textMatch: FuzzyEngine.matchExact,
                payload: p
            ))
        }

        // 4. Currency Conversion
        if settings.currencyRates && (filter.isEmpty || filter == "unit" || filter == "calc"),
           let cq = CurrencyEngine.parse(text, defaultCurrency: settings.defaultCurrency) {
            if let res = CurrencyEngine.result(for: cq, rates: cachedCurrencyRates) {
                var p = RowPayload()
                p.stringValue = res.copyText
                p.relatedTexts = res.relatedQuotes
                p.currencyBase = cq.base
                p.currencyQuote = cq.quote
                p.currencyAmount = cq.amount ?? 0
                collected.append(SpotlightRow(
                    key: "currency:\(cq.key):\(text)",
                    kind: .currency,
                    resultType: .intent,
                    title: res.text,
                    subtitle: res.detail,
                    section: "Valuta",
                    accessory: "Tasso live",
                    icon: .sfSymbol("dollarsign.arrow.circlepath"),
                    primaryLabel: "Copia valore",
                    secondaryLabel: "Copia con valuta",
                    textMatch: FuzzyEngine.matchExact,
                    payload: p
                ))
            } else {
                collected.append(SpotlightRow(
                    key: "currency.loading:\(cq.key)",
                    kind: .noop,
                    resultType: .intent,
                    title: "Recupero tasso \(cq.base) → \(cq.quote)…",
                    subtitle: "Tassi di cambio Frankfurter",
                    section: "Valuta",
                    accessory: "Valuta",
                    icon: .sfSymbol("dollarsign.arrow.circlepath"),
                    primaryLabel: "",
                    textMatch: FuzzyEngine.matchPrefix
                ))
            }
        }

        // 5. Natural-Language Reminder
        if (filter.isEmpty || filter == "reminder"), let rem = NaturalTimeEngine.parseReminder(text) {
            var p = RowPayload()
            p.stringValue = rem.message
            p.date = rem.at
            let subtitle = rem.needsTime
                ? "Aggiungi un orario (es. 'tra 20m' o 'domani alle 9')"
                : "\(rem.label ?? "") · Promemoria"
            collected.append(SpotlightRow(
                key: "reminder:\(text)",
                kind: rem.needsTime ? .noop : .reminder,
                resultType: .intent,
                title: rem.message.isEmpty ? "Crea promemoria" : "Promemoria: \(rem.message)",
                subtitle: subtitle,
                section: "Promemoria",
                accessory: rem.label ?? "Promemoria",
                icon: .sfSymbol("bell.badge.fill"),
                primaryLabel: rem.needsTime ? "" : "Crea promemoria",
                textMatch: FuzzyEngine.matchExact,
                payload: p
            ))
        }

        // 6. Natural-Language Calendar Event
        if (filter.isEmpty || filter == "calendar"), let ev = NaturalTimeEngine.parseEvent(text) {
            var p = RowPayload()
            p.stringValue = ev.title
            p.date = ev.start
            p.endDate = ev.end
            p.allDay = ev.allDay
            p.durationMinutes = ev.durationMinutes
            let dur = ev.allDay ? "Tutto il giorno" : NaturalTimeEngine.formatDuration(ev.durationMinutes)
            collected.append(SpotlightRow(
                key: "calendar:\(text)",
                kind: .calendar,
                resultType: .intent,
                title: ev.title,
                subtitle: "\(ev.label) · \(dur)",
                section: "Calendario",
                accessory: "Calendario Apple",
                icon: .sfSymbol("calendar.badge.plus"),
                primaryLabel: "Aggiungi evento",
                textMatch: FuzzyEngine.matchExact,
                payload: p
            ))
        }

        // 7. Spotify Jam & Direct URL
        if (filter.isEmpty || filter == "web"), let detectedURL = WebEngine.detectURL(text) {
            var p = RowPayload(); p.url = detectedURL
            if WebEngine.isSpotifyJamURL(detectedURL) {
                collected.append(SpotlightRow(
                    key: "spotifyjam:\(detectedURL)",
                    kind: .spotifyJam,
                    resultType: .intent,
                    title: "Apri Spotify Jam",
                    subtitle: detectedURL,
                    section: "Spotify",
                    accessory: "Invito Jam",
                    icon: .sfSymbol("music.note.list"),
                    primaryLabel: "Partecipa su Spotify",
                    secondaryLabel: "Copia link",
                    textMatch: FuzzyEngine.matchExact,
                    payload: p
                ))
            } else {
                collected.append(SpotlightRow(
                    key: "url:\(detectedURL)",
                    kind: .url,
                    resultType: .intent,
                    title: "Apri \(detectedURL)",
                    subtitle: "Apri nel browser predefinito",
                    section: "Web",
                    accessory: "URL",
                    icon: .sfSymbol("safari"),
                    primaryLabel: "Apri URL",
                    secondaryLabel: "Copia URL",
                    textMatch: FuzzyEngine.matchExact,
                    payload: p
                ))
            }
        }

        // 8. Web Bangs (`gh swift`, `yt lofi`, `tr ciao in inglese`)
        if (filter.isEmpty || filter == "web"), let bang = WebEngine.bang(text) {
            let url = WebEngine.searchURL(query: bang.query, engineKey: bang.key)
            var p = RowPayload(); p.url = url
            var subtitle = "Cerca su \(bang.engine.name)"
            if bang.key == "tr", let t = WebEngine.translation(bang.query) {
                subtitle = "Traduci \"\(t.text)\" in \(t.name) su DeepL"
            }
            collected.append(SpotlightRow(
                key: "bang:\(bang.key):\(bang.query)",
                kind: .web,
                resultType: .bang,
                title: "\(bang.engine.name): \(bang.query)",
                subtitle: subtitle,
                section: "Ricerca Web",
                accessory: bang.engine.name,
                icon: .sfSymbol(bang.engine.sfSymbol),
                primaryLabel: "Cerca",
                secondaryLabel: "Copia URL",
                textMatch: FuzzyEngine.matchExact,
                payload: p
            ))
        }

        // 9. Applications
        if filter.isEmpty || filter == "app" {
            var appRows: [SpotlightRow] = []
            for app in apps {
                let cand = FuzzyCandidate(title: app.name, subtitle: app.bundleId, keywords: app.keywords, accessory: "Applicazione")
                guard let m = FuzzyEngine.match(cand, query: text) else { continue }
                var p = RowPayload(); p.path = app.path; p.bundleId = app.bundleId
                var row = SpotlightRow(
                    key: "app:\(app.path)",
                    stableId: app.stableId,
                    kind: .app,
                    resultType: .app,
                    title: app.name,
                    subtitle: "",
                    section: "Applicazioni",
                    accessory: "Applicazione",
                    icon: .appPath(app.path),
                    primaryLabel: "Apri",
                    secondaryLabel: "Mostra nel Finder",
                    textMatch: m.score,
                    payload: p
                )
                applyBonuses(&row)
                appRows.append(row)
            }
            collected.append(contentsOf: RankingEngine.rank(appRows, limit: filter == "app" ? 24 : settings.maxApps))
        }

        // 10. Open Windows
        if filter.isEmpty || filter == "window" {
            for win in openWindows {
                let cand = FuzzyCandidate(title: win.title, subtitle: win.appName, keywords: win.bundleId, accessory: "Finestra")
                guard let m = FuzzyEngine.match(cand, query: text) else { continue }
                var p = RowPayload(); p.pid = win.pid; p.windowId = win.windowId; p.windowTitle = win.title; p.path = win.appPath
                var row = SpotlightRow(
                    key: win.id,
                    stableId: "window:\(win.bundleId):\(win.title)",
                    kind: .window,
                    resultType: .window,
                    title: win.title,
                    subtitle: win.appName,
                    section: "Finestre",
                    accessory: "Finestra",
                    icon: win.appPath.isEmpty ? .sfSymbol("macwindow") : .appPath(win.appPath),
                    primaryLabel: "Passa alla finestra",
                    secondaryLabel: "Chiudi finestra",
                    textMatch: m.score,
                    payload: p
                )
                applyBonuses(&row)
                collected.append(row)
            }
        }

        // 11. System Commands & Quicklinks
        if filter.isEmpty || filter == "action" {
            for def in SystemCommands.commands + SystemCommands.quicklinks {
                let cand = FuzzyCandidate(title: def.title, subtitle: def.subtitle, keywords: def.keywords)
                guard let m = FuzzyEngine.match(cand, query: text) else { continue }
                var row = makeCommandRow(def, score: m.score)
                applyBonuses(&row)
                collected.append(row)
            }
        }

        // 12. Files & Folders
        let includeFiles = settings.fileSearch && (filter == "file" || FileSearchProvider.isPathLike(text) || (filter.isEmpty && settings.fileSearchAlways))
        if includeFiles {
            let maxFiles = filter == "file" || FileSearchProvider.isPathLike(text) ? 50 : 4
            for (idx, file) in fileRowsCache.prefix(maxFiles).enumerated() {
                var p = RowPayload()
                p.path = file.path
                p.dir = file.dir
                p.isDir = file.isDir
                var row = SpotlightRow(
                    key: "file:\(file.path)",
                    stableId: "file:\(file.path)",
                    kind: .file,
                    resultType: .file,
                    title: file.name,
                    subtitle: FileSearchProvider.abbreviateHome(file.dir),
                    section: "File",
                    accessory: file.isDir ? "Cartella" : "File",
                    icon: .filePath(file.path),
                    primaryLabel: "Apri",
                    secondaryLabel: "Mostra nel Finder",
                    textMatch: FuzzyEngine.matchWord,
                    tieRank: Double(idx),
                    payload: p
                )
                applyBonuses(&row)
                collected.append(row)
            }
        }

        // 13. Clipboard History
        let includeClip = settings.clipboardSearch && (filter == "clipboard" || (filter.isEmpty && settings.clipboardSearchAlways))
        if includeClip {
            let all = clipboardManager.allEntries()
            let limit = filter == "clipboard" ? 50 : 4
            var added = 0
            for (idx, entry) in all.enumerated() {
                if added >= limit { break }
                let mScore: Double
                if text.isEmpty {
                    mScore = FuzzyEngine.matchWord
                } else {
                    let cand = FuzzyCandidate(title: entry.title, subtitle: entry.sourceApp, keywords: String(entry.text.prefix(500)))
                    guard let m = FuzzyEngine.match(cand, query: text) else { continue }
                    mScore = m.score
                }
                var p = RowPayload(); p.clipboardId = entry.id; p.stringValue = entry.text; p.path = entry.imagePath ?? ""
                let rel = RelativeDateTimeFormatter()
                rel.locale = Locale(identifier: "it_IT")
                rel.unitsStyle = .abbreviated
                let when = rel.localizedString(for: entry.timestamp, relativeTo: Date())
                collected.append(SpotlightRow(
                    key: entry.id,
                    kind: .clipboard,
                    resultType: .clipboard,
                    title: entry.title,
                    subtitle: (entry.sourceApp.isEmpty ? "Appunti" : entry.sourceApp) + " · \(when)",
                    section: "Appunti",
                    accessory: entry.kind == "image" ? "Immagine" : "Testo",
                    icon: .sfSymbol(entry.kind == "image" ? "photo" : "doc.on.clipboard"),
                    primaryLabel: "Copia",
                    secondaryLabel: "Rimuovi",
                    textMatch: mScore,
                    tieRank: Double(idx),
                    payload: p
                ))
                added += 1
            }
        }

        // 14. Web Search Fallback & Suggestions
        if (filter.isEmpty || filter == "web") && !text.isEmpty {
            let engine = WebEngine.lookupEngine(settings.searchEngine)
            var p = RowPayload(); p.url = WebEngine.searchURL(query: text, engineKey: engine.key)
            collected.append(SpotlightRow(
                key: "web.fallback:\(text)",
                kind: .web,
                resultType: .web,
                title: "Cerca \"\(text)\" su \(engine.name)",
                subtitle: "Apri la ricerca web nel browser",
                section: "Web",
                accessory: engine.name,
                icon: .sfSymbol(engine.sfSymbol),
                primaryLabel: "Cerca sul web",
                secondaryLabel: "Copia URL",
                textMatch: FuzzyEngine.matchResidual,
                tieRank: 0,
                payload: p
            ))
            for (idx, sug) in suggestionCache.enumerated() {
                if sug.lowercased() == text.lowercased() { continue }
                var sp = RowPayload(); sp.url = WebEngine.searchURL(query: sug, engineKey: engine.key)
                collected.append(SpotlightRow(
                    key: "web.sug:\(sug)",
                    kind: .web,
                    resultType: .web,
                    title: sug,
                    subtitle: "Suggerimento · \(engine.name)",
                    section: "Web",
                    accessory: "Suggerito",
                    icon: .sfSymbol("magnifyingglass"),
                    primaryLabel: "Cerca",
                    secondaryLabel: "Copia URL",
                    textMatch: FuzzyEngine.matchResidual - 10,
                    tieRank: Double(idx + 1),
                    payload: sp
                ))
            }
        }

        let ranked = RankingEngine.rank(collected, limit: settings.maxResults, query: text)
        setRows(ranked)
    }

    private func makeCommandRow(_ def: SystemCommandDef, score: Double) -> SpotlightRow {
        var p = RowPayload()
        p.stringValue = def.key
        p.url = def.url ?? ""
        p.toggleId = def.toggleId
        let toggleVal = def.toggleId.flatMap { toggleStates[$0] }
        let resType: ResultType = def.kind == .quicklink ? .web : .action
        return SpotlightRow(
            key: "cmd:\(def.key)",
            stableId: "action:\(def.key)",
            kind: def.kind,
            resultType: resType,
            title: def.title,
            subtitle: def.subtitle,
            section: def.kind == .quicklink ? "Link rapidi" : "Comandi",
            accessory: def.toggleId != nil ? (toggleVal == true ? "Attivo" : (toggleVal == false ? "Disattivo" : "Interruttore")) : (def.kind == .quicklink ? "Link" : "Comando"),
            icon: .sfSymbol(def.sfSymbol),
            primaryLabel: def.toggleId != nil ? "Attiva/Disattiva" : (def.kind == .quicklink ? "Apri" : "Esegui"),
            secondaryLabel: def.secondaryLabel.isEmpty ? (def.url != nil ? "Copia URL" : "") : def.secondaryLabel,
            confirm: def.confirm,
            toggleId: def.toggleId,
            toggleState: toggleVal,
            textMatch: score,
            payload: p
        )
    }

    private func setRows(_ next: [SpotlightRow]) {
        rows = next
        if !pinnedKey.isEmpty, let pinnedIdx = next.firstIndex(where: { $0.id == pinnedKey }) {
            selectedIndex = pinnedIdx
        } else {
            selectedIndex = QueryParser.firstSelectableIndex(rows: next, query: query)
        }
        schedulePreview()
    }

    // MARK: - Preview Pane Builder
    private func schedulePreview() {
        previewTask?.cancel()
        guard settings.previewPane, let row = selectedRow else {
            previewContent = .empty
            return
        }

        switch row.kind {
        case .file:
            let path = row.payload.path
            previewContent = .loading("Caricamento anteprima…")
            previewTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 60_000_000)
                guard !Task.isCancelled else { return }
                let content = await Task.detached(priority: .userInitiated) {
                    FileSearchProvider.preview(path: path)
                }.value
                guard !Task.isCancelled else { return }
                self?.previewContent = content
            }

        case .unit, .currency:
            previewContent = .conversions(
                title: row.section,
                primary: row.title,
                subtitle: row.subtitle,
                related: row.payload.relatedTexts
            )

        case .calc:
            previewContent = .conversions(
                title: "Calcolatrice",
                primary: row.title,
                subtitle: row.subtitle,
                related: ["Valore: \(row.payload.stringValue)"]
            )

        case .clipboard:
            if let entry = clipboardManager.allEntries().first(where: { $0.id == row.payload.clipboardId }) {
                let df = DateFormatter()
                df.locale = Locale(identifier: "it_IT")
                df.dateStyle = .medium; df.timeStyle = .short
                let meta = [
                    PreviewMetadataItem(label: "App", value: entry.sourceApp.isEmpty ? "Sconosciuta" : entry.sourceApp),
                    PreviewMetadataItem(label: "Copiato", value: df.string(from: entry.timestamp)),
                    PreviewMetadataItem(label: "Dimensione", value: entry.kind == "image" ? ByteCountFormatter.string(fromByteCount: Int64(entry.charCount), countStyle: .file) : "\(entry.charCount) caratteri")
                ]
                if entry.kind == "image", let imgPath = entry.imagePath {
                    previewContent = .clipboardImage(title: entry.title, metadata: meta, imagePath: imgPath)
                } else {
                    previewContent = .clipboardText(title: "Elemento negli appunti", metadata: meta, text: String(entry.text.prefix(4000)))
                }
            }

        case .tldr:
            if let page = tldrPageCache {
                previewContent = .tldr(
                    command: page.name,
                    description: page.description,
                    examples: page.examples.map { ($0.description, $0.command) },
                    url: page.url
                )
            }

        case .app:
            previewContent = .info(
                title: row.title,
                subtitle: FileSearchProvider.abbreviateHome(row.payload.path),
                badge: "Applicazione",
                metadata: [
                    PreviewMetadataItem(label: "Bundle ID", value: row.payload.bundleId.isEmpty ? "—" : row.payload.bundleId),
                    PreviewMetadataItem(label: "Posizione", value: FileSearchProvider.abbreviateHome(row.payload.path))
                ],
                body: "Premi Invio per avviare o ⇧Invio per mostrare nel Finder."
            )

        case .window:
            previewContent = .info(
                title: row.title,
                subtitle: row.subtitle,
                badge: "Finestra aperta",
                metadata: [
                    PreviewMetadataItem(label: "App", value: row.subtitle),
                    PreviewMetadataItem(label: "PID", value: String(row.payload.pid))
                ],
                body: "Premi Invio per portare in primo piano o ⇧Invio per chiudere la finestra."
            )

        case .top:
            previewContent = .info(
                title: row.title,
                subtitle: "PID \(row.payload.pid)",
                badge: "Processo attivo",
                metadata: [
                    PreviewMetadataItem(label: "PID", value: String(row.payload.pid)),
                    PreviewMetadataItem(label: "Utente", value: row.payload.extra["user"] ?? "—"),
                    PreviewMetadataItem(label: "CPU", value: "\(row.payload.extra["cpu"] ?? "0")%"),
                    PreviewMetadataItem(label: "Memoria", value: "\(row.payload.extra["mem"] ?? "0")%"),
                    PreviewMetadataItem(label: "Comando", value: row.payload.extra["command"] ?? row.payload.stringValue)
                ],
                body: "Premi due volte Invio per terminare il processo (SIGTERM) o ⇧Invio per copiare il comando."
            )

        default:
            var meta: [PreviewMetadataItem] = []
            if !row.accessory.isEmpty { meta.append(PreviewMetadataItem(label: "Tipo", value: row.accessory)) }
            if !row.payload.url.isEmpty { meta.append(PreviewMetadataItem(label: "URL", value: row.payload.url)) }
            if !row.payload.path.isEmpty { meta.append(PreviewMetadataItem(label: "Percorso", value: FileSearchProvider.abbreviateHome(row.payload.path))) }
            if let state = row.toggleState { meta.append(PreviewMetadataItem(label: "Stato", value: state ? "Attivo" : "Disattivo")) }
            previewContent = .info(
                title: row.title,
                subtitle: row.subtitle,
                badge: row.section,
                metadata: meta,
                body: row.confirm ? "Azione distruttiva — richiede due pressioni di Invio." : nil
            )
        }
    }
}
