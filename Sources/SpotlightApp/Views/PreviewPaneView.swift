import SwiftUI
import AppKit
import SpotlightCore

struct PreviewPaneView: View {
    @ObservedObject var vm: SpotlightViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if vm.isBrowsingFolder {
                folderBrowserView
            } else {
                contentView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white.opacity(0.02))
    }

    // MARK: - Interactive Folder Browser (`→` / `←` / `↑` / `↓` / `Enter` / `Tab`)
    private var folderBrowserView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Button {
                    _ = vm.leaveFolder()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(SpotlightTheme.accent)
                }
                .buttonStyle(.plain)
                Text(FileSearchProvider.abbreviateHome(vm.folderPath))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(SpotlightTheme.foreground)
                    .lineLimit(1)
                    .truncationMode(.head)
                Spacer()
                Text("\(vm.folderEntries.count) elementi")
                    .font(.system(size: 10))
                    .foregroundColor(SpotlightTheme.tertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Color.white.opacity(0.03))

            Divider().background(SpotlightTheme.divider)

            if vm.folderEntries.isEmpty {
                VStack(spacing: 6) {
                    Spacer()
                    Image(systemName: "folder")
                        .font(.system(size: 24))
                        .foregroundColor(SpotlightTheme.tertiary)
                    Text("Cartella vuota o privata")
                        .font(.system(size: 12))
                        .foregroundColor(SpotlightTheme.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(vm.folderEntries.enumerated()), id: \.element.id) { idx, entry in
                                let selected = idx == vm.folderIndex
                                HStack(spacing: 8) {
                                    RowIconView(icon: .filePath(entry.path), size: 18)
                                    Text(entry.name)
                                        .font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                                        .foregroundColor(SpotlightTheme.foreground)
                                        .lineLimit(1)
                                    Spacer()
                                    if entry.isDir {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 10))
                                            .foregroundColor(SpotlightTheme.tertiary)
                                    } else if let sz = entry.size {
                                        Text(ByteCountFormatter.string(fromByteCount: sz, countStyle: .file))
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundColor(SpotlightTheme.tertiary)
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(selected ? SpotlightTheme.rowSelected : Color.clear)
                                )
                                .id(idx)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    vm.folderIndex = idx
                                }
                                .onTapGesture(count: 2) {
                                    vm.folderIndex = idx
                                    if entry.isDir {
                                        _ = vm.enterFolder()
                                    } else {
                                        vm.activateSelected()
                                    }
                                }
                            }
                            if vm.folderTruncated {
                                Text("Visualizzati i primi \(vm.folderEntries.count) elementi")
                                    .font(.system(size: 11))
                                    .foregroundColor(SpotlightTheme.tertiary)
                                    .padding(.vertical, 6)
                            }
                        }
                        .padding(8)
                    }
                    .onChange(of: vm.folderIndex) { _, newVal in
                        withAnimation(.easeOut(duration: 0.1)) {
                            proxy.scrollTo(newVal, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Rich Result Preview
    @ViewBuilder
    private var contentView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                switch vm.previewContent {
                case .empty:
                    EmptyView()

                case .loading(let msg):
                    HStack(spacing: 8) {
                        ProgressView().scaleEffect(0.65)
                        Text(msg).font(.system(size: 12)).foregroundColor(SpotlightTheme.secondary)
                    }
                    .padding(.top, 20)

                case .info(let title, let subtitle, let badge, let meta, let body):
                    if !badge.isEmpty {
                        Text(badge.uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(SpotlightTheme.accent)
                    }
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(SpotlightTheme.foreground)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 12))
                            .foregroundColor(SpotlightTheme.secondary)
                    }
                    metadataList(meta)
                    if let body, !body.isEmpty {
                        Text(body)
                            .font(.system(size: 12))
                            .foregroundColor(SpotlightTheme.secondary)
                            .padding(.top, 4)
                    }

                case .conversions(let title, let primary, let subtitle, let related):
                    Text(title.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(SpotlightTheme.accent)
                    Text(primary)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(SpotlightTheme.foreground)
                        .textSelection(.enabled)
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundColor(SpotlightTheme.secondary)
                    if !related.isEmpty {
                        Divider().background(SpotlightTheme.divider)
                        Text("EQUIVALE ANCHE A")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(SpotlightTheme.tertiary)
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(related, id: \.self) { line in
                                Button {
                                    vm.copyText(line)
                                } label: {
                                    HStack {
                                        Text(line)
                                            .font(.system(size: 12.5, design: .monospaced))
                                            .foregroundColor(SpotlightTheme.foreground)
                                        Spacer()
                                        Image(systemName: "doc.on.doc")
                                            .font(.system(size: 10))
                                            .foregroundColor(SpotlightTheme.tertiary)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.04)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                case .textFile(let title, _, let meta, let text, let truncated):
                    Text(title).font(.system(size: 14, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                    metadataList(meta)
                    Text(text)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(SpotlightTheme.foreground.opacity(0.88))
                        .textSelection(.enabled)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.28)))
                    if truncated {
                        Text("Anteprima troncata · premi Invio per aprire il file completo")
                            .font(.system(size: 10.5))
                            .foregroundColor(SpotlightTheme.tertiary)
                    }

                case .imageFile(let title, let path, let meta):
                    Text(title).font(.system(size: 14, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                    if let img = NSImage(contentsOfFile: path) {
                        Image(nsImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxHeight: 200)
                            .frame(maxWidth: .infinity)
                            .background(Color.black.opacity(0.25))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    metadataList(meta)

                case .hiddenFile(let title, _, let meta, let reason):
                    HStack(spacing: 6) {
                        Image(systemName: "lock.shield").foregroundColor(SpotlightTheme.accent)
                        Text(title).font(.system(size: 14, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                    }
                    Text(reason).font(.system(size: 12)).foregroundColor(SpotlightTheme.secondary)
                    metadataList(meta)

                case .directory(let title, _, let entries, let truncated):
                    HStack {
                        Text(title).font(.system(size: 14, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                        Spacer()
                        HStack(spacing: 4) {
                            KeycapBadge("→")
                            Text("Esplora").font(.system(size: 11)).foregroundColor(SpotlightTheme.secondary)
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(entries) { entry in
                            HStack(spacing: 6) {
                                RowIconView(icon: .filePath(entry.path), size: 15)
                                Text(entry.name)
                                    .font(.system(size: 12))
                                    .foregroundColor(SpotlightTheme.foreground)
                                    .lineLimit(1)
                                Spacer()
                            }
                        }
                        if truncated {
                            Text("Premi → per esplorare tutti gli elementi…")
                                .font(.system(size: 11))
                                .foregroundColor(SpotlightTheme.tertiary)
                                .padding(.top, 4)
                        }
                    }

                case .clipboardText(let title, let meta, let text):
                    Text(title).font(.system(size: 14, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                    metadataList(meta)
                    Text(text)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(SpotlightTheme.foreground)
                        .textSelection(.enabled)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.25)))

                case .clipboardImage(let title, let meta, let imagePath):
                    Text(title).font(.system(size: 14, weight: .semibold)).foregroundColor(SpotlightTheme.foreground)
                    if let img = NSImage(contentsOfFile: imagePath) {
                        Image(nsImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxHeight: 200)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    metadataList(meta)

                case .tldr(let cmd, let desc, let examples, let url):
                    Text(cmd).font(.system(size: 16, weight: .bold, design: .monospaced)).foregroundColor(SpotlightTheme.accent)
                    Text(desc).font(.system(size: 12)).foregroundColor(SpotlightTheme.secondary)
                    if let url {
                        Button("Maggiori informazioni") { vm.openURL(url) }.buttonStyle(PillButtonStyle())
                    }
                    ForEach(Array(examples.enumerated()), id: \.offset) { _, ex in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(ex.description).font(.system(size: 11)).foregroundColor(SpotlightTheme.secondary)
                            CodeCardView(language: "zsh", code: ex.command) { vm.copyText($0) }
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    @ViewBuilder
    private func metadataList(_ items: [PreviewMetadataItem]) -> some View {
        if !items.isEmpty {
            VStack(spacing: 5) {
                ForEach(items) { item in
                    HStack(alignment: .top, spacing: 8) {
                        Text(item.label)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(SpotlightTheme.tertiary)
                            .frame(width: 70, alignment: .leading)
                        Text(item.value)
                            .font(.system(size: 11))
                            .foregroundColor(SpotlightTheme.secondary)
                            .lineLimit(2)
                            .textSelection(.enabled)
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 8).fill(SpotlightTheme.cardFill))
        }
    }
}
