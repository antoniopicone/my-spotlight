import SwiftUI
import AppKit
import SpotlightCore

enum SettingsTab: String, CaseIterable {
    case general = "Generali"
    case search = "Ricerca"
    case appearance = "Aspetto"
    case ai = "AI"
}

private final class SettingsLocalState: ObservableObject {
    @Published var activeTab: SettingsTab = .general
    @Published var resetArmed: Bool = false
    @Published var recordingShortcut: Bool = false
    @Published var currencyText: String = ""
    @Published var weatherLocationText: String = ""
    var keyMonitor: Any? = nil
}

struct SettingsView: View {
    @ObservedObject var vm: SpotlightViewModel
    @StateObject private var local = SettingsLocalState()

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(SpotlightTheme.accentFill)
                    Image(systemName: "gearshape.fill")
                        .foregroundColor(SpotlightTheme.accent)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Impostazioni di Spotlight")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(SpotlightTheme.foreground)
                    Text(vm.settingsError.isEmpty ? "Le modifiche vengono salvate automaticamente." : vm.settingsError)
                        .font(.system(size: 11.5))
                        .foregroundColor(vm.settingsError.isEmpty ? SpotlightTheme.secondary : SpotlightTheme.urgent)
                }
                Spacer()
                Button("Apri JSON") { vm.openSettingsFile() }
                    .buttonStyle(PillButtonStyle())
            }
            .padding(18)

            // Tab pills
            HStack(spacing: 8) {
                ForEach(SettingsTab.allCases, id: \.self) { tab in
                    Button(tab.rawValue) { local.activeTab = tab }
                        .buttonStyle(PillButtonStyle(selected: local.activeTab == tab))
                }
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 12)

            Divider().background(SpotlightTheme.divider)

            // Tab body
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    switch local.activeTab {
                    case .general: generalTab
                    case .search: searchTab
                    case .appearance: appearanceTab
                    case .ai: aiTab
                    }
                }
                .padding(18)
            }

            Divider().background(SpotlightTheme.divider)

            // Footer
            HStack {
                Text("Esc chiude")
                    .font(.system(size: 11.5))
                    .foregroundColor(SpotlightTheme.tertiary)
                Spacer()
                Button("Fine") {
                    stopRecording()
                    vm.activeSurface = .launcher
                }
                .buttonStyle(PillButtonStyle(selected: true))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .onAppear {
            local.currencyText = vm.settings.defaultCurrency
            local.weatherLocationText = vm.settings.artifactSettings.weather.defaultLocation
        }
        .onDisappear { stopRecording() }
    }

    // MARK: - Generali
    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("SCORCIATOIA")
            settingCard {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Apri Spotlight")
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                        Text("Scorciatoia globale di macOS per aprire o chiudere Spotlight ovunque.")
                            .font(.system(size: 11.5)).foregroundColor(SpotlightTheme.secondary)
                    }
                    Spacer()
                    if local.recordingShortcut {
                        Text("Premi i tasti…")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(SpotlightTheme.accent)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 6).stroke(SpotlightTheme.accent, lineWidth: 1))
                        Button("Annulla") { stopRecording() }.buttonStyle(PillButtonStyle())
                    } else {
                        KeycapBadge(vm.settings.hotkey.display)
                        Button("Registra") { startRecording() }.buttonStyle(PillButtonStyle())
                    }
                }
                HStack(spacing: 8) {
                    Text("Predefiniti:").font(.system(size: 11)).foregroundColor(SpotlightTheme.tertiary)
                    Button("⌥ Spazio") { vm.updateSettings { $0.hotkey = .defaultOptionSpace } }.buttonStyle(PillButtonStyle())
                    Button("⌃ Spazio") { vm.updateSettings { $0.hotkey = .controlSpace } }.buttonStyle(PillButtonStyle())
                    Button("⌘ ⇧ Spazio") { vm.updateSettings { $0.hotkey = .commandShiftSpace } }.buttonStyle(PillButtonStyle())
                }
            }

            sectionHeader("MANUTENZIONE")
            settingCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Configurazione e dati locali")
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                    Text("Riavvia il tour iniziale, apri la cartella dei dati locali o azzera l'apprendimento delle ricerche.")
                        .font(.system(size: 11.5)).foregroundColor(SpotlightTheme.secondary)
                    HStack(spacing: 8) {
                        Button("Avvia tour iniziale") { vm.activeSurface = .tour }.buttonStyle(PillButtonStyle())
                        Button("Cartella dati") { vm.openDataFolder() }.buttonStyle(PillButtonStyle())
                        Button(local.resetArmed ? "Premi di nuovo per azzerare" : "Azzera dati apprendimento") {
                            if !local.resetArmed { local.resetArmed = true; return }
                            local.resetArmed = false
                            vm.resetLearningData()
                        }.buttonStyle(PillButtonStyle(selected: local.resetArmed))
                    }
                }
            }
        }
    }

    // MARK: - Ricerca
    private var searchTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("FONTI")
            toggleCard(
                title: "File e cartelle",
                description: "Cerca file nella tua cartella Inizio tramite l'indice Spotlight di macOS.",
                isOn: Binding(get: { vm.settings.fileSearch }, set: { v in vm.updateSettings { $0.fileSearch = v } })
            )
            if vm.settings.fileSearch {
                toggleCard(
                    title: "Includi file in ogni ricerca",
                    description: "Se disattivato, i file appaiono solo dopo aver digitato f, f: o un percorso come ~/.",
                    isOn: Binding(get: { vm.settings.fileSearchAlways }, set: { v in vm.updateSettings { $0.fileSearchAlways = v } })
                )
            }

            toggleCard(
                title: "Cronologia appunti",
                description: "Conserva fino a 200 elementi di testo e immagini in locale (esclude i gestori password).",
                isOn: Binding(get: { vm.settings.clipboardSearch }, set: { v in vm.updateSettings { $0.clipboardSearch = v } })
            )
            if vm.settings.clipboardSearch {
                toggleCard(
                    title: "Includi appunti in ogni ricerca",
                    description: "Se disattivato, gli appunti appaiono solo dopo cb, cb:, clip o appunti.",
                    isOn: Binding(get: { vm.settings.clipboardSearchAlways }, set: { v in vm.updateSettings { $0.clipboardSearchAlways = v } })
                )
            }

            toggleCard(
                title: "Apprendi dalle tue scelte",
                description: "I risultati scelti più spesso salgono in cima nel tempo. Resta tutto sul tuo Mac.",
                isOn: Binding(get: { vm.settings.learningEnabled }, set: { v in vm.updateSettings { $0.learningEnabled = v } })
            )

            sectionHeader("WEB E VALUTE")
            settingCard {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Motore di ricerca web").font(.system(size: 13, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                        Text("Motore predefinito per la ricerca web e i suggerimenti automatici.").font(.system(size: 11.5)).foregroundColor(SpotlightTheme.secondary)
                    }
                    Spacer()
                    Picker("", selection: Binding(get: { vm.settings.searchEngine }, set: { v in vm.updateSettings { $0.searchEngine = v } })) {
                        ForEach(WebEngine.engineOptions, id: \.value) { opt in
                            Text(opt.label).tag(opt.value)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }
            }

            toggleCard(
                title: "Suggerimenti di ricerca",
                description: "Completa la ricerca mentre digiti (opzionale; invia la query a Google o Kagi).",
                isOn: Binding(get: { vm.settings.webSuggestions }, set: { v in vm.updateSettings { $0.webSuggestions = v } })
            )

            toggleCard(
                title: "Tassi di cambio live",
                description: "Scarica i tassi di cambio giornalieri da Frankfurter per le conversioni di valuta.",
                isOn: Binding(get: { vm.settings.currencyRates }, set: { v in vm.updateSettings { $0.currencyRates = v } })
            )

            settingCard {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Valuta predefinita").font(.system(size: 13, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                        Text("Codice ISO a 3 lettere (es. EUR, USD) per ricerche rapide come '$50'.").font(.system(size: 11.5)).foregroundColor(SpotlightTheme.secondary)
                    }
                    Spacer()
                    TextField("EUR", text: $local.currencyText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                        .onSubmit {
                            let code = local.currencyText.trimmingCharacters(in: .whitespaces).uppercased()
                            if code.isEmpty || CurrencyEngine.codes.contains(code) {
                                vm.updateSettings { $0.defaultCurrency = code }
                            } else {
                                local.currencyText = vm.settings.defaultCurrency
                            }
                        }
                }
            }

            sectionHeader("LIMITI")
            stepperCard(title: "Risultati mostrati", description: "Numero massimo di righe visualizzate nell'elenco.", value: vm.settings.maxResults, range: 8...50, step: 2) { v in
                vm.updateSettings { $0.maxResults = v }
            }
            stepperCard(title: "Applicazioni mostrate", description: "Numero massimo di app corrispondenti per ricerca.", value: vm.settings.maxApps, range: 3...24, step: 1) { v in
                vm.updateSettings { $0.maxApps = v }
            }
        }
    }

    // MARK: - Aspetto
    private var appearanceTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("LAYOUT")
            stepperCard(title: "Posizione verticale (%)", description: "0% in alto, 35% predefinito, 100% in basso.", value: vm.settings.verticalPosition, range: 0...100, step: 5) { v in
                vm.updateSettings { $0.verticalPosition = v }
            }
            stepperCard(title: "Posizione orizzontale (%)", description: "0% a sinistra, 50% al centro, 100% a destra.", value: vm.settings.horizontalPosition, range: 0...100, step: 5) { v in
                vm.updateSettings { $0.horizontalPosition = v }
            }
            toggleCard(
                title: "Pannello anteprima",
                description: "Mostra dettagli, conversioni, anteprime file e navigazione cartelle accanto ai risultati.",
                isOn: Binding(get: { vm.settings.previewPane }, set: { v in vm.updateSettings { $0.previewPane = v } })
            )
            toggleCard(
                title: "Riduci movimento",
                description: "Disattiva le animazioni durante apertura e navigazione.",
                isOn: Binding(get: { vm.settings.reduceMotion }, set: { v in vm.updateSettings { $0.reduceMotion = v } })
            )
        }
    }

    // MARK: - AI
    private var aiTab: some View {
        let installed = AIService.shared.availableProviders()
        return VStack(alignment: .leading, spacing: 12) {
            sectionHeader("CHIEDI ALL'AI")
            toggleCard(
                title: "Abilita Chiedi all'AI (ai:)",
                description: installed.isEmpty
                    ? "Richiede la CLI di Claude o Codex installata e autenticata nel PATH."
                    : "CLI rilevate: \(installed.joined(separator: ", ")).",
                isOn: Binding(get: { vm.settings.aiEnabled }, set: { v in vm.updateSettings { $0.aiEnabled = v } })
            )

            settingCard {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Provider AI").font(.system(size: 13, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                        Text("Scegli tra Claude CLI e Codex CLI.").font(.system(size: 11.5)).foregroundColor(SpotlightTheme.secondary)
                    }
                    Spacer()
                    Picker("", selection: Binding(get: { vm.settings.aiProvider }, set: { v in vm.updateSettings { $0.aiProvider = v } })) {
                        Text("Claude CLI").tag("claude")
                        Text("Codex CLI").tag("codex")
                    }
                    .labelsHidden()
                    .frame(width: 140)
                }
            }

            toggleCard(
                title: "Ricerca web AI",
                description: "Consenti alla CLI AI di cercare sul web per dati aggiornati e meteo live.",
                isOn: Binding(get: { vm.settings.aiWebSearch }, set: { v in vm.updateSettings { $0.aiWebSearch = v } })
            )

            sectionHeader("SCHEDE VISIVE")
            settingCard {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Località meteo predefinita").font(.system(size: 13, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                        Text("Inviata solo per domande meteo senza città esplicita.").font(.system(size: 11.5)).foregroundColor(SpotlightTheme.secondary)
                    }
                    Spacer()
                    TextField("es. Milano, IT", text: $local.weatherLocationText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 160)
                        .onSubmit {
                            vm.updateSettings { $0.artifactSettings.weather.defaultLocation = local.weatherLocationText }
                        }
                }
            }
        }
    }

    // MARK: - Helpers
    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .bold))
            .foregroundColor(SpotlightTheme.tertiary)
            .padding(.top, 4)
    }

    private func settingCard<C: View>(@ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            content()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(SpotlightTheme.cardFill)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(SpotlightTheme.cardBorder, lineWidth: 1))
        )
    }

    private func toggleCard(title: String, description: String, isOn: Binding<Bool>) -> some View {
        settingCard {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                    Text(description).font(.system(size: 11.5)).foregroundColor(SpotlightTheme.secondary)
                }
                Spacer()
                Toggle("", isOn: isOn).labelsHidden().toggleStyle(.switch)
            }
        }
    }

    private func stepperCard(title: String, description: String, value: Int, range: ClosedRange<Int>, step: Int, onChange: @escaping (Int) -> Void) -> some View {
        settingCard {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                    Text(description).font(.system(size: 11.5)).foregroundColor(SpotlightTheme.secondary)
                }
                Spacer()
                HStack(spacing: 8) {
                    Button("−") { onChange(max(range.lowerBound, value - step)) }.buttonStyle(PillButtonStyle())
                    Text("\(value)").font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundColor(SpotlightTheme.foreground).frame(minWidth: 32)
                    Button("+") { onChange(min(range.upperBound, value + step)) }.buttonStyle(PillButtonStyle())
                }
            }
        }
    }

    private func startRecording() {
        stopRecording()
        local.recordingShortcut = true
        local.keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { // Esc annulla
                stopRecording()
                return nil
            }
            let mods = GlobalHotkeyManager.carbonModifiers(from: event.modifierFlags)
            guard mods != 0 else { return nil }
            let code = UInt32(event.keyCode)
            let display = GlobalHotkeyManager.displayString(keyCode: code, modifiers: mods)
            vm.updateSettings { $0.hotkey = HotkeyConfig(keyCode: code, modifiers: mods, display: display) }
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        local.recordingShortcut = false
        if let m = local.keyMonitor {
            NSEvent.removeMonitor(m)
            local.keyMonitor = nil
        }
    }
}
