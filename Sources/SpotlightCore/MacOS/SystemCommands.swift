import Foundation
import AppKit
import CoreAudio
import CoreWLAN
import IOBluetooth

public struct SystemCommandDef: Identifiable, Sendable {
    public var id: String { key }
    public let key: String
    public let title: String
    public let subtitle: String
    public let sfSymbol: String
    public let kind: RowKind
    public let keywords: String
    public let confirm: Bool
    public let toggleId: String?
    public let url: String?
    public let secondaryLabel: String

    public init(
        key: String,
        title: String,
        subtitle: String,
        sfSymbol: String,
        kind: RowKind = .action,
        keywords: String,
        confirm: Bool = false,
        toggleId: String? = nil,
        url: String? = nil,
        secondaryLabel: String = ""
    ) {
        self.key = key
        self.title = title
        self.subtitle = subtitle
        self.sfSymbol = sfSymbol
        self.kind = kind
        self.keywords = keywords
        self.confirm = confirm
        self.toggleId = toggleId
        self.url = url
        self.secondaryLabel = secondaryLabel
    }
}

/// Curated macOS command catalogue, live system toggles, and Quicklinks.
public final class SystemCommands: @unchecked Sendable {
    public static let shared = SystemCommands()

    private var caffeinateProcess: Process?
    private let lock = NSLock()

