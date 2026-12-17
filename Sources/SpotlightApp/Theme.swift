import SwiftUI
import AppKit
import SpotlightCore

/// Dark translucent glass visual palette inspired by Omarchy Spotlight's preview.png,
/// adapted natively for macOS NSVisualEffectView vibrancy.
public enum SpotlightTheme {
    public static let cornerRadius: CGFloat = 14
    public static let rowRadius: CGFloat = 8
    public static let cardRadius: CGFloat = 10

    public static let foreground = Color.white.opacity(0.95)
    public static let secondary = Color.white.opacity(0.60)
    public static let tertiary = Color.white.opacity(0.38)

    public static let accent = Color(red: 0.96, green: 0.72, blue: 0.44) // warm amber-gold accent from preview.png
    public static let accentBlue = Color(red: 0.65, green: 0.82, blue: 1.0)
    public static let urgent = Color(red: 1.0, green: 0.42, blue: 0.42)
    public static let success = Color(red: 0.42, green: 0.86, blue: 0.58)

    public static let surfaceFill = Color(red: 0.09, green: 0.09, blue: 0.13).opacity(0.82)
    public static let surfaceBorder = Color.white.opacity(0.14)
    public static let topSheen = Color.white.opacity(0.18)
    public static let divider = Color.white.opacity(0.09)

    public static let rowSelected = Color.white.opacity(0.11)
    public static let rowHover = Color.white.opacity(0.05)
    public static let cardFill = Color.white.opacity(0.045)
    public static let cardBorder = Color.white.opacity(0.10)
    public static let accentFill = accent.opacity(0.16)
}

public struct VisualEffectBackground: NSViewRepresentable {
    public let material: NSVisualEffectView.Material
    public let blendingMode: NSVisualEffectView.BlendingMode

    public init(
        material: NSVisualEffectView.Material = .hudWindow,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    ) {
        self.material = material
        self.blendingMode = blendingMode
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = SpotlightTheme.cornerRadius
        view.layer?.masksToBounds = true
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

public struct KeycapBadge: View {
    public let label: String
    public init(_ label: String) { self.label = label }

    public var body: some View {
        Text(label)
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundColor(SpotlightTheme.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.07))
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.white.opacity(0.12), lineWidth: 0.75))
            )
    }
}

public struct RowIconView: View {
    public let icon: RowIcon
    public let size: CGFloat

    public init(icon: RowIcon, size: CGFloat = 22) {
        self.icon = icon
        self.size = size
    }

    public var body: some View {
        switch icon {
        case .appPath(let path), .filePath(let path):
            Image(nsImage: IconCache.shared.icon(forPath: path))
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
        case .sfSymbol(let name):
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.white.opacity(0.07))
                Image(systemName: name)
                    .font(.system(size: size * 0.56, weight: .medium))
                    .foregroundColor(SpotlightTheme.accent)
            }
            .frame(width: size, height: size)
        case .emoji(let str):
            Text(str)
                .font(.system(size: size * 0.78))
                .frame(width: size, height: size)
        }
    }
}

public final class LocalBox<Value>: ObservableObject {
    @Published public var value: Value
    public init(_ initial: Value) { self.value = initial }
}

public final class IconCache: @unchecked Sendable {
    public static let shared = IconCache()
    private let cache = NSCache<NSString, NSImage>()

    public func icon(forPath path: String) -> NSImage {
        if let cached = cache.object(forKey: path as NSString) {
            return cached
        }
        let img = NSWorkspace.shared.icon(forFile: path)
        img.size = NSSize(width: 32, height: 32)
        cache.setObject(img, forKey: path as NSString)
        return img
    }
}
