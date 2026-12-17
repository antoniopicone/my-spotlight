import SwiftUI
import SpotlightCore

struct SetupTourView: View {
    @ObservedObject var vm: SpotlightViewModel
    @StateObject private var step = LocalBox(0)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(SpotlightTheme.accentFill)
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(SpotlightTheme.accent)
                }
                .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Benvenuto in Spotlight per macOS")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(SpotlightTheme.foreground)
                    Text("Launcher rapido e locale — passaggio \(step.value + 1) di 3")
                        .font(.system(size: 12))
                        .foregroundColor(SpotlightTheme.secondary)
                }
                Spacer()
            }

            Divider().background(SpotlightTheme.divider)

            if step.value == 0 {
                VStack(alignment: .leading, spacing: 12) {
                    Text("1. Scegli la scorciatoia globale")
                        .font(.system(size: 14, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                    Text("Spotlight rimane nella barra dei menu e si apre istantaneamente da qualsiasi Scrivania o app a schermo intero.")
                        .font(.system(size: 12.5)).foregroundColor(SpotlightTheme.secondary)
                    HStack(spacing: 10) {
                        presetCard(.defaultOptionSpace, subtitle: "Consigliata · evita conflitti con ⌘ Spazio")
                        presetCard(.controlSpace, subtitle: "Alternativa classica")
                        presetCard(.commandShiftSpace, subtitle: "Combinazione a due tasti")
                    }
                }
            } else if step.value == 1 {
                VStack(alignment: .leading, spacing: 12) {
                    Text("2. Fonti di ricerca locali")
                        .font(.system(size: 14, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                    Text("Tutte le ricerche ordinarie e l'apprendimento delle preferenze restano esclusivamente sul tuo Mac.")
                        .font(.system(size: 12.5)).foregroundColor(SpotlightTheme.secondary)
                    tourToggle("File e cartelle (indice Spotlight di macOS)", isOn: Binding(get: { vm.settings.fileSearch }, set: { v in vm.updateSettings { $0.fileSearch = v } }))
                    tourToggle("Cronologia appunti (fino a 200 elementi)", isOn: Binding(get: { vm.settings.clipboardSearch }, set: { v in vm.updateSettings { $0.clipboardSearch = v } }))
                    tourToggle("Tassi di cambio live (Frankfurter)", isOn: Binding(get: { vm.settings.currencyRates }, set: { v in vm.updateSettings { $0.currencyRates = v } }))
                    tourToggle("Pannello anteprima accanto ai risultati", isOn: Binding(get: { vm.settings.previewPane }, set: { v in vm.updateSettings { $0.previewPane = v } }))
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("3. Cose da provare subito")
                        .font(.system(size: 14, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                    tryRow("12*7+3  o  100 USD in EUR", "Calcola o converti valute e unità")
                    tryRow("f fattura  o  cb ssh", "Cerca file locali o cronologia appunti")
                    tryRow("ports:  ssh:  docker:  audio:", "Esplora viste di sistema live")
                    tryRow("modalità scura  o  wifi", "Attiva/disattiva impostazioni macOS sul posto")
                    tryRow("ricordami tra 20m di controllare il forno", "Crea un promemoria nativo su macOS")
                    tryRow("gh swift  o  tr ciao in inglese", "Cerca su GitHub, DeepL, YouTube e altri")
                }
            }

            Spacer()
            Divider().background(SpotlightTheme.divider)

            HStack {
                if step.value > 0 {
                    Button("Indietro") { step.value -= 1 }.buttonStyle(PillButtonStyle())
                }
                Spacer()
                if step.value < 2 {
                    Button("Continua") { step.value += 1 }.buttonStyle(PillButtonStyle(selected: true))
                } else {
                    Button("Inizia a usare Spotlight") {
                        vm.updateSettings { $0.tourCompleted = true }
                        vm.activeSurface = .launcher
                    }.buttonStyle(PillButtonStyle(selected: true))
                }
            }
        }
        .padding(22)
    }

    private func presetCard(_ config: HotkeyConfig, subtitle: String) -> some View {
        let selected = vm.settings.hotkey == config
        return Button {
            vm.updateSettings { $0.hotkey = config }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(config.display)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(selected ? SpotlightTheme.accent : SpotlightTheme.foreground)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(SpotlightTheme.secondary)
                    .multilineTextAlignment(.leading)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(selected ? SpotlightTheme.accentFill : SpotlightTheme.cardFill)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? SpotlightTheme.accent : SpotlightTheme.cardBorder, lineWidth: 1))
            )
        }
        .buttonStyle(.plain)
    }

    private func tourToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title).font(.system(size: 13)).foregroundColor(SpotlightTheme.foreground)
            Spacer()
            Toggle("", isOn: isOn).labelsHidden().toggleStyle(.switch)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(SpotlightTheme.cardFill))
    }

    private func tryRow(_ query: String, _ desc: String) -> some View {
        HStack {
            Text(query)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundColor(SpotlightTheme.accent)
                .frame(width: 265, alignment: .leading)
            Text(desc)
                .font(.system(size: 12))
                .foregroundColor(SpotlightTheme.secondary)
            Spacer()
        }
        .padding(.vertical, 3)
    }
}