    public static let commands: [SystemCommandDef] = [
        // Spotlight
        SystemCommandDef(key: "spotlight.settings", title: "Impostazioni di Spotlight", subtitle: "Scorciatoia, fonti di ricerca, aspetto e AI", sfSymbol: "gearshape", kind: .spotlightSettings, keywords: "spotlight impostazioni preferenze settings config meteo posizione", secondaryLabel: "Apri settings.json"),
        SystemCommandDef(key: "spotlight.data", title: "Apri cartella dati di Spotlight", subtitle: "Apri impostazioni locali e dati di apprendimento", sfSymbol: "folder", kind: .spotlightData, keywords: "spotlight cartella dati folder directory usage learning"),
        SystemCommandDef(key: "spotlight.tour", title: "Avvia tour iniziale", subtitle: "Scorciatoia, fonti di ricerca e guida rapida", sfSymbol: "sparkles", kind: .spotlightTour, keywords: "spotlight tour benvenuto onboarding guida aiuto setup"),

        // Cattura schermo
        SystemCommandDef(key: "cap.region", title: "Cattura area schermo", subtitle: "Seleziona una porzione negli appunti", sfSymbol: "camera.viewfinder", keywords: "screenshot schermata cattura area porzione snip grab region"),
        SystemCommandDef(key: "cap.window", title: "Cattura finestra", subtitle: "Cattura una finestra in modo interattivo", sfSymbol: "macwindow", keywords: "screenshot schermata finestra cattura window"),
        SystemCommandDef(key: "cap.full", title: "Cattura tutto lo schermo", subtitle: "Salva l'intero schermo sulla Scrivania", sfSymbol: "rectangle.dashed", keywords: "screenshot schermata schermo intero fullscreen display"),
        SystemCommandDef(key: "cap.rec", title: "Registrazione schermo / Strumento cattura", subtitle: "Apri la barra di cattura di macOS", sfSymbol: "record.circle", keywords: "registra registrazione video schermo screencast record"),

        // Aspetto e schermo
        SystemCommandDef(key: "app.darkmode", title: "Attiva/Disattiva modalità scura", subtitle: "Alterna aspetto chiaro e scuro su macOS", sfSymbol: "moon.fill", keywords: "modalita scura chiara tema dark mode light theme appearance", toggleId: "darkmode"),
        SystemCommandDef(key: "app.wallpaper", title: "Cambia sfondo", subtitle: "Apri le impostazioni dello sfondo", sfSymbol: "photo.on.rectangle", keywords: "sfondo wallpaper immagine scrivania desktop background"),
        SystemCommandDef(key: "app.display", title: "Schermo e Night Shift", subtitle: "Apri le impostazioni Schermi e Night Shift", sfSymbol: "sun.max", keywords: "night light nightshift luce notturna caldo schermo luminosita display"),
        SystemCommandDef(key: "app.dock", title: "Nascondi automaticamente il Dock", subtitle: "Mostra o nascondi il Dock automaticamente", sfSymbol: "dock.rectangle", keywords: "dock nascondi barra autohide hide show", toggleId: "dockautohide"),
        SystemCommandDef(key: "app.hiddenfiles", title: "Mostra file nascosti nel Finder", subtitle: "Mostra o nascondi i file con punto nel Finder", sfSymbol: "eye", keywords: "file nascosti dotfiles finder mostra nascondi hidden", toggleId: "hiddenfiles"),

        // Dispositivi e audio
        SystemCommandDef(key: "dev.wifi", title: "Attiva/Disattiva Wi-Fi", subtitle: "Accendi o spegni il Wi-Fi", sfSymbol: "wifi", keywords: "wifi wlan rete wireless internet radio", toggleId: "wifi"),
        SystemCommandDef(key: "dev.bt", title: "Attiva/Disattiva Bluetooth", subtitle: "Accendi o spegni il Bluetooth", sfSymbol: "wave.3.right", keywords: "bluetooth radio wireless dispositivi abbina", toggleId: "bluetooth"),
        SystemCommandDef(key: "dev.speaker", title: "Disattiva/Riattiva audio uscita", subtitle: "Silenzia o riattiva l'audio di sistema", sfSymbol: "speaker.slash", keywords: "audio altoparlante volume muto silenzia speaker mute output", toggleId: "speaker"),
        SystemCommandDef(key: "dev.mic", title: "Disattiva/Riattiva microfono", subtitle: "Silenzia o riattiva l'ingresso predefinito", sfSymbol: "mic.slash", keywords: "microfono mic audio ingresso muto silenzia input mute", toggleId: "mic"),
        SystemCommandDef(key: "dev.awake", title: "Mantieni Mac sveglio", subtitle: "Impedisci lo stop di schermo e sistema", sfSymbol: "cup.and.saucer", keywords: "sveglio caffeina stop sospensione awake caffeine idle sleep", toggleId: "awake"),
        SystemCommandDef(key: "dev.dnd", title: "Full immersion / Non disturbare", subtitle: "Apri impostazioni Full immersion", sfSymbol: "moon.circle", keywords: "non disturbare dnd full immersion focus notifiche silenzia"),

        // Utilità e posizioni
        SystemCommandDef(key: "util.emoji", title: "Selettore Emoji e simboli", subtitle: "Apri il visore caratteri di macOS", sfSymbol: "face.smiling", keywords: "emoji emoticon faccine simboli caratteri picker"),
        SystemCommandDef(key: "util.trash", title: "Svuota il Cestino", subtitle: "Elimina definitivamente gli elementi nel Cestino", sfSymbol: "trash", keywords: "svuota cestino elimina pulisci empty trash bin", confirm: true),
        SystemCommandDef(key: "util.downloads", title: "Apri Download", subtitle: "~/Downloads nel Finder", sfSymbol: "arrow.down.circle", keywords: "download scaricati cartella finder"),
        SystemCommandDef(key: "util.terminal", title: "Apri Terminale", subtitle: "Avvia Terminale.app", sfSymbol: "terminal", keywords: "terminale terminal shell console bash zsh"),
        SystemCommandDef(key: "util.activity", title: "Monitoraggio Attività", subtitle: "CPU, memoria, disco e processi", sfSymbol: "waveform.path.ecg", keywords: "monitoraggio attivita activity monitor cpu memoria processi"),
        SystemCommandDef(key: "util.sysprefs", title: "Impostazioni di Sistema", subtitle: "Apri Impostazioni di Sistema di macOS", sfSymbol: "slider.horizontal.3", keywords: "impostazioni sistema preferenze macos system settings"),
        SystemCommandDef(key: "util.screensaver", title: "Avvia Salvaschermo", subtitle: "Attiva subito il salvaschermo", sfSymbol: "sparkles.tv", keywords: "salvaschermo screensaver inattivo"),

        // Sessione
        SystemCommandDef(key: "ses.lock", title: "Blocca schermo", subtitle: "Blocca subito lo schermo", sfSymbol: "lock.fill", keywords: "blocca schermo lock screen sicurezza"),
        SystemCommandDef(key: "ses.sleep", title: "Metti in stop", subtitle: "Metti il Mac in stato di stop", sfSymbol: "powersleep", keywords: "stop sospendi sleep standby"),
        SystemCommandDef(key: "ses.logout", title: "Esci dalla sessione", subtitle: "Termina la sessione macOS corrente", sfSymbol: "rectangle.portrait.and.arrow.right", keywords: "esci disconnetti logout log out sign out sessione", confirm: true),
        SystemCommandDef(key: "ses.reboot", title: "Riavvia", subtitle: "Riavvia questo Mac", sfSymbol: "arrow.clockwise", keywords: "riavvia riavvio reboot restart", confirm: true),
        SystemCommandDef(key: "ses.off", title: "Spegni", subtitle: "Spegni questo Mac", sfSymbol: "power", keywords: "spegni spegnimento shutdown power off", confirm: true)
    ]

