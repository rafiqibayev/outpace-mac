import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct EditingDay: Identifiable, Equatable {
    let id: String      // yyyy-MM-dd
    let date: Date
    var focusNote: Bool
}

/// UI state shared by the window, the menus and the menu bar item.
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published var year: Int = Day.currentYear
    @Published var editing: EditingDay?
    @Published var showShortcuts = false
    @Published var toast: String?
    /// True while the note field in the day editor has keyboard focus.
    var noteFocused = false
    /// Measured width of the Goal/Intensity switch in the top bar.
    @Published var modeSwitchWidth: CGFloat = TopBar.modeSwitchEstimate

    func showToast(_ message: String) {
        withAnimation(.easeOut(duration: 0.2)) { toast = message }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            if self.toast == message {
                withAnimation(.easeIn(duration: 0.2)) { self.toast = nil }
            }
        }
    }

    func edit(_ date: Date, focusNote: Bool = false) {
        editing = EditingDay(id: Day.key(date), date: date, focusNote: focusNote)
    }

    func editToday() {
        year = Day.currentYear
        edit(Day.today)
    }
}

enum Appearance: String, CaseIterable {
    case system, light, dark

    static let storageKey = "appearance"

    static var current: Appearance {
        Appearance(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .system
    }

    var next: Appearance {
        switch self {
        case .system: return .light
        case .light: return .dark
        case .dark: return .system
        }
    }

    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    @MainActor
    static func set(_ value: Appearance) {
        UserDefaults.standard.set(value.rawValue, forKey: storageKey)
        apply(value)
    }

    @MainActor
    static func apply(_ value: Appearance) {
        switch value {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

/// Import / export through files and the clipboard.
@MainActor
enum DataTransfer {
    static func exportToFile() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "outpace-backup-\(Day.key(Date())).json"
        panel.title = "Export Outpace Data"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try TrackerStore.shared.exportJSON().write(to: url, atomically: true, encoding: .utf8)
            AppState.shared.showToast("Exported to \(url.lastPathComponent)")
        } catch {
            AppState.shared.showToast("Export failed")
        }
    }

    static func copyToClipboard() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(TrackerStore.shared.exportJSON(), forType: .string)
        AppState.shared.showToast("Data copied to clipboard")
    }

    static func importFromFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json, .plainText]
        panel.allowsMultipleSelection = false
        panel.title = "Import Outpace Data"
        guard panel.runModal() == .OK, let url = panel.url,
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { return }
        importText(text)
    }

    static func importFromClipboard() {
        guard let text = NSPasteboard.general.string(forType: .string) else {
            AppState.shared.showToast("Clipboard is empty")
            return
        }
        importText(text)
    }

    private static func importText(_ text: String) {
        let alert = NSAlert()
        alert.messageText = "Replace all current data?"
        alert.informativeText = "Importing replaces every day you've logged in Outpace with the imported data. A daily backup is kept in Application Support/Outpace/Backups."
        alert.addButton(withTitle: "Replace")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        if TrackerStore.shared.importJSON(text) {
            AppState.shared.showToast("Data imported successfully")
        } else {
            let fail = NSAlert()
            fail.messageText = "That doesn't look like Outpace data"
            fail.informativeText = "Use a JSON export from Outpace (the web app's export works too)."
            fail.runModal()
        }
    }

    static func revealDataInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([TrackerStore.shared.fileURL])
    }
}
