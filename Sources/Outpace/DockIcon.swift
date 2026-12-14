import AppKit
import Combine

/// Keeps the Dock icon in step with the accent color while the app runs.
/// Green is the bundle's own icon (Liquid Glass on macOS 26+); the other
/// colors use matching renders shipped as dock-<color>.png.
@MainActor
enum DockIcon {
    private static var cancellable: AnyCancellable?
    private static var current: ThemeColor?

    static func install() {
        cancellable = TrackerStore.shared.$config
            .map(\.theme)
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { apply($0) }
    }

    static func apply(_ theme: ThemeColor) {
        guard theme != current else { return }
        current = theme
        if theme == .green {
            NSApp.applicationIconImage = nil
        } else if let image = NSImage(named: "dock-\(theme.rawValue)") {
            NSApp.applicationIconImage = image
        }
    }
}
