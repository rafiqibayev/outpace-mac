import AppKit
import CoreText
import SwiftUI

// MARK: - Typography: JetBrains Mono everywhere

enum Mono {
    /// Registers the bundled fonts once (also covered by ATSApplicationFontsPath in Info.plist).
    static let isAvailable: Bool = {
        let fm = FileManager.default
        var dirs: [URL] = []
        if let res = Bundle.main.resourceURL { dirs.append(res.appendingPathComponent("Fonts")) }
        // `swift run` during development
        dirs.append(URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("Resources/Fonts"))
        for dir in dirs {
            guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { continue }
            for url in files where url.pathExtension.lowercased() == "ttf" {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
        return NSFont(name: "JetBrainsMono-Regular", size: 12) != nil
    }()

    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular, italic: Bool = false) -> Font {
        guard isAvailable else {
            let f = Font.system(size: size, weight: weight, design: .monospaced)
            return italic ? f.italic() : f
        }
        if italic { return .custom("JetBrainsMono-Italic", fixedSize: size) }
        return .custom(postScriptName(weight), fixedSize: size)
    }

    static func nsFont(_ size: CGFloat, _ weight: Font.Weight = .regular) -> NSFont {
        NSFont(name: postScriptName(weight), size: size)
            ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    }

    private static func postScriptName(_ weight: Font.Weight) -> String {
        switch weight {
        case .medium: return "JetBrainsMono-Medium"
        case .semibold: return "JetBrainsMono-SemiBold"
        case .bold: return "JetBrainsMono-Bold"
        case .heavy, .black: return "JetBrainsMono-ExtraBold"
        default: return "JetBrainsMono-Regular"
        }
    }
}

// MARK: - Colors

/// Neutral colors matching the web app's Tailwind grays.
struct Palette {
    let dark: Bool

    init(_ scheme: ColorScheme) { dark = scheme == .dark }

    var background: Color { dark ? Color(hex: 0x0A0A0A) : .white }
    var surface: Color { dark ? Color(hex: 0x171717) : Color(hex: 0xF3F4F6) }
    /// Empty day
    var void: Color { dark ? Color(hex: 0x171717) : Color(hex: 0xF3F4F6) }
    /// Worked, but under goal (goal view)
    var partial: Color { dark ? Color(hex: 0x262626) : Color(hex: 0xE5E7EB) }
    /// Goal met
    var ink: Color { dark ? Color(hex: 0xF5F5F5) : Color(hex: 0x171717) }
    var inkText: Color { dark ? Color(hex: 0x0A0A0A) : .white }
    var text: Color { dark ? .white : Color(hex: 0x0A0A0A) }
    var muted: Color { dark ? Color(hex: 0x737373) : Color(hex: 0x9CA3AF) }
    var faint: Color { dark ? Color(hex: 0x525252) : Color(hex: 0xC4C7CC) }
    /// Hairline dividers
    var border: Color { dark ? Color(hex: 0x1F1F1F) : Color(hex: 0xEEEFF1) }
    /// Input outlines
    var field: Color { dark ? Color(hex: 0x262626) : Color(hex: 0xE5E7EB) }
    /// Heavy brutalist outline + hard shadow
    var line: Color { dark ? Color(hex: 0xE5E5E5) : Color(hex: 0x0A0A0A) }
}

// MARK: - Brutalist building blocks

extension View {
    /// 2px outline with a hard offset shadow, no rounded corners. Used for modals only.
    func brutalBox(_ p: Palette, fill: Color? = nil, border: Color? = nil, shadow: CGFloat = 4, lineWidth: CGFloat = 2) -> some View {
        self
            .background(fill ?? p.background)
            .overlay(Rectangle().strokeBorder(border ?? p.line, lineWidth: lineWidth))
            .background(
                Rectangle()
                    .fill(border ?? p.line)
                    .offset(x: shadow, y: shadow)
            )
    }
}

/// Flat button: solid fill or 2px outline, square corners, no shadow (like the web app).
struct BrutalButtonStyle: ButtonStyle {
    var filled = false
    var tint: Color? = nil
    var compact = false
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let p = Palette(scheme)
        let accent = tint ?? p.line
        configuration.label
            .font(Mono.font(compact ? 10 : 11, .bold))
            .tracking(1.2)
            .textCase(.uppercase)
            .padding(.horizontal, compact ? 8 : 18)
            .padding(.vertical, compact ? 5 : 9)
            .foregroundStyle(filled ? (tint == nil ? p.inkText : Color.white) : accent)
            .background(filled ? accent : Color.clear)
            .overlay {
                if !filled { Rectangle().strokeBorder(accent, lineWidth: 2) }
            }
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Rectangle())
            .pointingHand()
    }
}

