import AppKit

/// Single-key shortcuts like the web app (T, ?, arrows, space...).
/// Ignored while you're typing in a text field.
@MainActor
enum KeyboardController {
    private static var monitor: Any?

    static func install() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let consumed = MainActor.assumeIsolated { handle(event) }
            return consumed ? nil : event
        }
    }

    private enum Key {
        static let returnKey: UInt16 = 36
        static let enter: UInt16 = 76
        static let escape: UInt16 = 53
        static let space: UInt16 = 49
        static let left: UInt16 = 123
        static let right: UInt16 = 124
        static let down: UInt16 = 125
        static let up: UInt16 = 126
    }

    /// Returns true if the event was handled.
    private static func handle(_ event: NSEvent) -> Bool {
        let state = AppState.shared
        let store = TrackerStore.shared

        // Leave ⌘ / ⌃ / ⌥ combos to the menus.
        if !event.modifierFlags.intersection([.command, .control, .option]).isEmpty { return false }

        // Day editor is open
        if let editing = state.editing {
            switch event.keyCode {
            case Key.returnKey, Key.enter, Key.escape:
                state.editing = nil
                return true
            case Key.up where !state.noteFocused:
                store.adjustHours(editing.id, by: 0.5)
                return true
            case Key.down where !state.noteFocused:
                store.adjustHours(editing.id, by: -0.5)
                return true
            case Key.space where !state.noteFocused:
                store.toggleOutput(editing.id)
                return true
            default:
                return false
            }
        }

        if state.showShortcuts {
            if event.keyCode == Key.escape || event.keyCode == Key.returnKey || event.characters == "?" {
                state.showShortcuts = false
                return true
            }
            return false
        }

        // Only act on the main window, and not while typing.
        guard let window = NSApp.keyWindow,
              !(window is NSPanel),
              window.identifier?.rawValue.hasPrefix("main") == true || window.title == "Outpace"
        else {
            return false
        }
        if window.firstResponder is NSText { return false }

        switch event.keyCode {
        case Key.left:
            state.year -= 1
            return true
        case Key.right:
            state.year += 1
            return true
        case Key.returnKey, Key.enter, Key.space:
            state.editToday()
            return true
        default:
            break
        }

        guard let chars = event.characters else { return false }
        switch chars {
        case "t", "T":
            store.config.theme = store.config.theme.next
            return true
        case "?", "/":
            state.showShortcuts = true
            return true
        case "g", "G":
            store.config.viewMode = store.config.viewMode == .goal ? .intensity : .goal
            return true
        case "I" where event.modifierFlags.contains(.shift):
            DataTransfer.importFromFile()
            return true
        case "E" where event.modifierFlags.contains(.shift):
            DataTransfer.copyToClipboard()
            return true
        default:
            return false
        }
    }
}