    public static let quicklinks: [SystemCommandDef] = [
        SystemCommandDef(key: "ql.github", title: "GitHub", subtitle: "github.com", sfSymbol: "chevron.left.forwardslash.chevron.right", kind: .quicklink, keywords: "github git repo codice", url: "https://github.com/"),
        SystemCommandDef(key: "ql.mail", title: "Gmail", subtitle: "mail.google.com", sfSymbol: "envelope", kind: .quicklink, keywords: "posta email mail gmail", url: "https://mail.google.com/"),
        SystemCommandDef(key: "ql.cal", title: "Google Calendar", subtitle: "calendar.google.com", sfSymbol: "calendar", kind: .quicklink, keywords: "calendario google eventi agenda", url: "https://calendar.google.com/"),
        SystemCommandDef(key: "ql.apple", title: "Documentazione Apple Developer", subtitle: "developer.apple.com", sfSymbol: "hammer", kind: .quicklink, keywords: "apple swift macos documentazione docs", url: "https://developer.apple.com/documentation/")
    ]

    public func probeToggleStates() -> [String: Bool] {
        var states: [String: Bool] = [:]

        // Dark mode
        let style = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleInterfaceStyle"] as? String
        states["darkmode"] = (style?.lowercased() == "dark")

        // Dock autohide
        if let dock = UserDefaults.standard.persistentDomain(forName: "com.apple.dock"),
           let autoHide = dock["autohide"] as? Bool {
            states["dockautohide"] = autoHide
        }

        // Hidden files in Finder
        if let finder = UserDefaults.standard.persistentDomain(forName: "com.apple.finder"),
           let showAll = finder["AppleShowAllFiles"] as? Bool {
            states["hiddenfiles"] = showAll
        }

        // Wi-Fi power
        if let iface = CWWiFiClient.shared().interface() {
            states["wifi"] = iface.powerOn()
        }

        // Bluetooth power
        if let bt = IOBluetoothHostController.default() {
            states["bluetooth"] = (bt.powerState == kBluetoothHCIPowerStateON)
        }

        // Stay awake (caffeinate)
        lock.lock()
        states["awake"] = (caffeinateProcess?.isRunning == true)
        lock.unlock()

        // Audio mute states (inverted: true = unmuted/active like Omarchy speaker/mic switches)
        if let muted = SystemAudioHelper.isDefaultDeviceMuted(isInput: false) {
            states["speaker"] = !muted
        }
        if let micMuted = SystemAudioHelper.isDefaultDeviceMuted(isInput: true) {
            states["mic"] = !micMuted
        }

        return states
    }

