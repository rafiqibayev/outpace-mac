import AppKit
import SwiftUI

@main
struct OutpaceApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage("showMenuBarExtra") private var showMenuBar = true

    var body: some Scene {
        Window("Outpace", id: "main") {
            ContentView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1320, height: 900)
        .commands {
            OutpaceCommands()
        }

        MenuBarExtra(isInserted: $showMenuBar) {
            MenuBarView()
        } label: {
            MenuBarLabel()
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        Appearance.apply(Appearance.current)
        KeyboardController.install()
        DockIcon.install()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep running in the menu bar if that's enabled.
        let showMenuBar = UserDefaults.standard.object(forKey: "showMenuBarExtra") as? Bool ?? true
        return !showMenuBar
    }
}

struct OutpaceCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    @AppStorage("showDayNumbers") private var showDayNumbers = true

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Log Today…") {
                openWindow(id: "main")
                AppState.shared.editToday()
            }
            .keyboardShortcut("l", modifiers: .command)
        }

        CommandGroup(replacing: .importExport) {
            Button("Import from File…") { DataTransfer.importFromFile() }
                .keyboardShortcut("i", modifiers: [.command, .shift])
            Button("Import from Clipboard") { DataTransfer.importFromClipboard() }
            Divider()
            Button("Export to File…") { DataTransfer.exportToFile() }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            Button("Copy Data to Clipboard") { DataTransfer.copyToClipboard() }
            Divider()
            Button("Show Data in Finder") { DataTransfer.revealDataInFinder() }
        }

        CommandGroup(before: .toolbar) {
            Toggle("Show Day Numbers", isOn: $showDayNumbers)
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Divider()
        }

        CommandMenu("Tracker") {
            Button("Previous Year") { AppState.shared.year -= 1 }
                .keyboardShortcut(.leftArrow, modifiers: .command)
            Button("Next Year") { AppState.shared.year += 1 }
                .keyboardShortcut(.rightArrow, modifiers: .command)
            Button("This Year") { AppState.shared.year = Day.currentYear }
                .keyboardShortcut("0", modifiers: .command)
            Divider()
            Button("Goal View") { TrackerStore.shared.config.viewMode = .goal }
                .keyboardShortcut("1", modifiers: .command)
            Button("Intensity View") { TrackerStore.shared.config.viewMode = .intensity }
                .keyboardShortcut("2", modifiers: .command)
            Divider()
            Button("Next Accent Color") {
                TrackerStore.shared.config.theme = TrackerStore.shared.config.theme.next
            }
            .keyboardShortcut("t", modifiers: .command)
            Button("Cycle Appearance (System / Light / Dark)") {
                Appearance.set(Appearance.current.next)
            }
            .keyboardShortcut("d", modifiers: [.command, .shift])
        }

        CommandGroup(replacing: .help) {
            Button("Keyboard Shortcuts") { AppState.shared.showShortcuts = true }
                .keyboardShortcut("/", modifiers: .command)
        }
    }
}
