import AppKit
import SwiftUI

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
    var inkText: Color { dark ? Color(hex: 0x171717) : .white }
    var text: Color { dark ? .white : Color(hex: 0x171717) }
    var muted: Color { dark ? Color(hex: 0x737373) : Color(hex: 0x9CA3AF) }
    var faint: Color { dark ? Color(hex: 0x525252) : Color(hex: 0xD1D5DB) }
    var border: Color { dark ? Color(hex: 0x262626) : Color(hex: 0xF3F4F6) }
    var strongBorder: Color { dark ? Color(hex: 0xE5E5E5) : Color(hex: 0x171717) }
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
            Circle()
                .fill(
                    RadialGradient(
                        colors: [theme.color.opacity(0.6), theme.color],
                        center: .topLeading,
                        startRadius: 1,
                        endRadius: 40
                    )
                )
                .padding(2)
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
            .font(.system(size: size, weight: .bold))
            .tracking(size * 0.15)
            .foregroundStyle(color ?? Palette(scheme).muted)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let p = Palette(scheme)
        configuration.label
            .font(.system(size: 11, weight: .bold))
            .tracking(1.5)
            .textCase(.uppercase)
            .padding(.horizontal, 22)
            .padding(.vertical, 9)
            .foregroundStyle(p.inkText)
            .background(p.ink.opacity(configuration.isPressed ? 0.8 : 1))
    }
}

struct SquareIconButton: View {
    let systemImage: String
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(p.text)
                .frame(width: 34, height: 34)
                .overlay(Rectangle().strokeBorder(p.strongBorder, lineWidth: 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
    }
}