    /// Executes a built-in command key. Returns true if it is an in-place toggle (keep launcher open or refresh state).
    @discardableResult
    public func execute(key: String) -> Bool {
        switch key {
        case "app.darkmode":
            runAppleScript(#"tell application "System Events" to tell appearance preferences to set dark mode to not dark mode"#)
            return true

        case "app.dock":
            runAppleScript(#"tell application "System Events" to tell dock preferences to set autohide to not autohide"#)
            return true

        case "app.hiddenfiles":
            let current = (UserDefaults.standard.persistentDomain(forName: "com.apple.finder")?["AppleShowAllFiles"] as? Bool) ?? false
            _ = ProcessRunner.run(executable: "/usr/bin/defaults", arguments: ["write", "com.apple.finder", "AppleShowAllFiles", "-bool", current ? "false" : "true"])
            _ = ProcessRunner.run(executable: "/usr/bin/killall", arguments: ["Finder"])
            return true

        case "dev.wifi":
            if let iface = CWWiFiClient.shared().interface() {
                try? iface.setPower(!iface.powerOn())
            }
            return true

        case "dev.bt":
            if let bt = IOBluetoothHostController.default() {
                let target = bt.powerState == kBluetoothHCIPowerStateON ? "0" : "1"
                if let blueutil = ProcessRunner.resolveExecutable("blueutil") {
                    _ = ProcessRunner.run(executable: blueutil, arguments: ["--power", target])
                } else {
                    openSystemSettings("com.apple.BluetoothSettings")
                }
            }
            return true

        case "dev.speaker":
            if let muted = SystemAudioHelper.isDefaultDeviceMuted(isInput: false) {
                SystemAudioHelper.setDefaultDeviceMuted(!muted, isInput: false)
            } else {
                runAppleScript("set volume output muted (not (output muted of (get volume settings)))")
            }
            return true

        case "dev.mic":
            if let muted = SystemAudioHelper.isDefaultDeviceMuted(isInput: true) {
                SystemAudioHelper.setDefaultDeviceMuted(!muted, isInput: true)
            } else {
                runAppleScript("set volume input volume (if (input volume of (get volume settings)) > 0 then 0 else 80)")
            }
            return true

        case "dev.awake":
            lock.lock()
            if let p = caffeinateProcess, p.isRunning {
                p.terminate()
                caffeinateProcess = nil
            } else {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
                p.arguments = ["-di"]
                try? p.run()
                caffeinateProcess = p
            }
            lock.unlock()
            return true

        case "cap.region":
            launchDetached("/usr/sbin/screencapture", arguments: ["-i", "-c"])
        case "cap.window":
            launchDetached("/usr/sbin/screencapture", arguments: ["-i", "-W", "-c"])
        case "cap.full":
            let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd-HHmmss"
            let path = "\(NSHomeDirectory())/Desktop/Screenshot-\(df.string(from: Date())).png"
            launchDetached("/usr/sbin/screencapture", arguments: [path])
        case "cap.rec":
            launchDetached("/usr/sbin/screencapture", arguments: ["-i", "-U"])

        case "app.wallpaper":
            openSystemSettings("com.apple.Wallpaper-Settings.extension")
        case "app.display":
            openSystemSettings("com.apple.Displays-Settings.extension")
        case "dev.dnd":
            openSystemSettings("com.apple.Focus-Settings.extension")

        case "util.emoji":
            DispatchQueue.main.async { NSApp.orderFrontCharacterPalette(nil) }
        case "util.trash":
            runAppleScript(#"tell application "Finder" to empty trash"#)
        case "util.downloads":
            NSWorkspace.shared.open(URL(fileURLWithPath: "\(NSHomeDirectory())/Downloads"))
        case "util.terminal":
            AppDiscovery.launch(path: "/System/Applications/Utilities/Terminal.app")
        case "util.activity":
            AppDiscovery.launch(path: "/System/Applications/Utilities/Activity Monitor.app")
        case "util.sysprefs":
            AppDiscovery.launch(path: "/System/Applications/System Settings.app")
        case "util.screensaver":
            launchDetached("/usr/bin/open", arguments: ["-a", "ScreenSaverEngine"])

        case "ses.lock":
            launchDetached("/usr/bin/pmset", arguments: ["displaysleepnow"])
        case "ses.sleep":
            launchDetached("/usr/bin/pmset", arguments: ["sleepnow"])
        case "ses.logout":
            runAppleScript(#"tell application "System Events" to log out"#)
        case "ses.reboot":
            runAppleScript(#"tell application "System Events" to restart"#)
        case "ses.off":
            runAppleScript(#"tell application "System Events" to shut down"#)
        default:
            break
        }
        return false
    }

    private func openSystemSettings(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }

    private func runAppleScript(_ script: String) {
        DispatchQueue.global(qos: .userInitiated).async {
            _ = ProcessRunner.run(executable: "/usr/bin/osascript", arguments: ["-e", script], timeout: 3.0)
        }
    }

    private func launchDetached(_ path: String, arguments: [String]) {
        DispatchQueue.global(qos: .userInitiated).async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: path)
            p.arguments = arguments
            try? p.run()
        }
    }
}

/// CoreAudio helper for querying and switching default macOS audio output/input devices and mute state.
public enum SystemAudioHelper {
    public struct AudioDeviceItem: Sendable {
        public let deviceID: AudioDeviceID
        public let uid: String
        public let name: String
        public let isOutput: Bool
        public let isDefault: Bool
        public let muted: Bool
    }

    public static func defaultDeviceID(isInput: Bool) -> AudioDeviceID? {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: isInput ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID)
        return status == noErr && deviceID != 0 ? deviceID : nil
    }

    public static func setDefaultDevice(_ deviceID: AudioDeviceID, isInput: Bool) {
        var dev = deviceID
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: isInput ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, size, &dev)
    }

    public static func isDefaultDeviceMuted(isInput: Bool) -> Bool? {
        guard let devID = defaultDeviceID(isInput: isInput) else { return nil }
        return isDeviceMuted(devID, isInput: isInput)
    }

    public static func isDeviceMuted(_ deviceID: AudioDeviceID, isInput: Bool) -> Bool? {
        var muted: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: isInput ? kAudioDevicePropertyScopeInput : kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(deviceID, &addr) else { return nil }
        let status = AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, &muted)
        return status == noErr ? (muted != 0) : nil
    }

    public static func setDefaultDeviceMuted(_ mute: Bool, isInput: Bool) {
        guard let devID = defaultDeviceID(isInput: isInput) else { return }
        var val: UInt32 = mute ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: isInput ? kAudioDevicePropertyScopeInput : kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(devID, &addr) {
            AudioObjectSetPropertyData(devID, &addr, 0, nil, size, &val)
        }
    }

    public static func listDevices() -> [AudioDeviceItem] {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &dataSize) == noErr,
              dataSize > 0 else { return [] }
        let count = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var ids = Array(repeating: AudioDeviceID(0), count: count)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &dataSize, &ids) == noErr else { return [] }

