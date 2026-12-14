import AppKit
import SwiftUI

struct ContentView: View {
    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme
    @State private var hovered: Date?

    var body: some View {
        let p = Palette(scheme)

        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 0) {
                HeaderView()
                StatsView()
                legendRow(p: p)
                    .padding(.top, 30)
                    .padding(.bottom, 16)
                YearGridView(hovered: $hovered)
                HoverReadout(date: hovered)
                    .padding(.top, 12)

                Rectangle().fill(p.border).frame(height: 1).padding(.vertical, 40)

                TrajectoryChartView()

                footer(p: p)
                    .padding(.top, 56)
            }
            .padding(.horizontal, 36)
            .padding(.bottom, 36)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.automatic)
        .background(
            p.background
                .contentShape(Rectangle())
                .onTapGesture { NSApp.keyWindow?.makeFirstResponder(nil) }
        )
        .overlay(alignment: .bottom) {
            if let message = state.toast {
                Text(message)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(p.inkText)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(p.ink)
                    .padding(.bottom, 26)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(item: $state.editing) { day in
            EditDayView(day: day)
        }
        .sheet(isPresented: $state.showShortcuts) {
            ShortcutsView()
        }
        .frame(minWidth: 1020, minHeight: 640)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                NSApp.keyWindow?.makeFirstResponder(nil)
            }
        }
    }

    @ViewBuilder
    private func legendRow(p: Palette) -> some View {
        let theme = store.config.theme.color
        HStack(spacing: 24) {
            legendItem(swatch: AnyView(
                RoundedRectangle(cornerRadius: 2).fill(p.void)
                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(p.partial, lineWidth: 1))
            ), text: "Void", color: p.muted)

            if store.config.viewMode == .goal {
                legendItem(swatch: AnyView(RoundedRectangle(cornerRadius: 2).fill(p.ink)),
                           text: "Success (goal met)", color: p.text)
            } else {
                HStack(spacing: 10) {
                    Caps("Relative intensity:", size: 10, color: p.muted)
                    HStack(spacing: 3) {
                        ForEach([0.2, 0.4, 0.6, 0.8, 1.0], id: \.self) { o in
                            RoundedRectangle(cornerRadius: 2).fill(p.ink.opacity(o)).frame(width: 12, height: 12)
                        }
                    }
                }
            }

            legendItem(swatch: AnyView(RoundedRectangle(cornerRadius: 2).fill(theme)), text: "Shipped", color: theme)

            Spacer()

            HStack(spacing: 14) {
                Button { state.year -= 1 } label: {
                    Image(systemName: "chevron.left").font(.system(size: 13, weight: .bold))
                        .frame(width: 22, height: 22).contentShape(Rectangle())
                }
                .buttonStyle(.plain).focusable(false)
                .foregroundStyle(p.muted)

                Text(String(state.year))
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundStyle(p.text)
                    .onTapGesture(count: 2) { state.year = Day.currentYear }
                    .help("Double-click to jump to this year")

                Button { state.year += 1 } label: {
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold))
                        .frame(width: 22, height: 22).contentShape(Rectangle())
                }
                .buttonStyle(.plain).focusable(false)
                .foregroundStyle(p.muted)
            }
        }
    }

    private func legendItem(swatch: AnyView, text: String, color: Color) -> some View {
        HStack(spacing: 8) {
            swatch.frame(width: 12, height: 12)
            Caps(text, size: 10, color: color)
        }
    }

    @ViewBuilder
    private func footer(p: Palette) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(p.border).frame(height: 1).padding(.bottom, 26)
            HStack(spacing: 16) {
                Spacer()
                Button {
                    store.config.theme = store.config.theme.next
                } label: {
                    Text("DESIGNED FOR THE GRIND. DATA STORED LOCALLY.")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(p.faint)
                }
                .buttonStyle(.plain).focusable(false)
                .help("Change accent color (T)")

                Button { state.showShortcuts = true } label: {
                    Text("[ ? ]")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(p.muted)
                }
                .buttonStyle(.plain).focusable(false)
                .help("Keyboard shortcuts")
                Spacer()
            }
        }
    }
}

struct ShortcutsView: View {
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme

    private let global: [(String, String)] = [
        ("Space / ↩", "Log today"),
        ("← →", "Previous / next year"),
        ("T", "Change accent color"),
        ("G", "Toggle goal / intensity view"),
        ("⇧ I", "Import data from file"),
        ("⇧ E", "Copy data to clipboard"),
        ("⌘ L", "Log today (from anywhere)"),
        ("⌘ ,", "Settings"),
        ("?", "Show shortcuts"),
    ]

    private let editor: [(String, String)] = [
        ("↑ ↓", "Adjust hours by 0.5"),
        ("Space", "Toggle shipped"),
        ("↩", "Save entry"),
        ("Esc", "Close"),
        ("⌘-click", "Open a shipped day's note"),
    ]

    var body: some View {
        let p = Palette(scheme)
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Keyboard Shortcuts")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(p.text)
                Spacer()
                Button { state.showShortcuts = false } label: {
                    Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(p.text)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            }
            section("Global", rows: global, p: p)
            section("Day editor", rows: editor, p: p)
        }
        .padding(26)
        .frame(width: 400)
        .background(p.background)
    }

    @ViewBuilder
    private func section(_ title: String, rows: [(String, String)], p: Palette) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Caps(title, size: 10)
            ForEach(rows, id: \.1) { row in
                HStack {
                    Text(row.0)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(p.text)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 3).fill(p.surface))
                        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(p.partial, lineWidth: 1))
                    Spacer()
                    Text(row.1)
                        .font(.system(size: 12))
                        .foregroundStyle(p.muted)
                }
            }
        }
    }
}