/// Borderless icon button with a soft hover square.
struct IconButtonStyle: ButtonStyle {
    var size: CGFloat = 32
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        IconButtonBody(configuration: configuration, size: size, palette: Palette(scheme))
    }

    private struct IconButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let size: CGFloat
        let palette: Palette
        @State private var hovering = false

        var body: some View {
            configuration.label
                .foregroundStyle(hovering ? palette.text : palette.muted)
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(hovering || configuration.isPressed ? palette.surface : Color.clear)
                )
                .contentShape(Rectangle())
                .onHover { hovering = $0 }
                .pointingHand()
        }
    }
}

/// Small uppercase label used throughout.
struct Caps: View {
    let text: String
    var size: CGFloat = 10
    var color: Color? = nil
    @Environment(\.colorScheme) private var scheme

    init(_ text: String, size: CGFloat = 10, color: Color? = nil) {
        self.text = text
        self.size = size
        self.color = color
    }

    var body: some View {
        Text(text.uppercased())
            .font(Mono.font(size, .bold))
            .tracking(size * 0.12)
            .foregroundStyle(color ?? Palette(scheme).muted)
    }
}

/// The web app's ± buttons: 2px outlined square.
struct SquareIconButton: View {
    let systemImage: String
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(p.text)
                .frame(width: 36, height: 36)
                .overlay(Rectangle().strokeBorder(p.line, lineWidth: 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(PlainPointerButtonStyle())
        .focusable(false)
    }
}

/// The planet logo in the current accent color.
struct LogoView: View {
    let theme: ThemeColor

    var body: some View {
        if let image = NSImage(named: theme.logoName) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
        } else {
            Circle().fill(theme.color).padding(2)
        }
    }
}

// MARK: - Wrapping layout

/// Lays children out left-to-right, wrapping onto new lines when out of room.
struct FlowLayout: Layout {
    var spacing: CGFloat = 12
    var lineSpacing: CGFloat = 14
    var alignment: HorizontalAlignment = .leading

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let rows = arrange(maxWidth: maxWidth, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(maxWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = alignment == .trailing ? bounds.maxX - row.width : bounds.minX
            for item in row.items {
                subviews[item.index].place(
                    at: CGPoint(x: x, y: y + (row.height - item.size.height) / 2),
                    proposal: ProposedViewSize(item.size)
                )
                x += item.size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Item { let index: Int; let size: CGSize }
    private struct Row { var items: [Item] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for (i, sub) in subviews.enumerated() {
            var size = sub.sizeThatFits(.unspecified)
            if size.width > maxWidth {
                size = sub.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
                size.width = min(size.width, maxWidth)
            }
            let needed = row.items.isEmpty ? size.width : row.width + spacing + size.width
            if needed > maxWidth && !row.items.isEmpty {
                rows.append(row)
                row = Row()
            }
            row.width = row.items.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.items.append(Item(index: i, size: size))
        }
        if !row.items.isEmpty { rows.append(row) }
        return rows
    }
}

// MARK: - Cursor

/// Shows the pointing-hand cursor while hovering, like links and buttons on the web.
struct PointingHandCursor: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.pointerStyle(.link)
        } else {
            content.onHover { inside in
                if inside { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
        }
    }
}

extension View {
    func pointingHand() -> some View { modifier(PointingHandCursor()) }
}

/// Plain (unstyled) button that still shows the pointing-hand cursor and dims when pressed.
struct PlainPointerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Rectangle())
            .pointingHand()
    }
}