        let defOut = defaultDeviceID(isInput: false)
        let defIn = defaultDeviceID(isInput: true)
        var out: [AudioDeviceItem] = []

        for id in ids {
            let name = stringProperty(id, selector: kAudioDevicePropertyDeviceNameCFString) ?? "Audio Device"
            let uid = stringProperty(id, selector: kAudioDevicePropertyDeviceUID) ?? String(id)
            if hasChannels(id, scope: kAudioDevicePropertyScopeOutput) {
                out.append(AudioDeviceItem(
                    deviceID: id, uid: uid, name: name, isOutput: true,
                    isDefault: id == defOut, muted: isDeviceMuted(id, isInput: false) ?? false
                ))
            }
            if hasChannels(id, scope: kAudioDevicePropertyScopeInput) {
                out.append(AudioDeviceItem(
                    deviceID: id, uid: uid, name: name, isOutput: false,
                    isDefault: id == defIn, muted: isDeviceMuted(id, isInput: true) ?? false
                ))
            }
        }
        return out
    }

    private static func stringProperty(_ id: AudioDeviceID, selector: AudioObjectPropertySelector) -> String? {
        var cfStr: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        let status = AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &cfStr)
        guard status == noErr, let str = cfStr?.takeRetainedValue() else { return nil }
        return str as String
    }

    private static func hasChannels(_ id: AudioDeviceID, scope: AudioObjectPropertyScope) -> Bool {
        var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration, mScope: scope, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &addr, 0, nil, &size) == noErr, size > 0 else { return false }
        let buf = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { buf.deallocate() }
        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, buf) == noErr else { return false }
        let abl = UnsafeMutableAudioBufferListPointer(buf.assumingMemoryBound(to: AudioBufferList.self))
        return abl.reduce(0) { $0 + Int($1.mNumberChannels) } > 0
    }
}
