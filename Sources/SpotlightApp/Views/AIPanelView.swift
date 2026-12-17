import SwiftUI
import SpotlightCore

struct AIPanelView: View {
    let query: String
    let busy: Bool
    let progress: String
    let error: String
    let response: AIResponse?
    @Binding var checklistState: [String: Set<Int>]
    let galleryStatus: [String: String]
    let onCopy: (String) -> Void
    let onOpenURL: (String) -> Void
    let onGalleryAction: (String, String, String) -> Void
    let onDismiss: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .foregroundColor(SpotlightTheme.accent)
                    Text(query)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(SpotlightTheme.foreground)
                        .lineLimit(2)
                    Spacer()
                    if busy {
                        ProgressView().scaleEffect(0.65)
                    }
                    Button("Pulisci") { onDismiss() }
                        .buttonStyle(PillButtonStyle())
                }

                if !error.isEmpty {
                    Text(error)
                        .font(.system(size: 12))
                        .foregroundColor(SpotlightTheme.urgent)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(SpotlightTheme.urgent.opacity(0.12)))
                } else if busy {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(progress.isEmpty ? "Elaborazione in corso…" : progress)
                            .font(.system(size: 12))
                            .foregroundColor(SpotlightTheme.secondary)
                            .textSelection(.enabled)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8).fill(SpotlightTheme.cardFill))
                } else if let resp = response {
                    // Markdown blocks + copyable code cards
                    let blocks = MarkdownParser.split(resp.text)
                    ForEach(blocks) { block in
                        switch block {
                        case .prose(_, let text):
                            if let attributed = try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
                                Text(attributed)
                                    .font(.system(size: 13))
                                    .foregroundColor(SpotlightTheme.foreground)
                                    .textSelection(.enabled)
                            } else {
                                Text(text)
                                    .font(.system(size: 13))
                                    .foregroundColor(SpotlightTheme.foreground)
                                    .textSelection(.enabled)
                            }
                        case .code(_, let lang, let code):
                            CodeCardView(language: lang, code: code, onCopy: onCopy)
                        }
                    }

                    // Commands (review and copy only — never auto-executed)
                    if !resp.commands.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("COMANDI (RIVEDI E COPIA)")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(SpotlightTheme.tertiary)
                            ForEach(resp.commands) { item in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.explanation)
                                        .font(.system(size: 11))
                                        .foregroundColor(SpotlightTheme.secondary)
                                    CodeCardView(language: "zsh", code: item.command, onCopy: onCopy)
                                }
                            }
                        }
                    }

                    // Warnings
                    ForEach(resp.warnings, id: \.self) { warn in
                        Text(warn)
                            .font(.system(size: 11))
                            .foregroundColor(SpotlightTheme.accent)
                    }

                    // Visual artifacts
                    ForEach(resp.artifacts) { art in
                        ArtifactHostView(
                            artifact: art,
                            checklistState: $checklistState,
                            onOpenURL: onOpenURL,
                            onCopy: onCopy,
                            onGalleryAction: onGalleryAction,
                            galleryStatus: galleryStatus
                        )
                    }
                }
            }
            .padding(16)
        }
    }
}

struct CodeCardView: View {
    let language: String
    let code: String
    let onCopy: (String) -> Void
    @StateObject private var copied = LocalBox(false)

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(language.uppercased())
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(SpotlightTheme.tertiary)
                Spacer()
                Button(copied.value ? "Copiato" : "Copia") {
                    onCopy(code)
                    copied.value = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied.value = false }
                }
                .buttonStyle(PillButtonStyle(selected: copied.value))
            }
            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(SpotlightTheme.accentBlue)
                    .textSelection(.enabled)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.black.opacity(0.32))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(SpotlightTheme.cardBorder, lineWidth: 1))
        )
    }
}
