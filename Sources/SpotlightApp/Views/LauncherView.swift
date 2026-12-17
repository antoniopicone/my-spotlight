import SwiftUI
import AppKit
import SpotlightCore

struct LauncherView: View {
    @ObservedObject var vm: SpotlightViewModel
    @FocusState private var searchFocused: Bool

    var body: some View {
        ZStack {
            VisualEffectBackground(material: .hudWindow, blendingMode: .behindWindow)
            RoundedRectangle(cornerRadius: SpotlightTheme.cornerRadius)
                .fill(SpotlightTheme.surfaceFill)
            RoundedRectangle(cornerRadius: SpotlightTheme.cornerRadius)
                .stroke(SpotlightTheme.surfaceBorder, lineWidth: 1)

            // Top glass sheen highlight
            VStack {
                LinearGradient(colors: [.clear, SpotlightTheme.topSheen, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(height: 1)
                    .padding(.horizontal, SpotlightTheme.cornerRadius)
                Spacer()
            }

            switch vm.activeSurface {
            case .settings:
                SettingsView(vm: vm)
            case .tour:
                SetupTourView(vm: vm)
            case .launcher:
                mainLauncherBody
            }

            // Toast notification pill
            if !vm.toastMessage.isEmpty {
                VStack {
                    Spacer()
                    Text(vm.toastMessage)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(SpotlightTheme.foreground)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(
                            Capsule()
                                .fill(Color.black.opacity(0.78))
                                .overlay(Capsule().stroke(SpotlightTheme.accent.opacity(0.45), lineWidth: 1))
                        )
                        .padding(.bottom, 44)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                .allowsHitTesting(false)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: SpotlightTheme.cornerRadius))
        .onAppear {
            searchFocused = true
        }
        .onChange(of: vm.activeSurface) { _, newSurface in
            if newSurface == .launcher {
                DispatchQueue.main.async { searchFocused = true }
            }
        }
    }

    private var mainLauncherBody: some View {
        VStack(spacing: 0) {
            // Search Bar
            HStack(spacing: 12) {
                Image(systemName: vm.aiActive ? "sparkles" : "magnifyingglass")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(vm.aiActive ? SpotlightTheme.accent : SpotlightTheme.secondary)

                TextField("Cerca app, file, comandi o scrivi ai: …", text: $vm.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 19, weight: .regular))
                    .foregroundColor(SpotlightTheme.foreground)
                    .focused($searchFocused)
                    .onSubmit {
                        vm.activateSelected(secondary: NSEvent.modifierFlags.contains(.shift))
                    }

                if !vm.query.isEmpty {
                    Button {
                        vm.query = ""
                        vm.cancelAI()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundColor(SpotlightTheme.tertiary)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    vm.activeSurface = .settings
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13))
                        .foregroundColor(SpotlightTheme.tertiary)
                }
                .buttonStyle(.plain)
                .help("Impostazioni di Spotlight")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 15)

            Divider().background(SpotlightTheme.divider)

            // Main Content: AI Panel OR Results (+ optional Preview Pane)
            if vm.aiActive {
                AIPanelView(
                    query: vm.aiQuery,
                    busy: vm.aiBusy,
                    progress: vm.aiProgress,
                    error: vm.aiError,
                    response: vm.aiResponse,
                    checklistState: $vm.checklistState,
                    galleryStatus: vm.galleryStatus,
                    onCopy: { vm.copyText($0) },
                    onOpenURL: { vm.openURL($0) },
                    onGalleryAction: { id, path, act in vm.performGalleryAction(id: id, localPath: path, action: act) },
                    onDismiss: { vm.cancelAI() }
                )
            } else {
                HStack(spacing: 0) {
                    resultsList
                        .frame(maxWidth: vm.showPreviewPane ? 430 : .infinity)

                    if vm.showPreviewPane {
                        Divider().background(SpotlightTheme.divider)
                        PreviewPaneView(vm: vm)
                            .frame(maxWidth: .infinity)
                    }
                }
            }

            Divider().background(SpotlightTheme.divider)
            footerBar
        }
    }

    private var resultsList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(vm.rows.enumerated()), id: \.element.id) { index, row in
                        if index == 0 || vm.rows[index - 1].section != row.section {
                            if !row.section.isEmpty {
                                Text(row.section)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(SpotlightTheme.tertiary)
                                    .padding(.horizontal, 10)
                                    .padding(.top, index == 0 ? 4 : 10)
                                    .padding(.bottom, 3)
                            }
                        }
                        ResultRowView(
                            row: row,
                            isSelected: index == vm.selectedIndex && !vm.isBrowsingFolder,
                            isArmed: vm.armedKey == row.id
                        )
                        .id(row.id)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            vm.selectedIndex = index
                        }
                        .onTapGesture(count: 2) {
                            vm.selectedIndex = index
                            vm.activateSelected()
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }
            .onChange(of: vm.selectedIndex) { _, newIdx in
                if vm.rows.indices.contains(newIdx) {
                    let targetId = vm.rows[newIdx].id
                    if vm.settings.reduceMotion {
                        proxy.scrollTo(targetId, anchor: .center)
                    } else {
                        withAnimation(.easeOut(duration: 0.08)) {
                            proxy.scrollTo(targetId, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "sparkle.magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundColor(SpotlightTheme.accent)
                Text("Spotlight")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(SpotlightTheme.secondary)
            }
            Spacer()
            if vm.isBrowsingFolder {
                footerHint("←", "Indietro")
                footerHint("↩", "Apri")
                footerHint("⇧↩", "Mostra")
            } else if let row = vm.selectedRow, row.kind != .noop {
                if row.kind == .file && row.payload.isDir && vm.showPreviewPane {
                    footerHint("→", "Esplora")
                }
                if !row.primaryLabel.isEmpty {
                    footerHint("↩", vm.armedKey == row.id ? "Conferma" : row.primaryLabel)
                }
                if !row.secondaryLabel.isEmpty {
                    footerHint("⇧↩", row.secondaryLabel)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.16))
    }

    private func footerHint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            KeycapBadge(key)
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(SpotlightTheme.secondary)
        }
    }
}

struct ResultRowView: View {
    let row: SpotlightRow
    let isSelected: Bool
    let isArmed: Bool

    var body: some View {
        HStack(spacing: 10) {
            RowIconView(icon: row.icon, size: 22)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(row.title)
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(row.kind == .noop ? SpotlightTheme.tertiary : SpotlightTheme.foreground)
                    .lineLimit(1)

                if !row.subtitle.isEmpty {
                    Text(row.subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(SpotlightTheme.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            Spacer(minLength: 6)

            if isArmed {
                Text("Premi ↩ di nuovo")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(SpotlightTheme.urgent)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(SpotlightTheme.urgent.opacity(0.18)))
            } else if let state = row.toggleState {
                // Live status pill switch indicator
                ZStack(alignment: state ? .trailing : .leading) {
                    Capsule()
                        .fill(state ? SpotlightTheme.accent.opacity(0.85) : Color.white.opacity(0.16))
                        .frame(width: 30, height: 16)
                    Circle()
                        .fill(Color.white)
                        .frame(width: 12, height: 12)
                        .padding(2)
                }
            } else if !row.accessory.isEmpty {
                Text(row.accessory)
                    .font(.system(size: 11.5))
                    .foregroundColor(SpotlightTheme.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: SpotlightTheme.rowRadius)
                .fill(isSelected ? SpotlightTheme.rowSelected : Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: SpotlightTheme.rowRadius)
                        .stroke(isSelected ? Color.white.opacity(0.12) : Color.clear, lineWidth: 0.75)
                )
        )
    }
}
