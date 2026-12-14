import AppKit
import SwiftUI

/// Quick logging from the menu bar without opening the main window.
struct MenuBarView: View {
    @ObservedObject private var store = TrackerStore.shared
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let key = Day.key(Day.today)
        let e = store.entry(key)
        let theme = store.config.theme.color
        let met = e.hours > 0 && e.hours >= store.config.dailyGoal
        let build = store.buildProgress()

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                LogoView(theme: store.config.theme).frame(width: 18, height: 18)
                Text(Day.weekday(Day.today))
                    .font(.system(size: 13, weight: .bold))
                Spacer()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(store.config.inputLabel.uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Button { store.adjustHours(key, by: -0.5) } label: {
                        Image(systemName: "minus").frame(width: 22, height: 18)
                    }
                    Text("\(Fmt.hours(e.hours))h")
                        .font(.system(size: 22, weight: .bold))
                        .frame(minWidth: 64)
                    Button { store.adjustHours(key, by: 0.5) } label: {
                        Image(systemName: "plus").frame(width: 22, height: 18)
                    }
                    Spacer()
                    Text(met ? "✓ GOAL" : "GOAL \(Fmt.hours(store.config.dailyGoal))H")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(met ? Color.primary : Color.secondary)
                }
            }

            Toggle(isOn: Binding(
                get: { store.entry(key).output },
                set: { _ in store.toggleOutput(key) }
            )) {
                Text(store.config.outputLabel)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(theme)
            }
            .toggleStyle(.checkbox)

            if e.output {
                TextField("What did you ship?", text: Binding(
                    get: { store.entry(key).note ?? "" },
                    set: { store.setNote(key, $0) }
                ))
                .textFieldStyle(.roundedBorder)
            }

            Divider()

            HStack {
                Text(build.shippedToday
                     ? "⚡ Shipped today"
                     : "Current build: \(Fmt.hours(build.hours.rounded(toPlaces: 1)))h")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
            }

            HStack {
                Button("Open Outpace") {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "main")
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(14)
        .frame(width: 270)
    }
}

struct MenuBarLabel: View {
    @ObservedObject private var store = TrackerStore.shared

    var body: some View {
        let e = store.entry(Day.key(Day.today))
        HStack(spacing: 4) {
            Image(systemName: e.output ? "bolt.fill" : "square.grid.3x3.fill")
            Text("\(Fmt.hours(e.hours))h")
        }
    }
}

struct SettingsView: View {
    @ObservedObject private var store = TrackerStore.shared
    @AppStorage("showMenuBarExtra") private var showMenuBar = true
    @AppStorage(Appearance.storageKey) private var appearanceRaw = Appearance.system.rawValue

    var body: some View {
        Form {
            Section("Tracking") {
                TextField("Input label", text: $store.config.inputLabel)
                TextField("Daily goal (hours)", value: $store.config.dailyGoal, format: .number)
                TextField("Output label", text: $store.config.outputLabel)
                Picker("Grid view", selection: $store.config.viewMode) {
                    Text("Goal").tag(ViewMode.goal)
                    Text("Intensity").tag(ViewMode.intensity)
                }
            }
            Section("Look") {
                Picker("Accent color", selection: $store.config.theme) {
                    ForEach(ThemeColor.allCases) { t in
                        Text(t.label).tag(t)
                    }
                }
                Picker("Appearance", selection: Binding(
                    get: { Appearance(rawValue: appearanceRaw) ?? .system },
                    set: { Appearance.set($0); appearanceRaw = $0.rawValue }
                )) {
                    Text("System").tag(Appearance.system)
                    Text("Light").tag(Appearance.light)
                    Text("Dark").tag(Appearance.dark)
                }
                Toggle("Show today's hours in the menu bar", isOn: $showMenuBar)
            }
            Section("Data") {
                LabeledContent("Stored at") {
                    Text(store.fileURL.path)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                        .lineLimit(2)
                }
                HStack {
                    Button("Show in Finder") { DataTransfer.revealDataInFinder() }
                    Button("Export…") { DataTransfer.exportToFile() }
                    Button("Import…") { DataTransfer.importFromFile() }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 520)
        .padding(.vertical, 8)
    }
}
