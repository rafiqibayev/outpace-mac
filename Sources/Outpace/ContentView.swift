import AppKit
import SwiftUI

struct ContentView: View {
    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme
    @State private var hovered: Date?
    @State private var chrome = TrafficLightMetrics()

    static let minWidth: CGFloat = 560

    var body: some View {
        let p = Palette(scheme)

        GeometryReader { geo in
            let windowWidth = max(geo.size.width, ContentView.minWidth)
            let hPad: CGFloat = windowWidth < 760 ? 18 : 34
            let contentWidth = windowWidth - hPad * 2

            VStack(spacing: 0) {
                TopBar(metrics: chrome, compact: windowWidth < 640)

                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 0) {
                        HeaderView(width: contentWidth)

                        StatsView(width: contentWidth)

                        Rectangle().fill(p.line).frame(height: 2)

                        legendRow(p: p)
                            .frame(width: contentWidth, alignment: .leading)
                            .padding(.top, 26)
                            .padding(.bottom, 16)

                        YearGridView(width: contentWidth, hovered: $hovered)

                        HoverReadout(date: hovered)
                            .frame(width: contentWidth)
                            .padding(.top, 14)

                        Rectangle().fill(p.line).frame(height: 2).padding(.vertical, 36)

                        TrajectoryChartView()
                            .frame(width: contentWidth)

                        footer(p: p)
                            .frame(width: contentWidth)
                            .padding(.top, 48)
                    }
                    .frame(width: contentWidth, alignment: .leading)
                    .padding(.horizontal, hPad)
                    .padding(.bottom, 32)
                }
                .scrollIndicators(.automatic)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(
            p.background
                .contentShape(Rectangle())
                .onTapGesture { NSApp.keyWindow?.makeFirstResponder(nil) }
        )
        .background(WindowConfigurator(metrics: $chrome))
        .overlay { modalLayer(p: p) }
        .overlay(alignment: .bottom) {
            if let message = state.toast {
                Text(message.uppercased())
                    .font(Mono.font(11, .bold))
                    .tracking(1)
                    .foregroundStyle(p.text)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .brutalBox(p)
                    .padding(.bottom, 26)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .ignoresSafeArea()
        .frame(minWidth: ContentView.minWidth, minHeight: 520)
        .font(Mono.font(13))
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                NSApp.keyWindow?.makeFirstResponder(nil)
            }
        }
    }

    // MARK: Modals (drawn inside the window, like the web app)

    @ViewBuilder
    private func modalLayer(p: Palette) -> some View {
        if let day = state.editing {
            ZStack {
                p.background.opacity(0.82)
                    .contentShape(Rectangle())
                    .onTapGesture { state.editing = nil }
                EditDayView(day: day)
                    .id(day.id)
            }
            .transition(.opacity)
        } else if state.showShortcuts {
            ZStack {
                p.background.opacity(0.82)
                    .contentShape(Rectangle())
                    .onTapGesture { state.showShortcuts = false }
                ShortcutsView()
            }
            .transition(.opacity)
        }
    }

    // MARK: Legend

    private func legendRow(p: Palette) -> some View {
        let theme = store.config.theme.color
        return FlowLayout(spacing: 22, lineSpacing: 10) {
            legendItem(swatch: AnyView(
                Rectangle().fill(p.void)
                    .overlay(Rectangle().strokeBorder(p.faint, lineWidth: 1))
            ), text: "Void", color: p.muted)

            if store.config.viewMode == .goal {
                legendItem(swatch: AnyView(Rectangle().fill(p.partial)), text: "Under goal", color: p.muted)
                legendItem(swatch: AnyView(Rectangle().fill(p.ink)), text: "Goal met", color: p.text)
            } else {
                HStack(spacing: 8) {
                    Caps("Intensity", size: 10, color: p.muted)
                    HStack(spacing: 2) {
                        ForEach([0.2, 0.4, 0.6, 0.8, 1.0], id: \.self) { o in
                            Rectangle().fill(p.ink.opacity(o)).frame(width: 12, height: 12)
                        }
                    }
                    Caps("×1 → ×4 goal", size: 9, color: p.faint)
                }
            }

            legendItem(swatch: AnyView(Rectangle().fill(theme)), text: "Shipped", color: theme)
        }
    }

    private func legendItem(swatch: AnyView, text: String, color: Color) -> some View {
        HStack(spacing: 8) {
            swatch.frame(width: 12, height: 12)
            Caps(text, size: 10, color: color)
        }
    }

    // MARK: Footer

    private func footer(p: Palette) -> some View {
        VStack(spacing: 22) {
            Rectangle().fill(p.border).frame(height: 2)
            FlowLayout(spacing: 16, lineSpacing: 8) {
                Button {
                    store.config.theme = store.config.theme.next
                } label: {
                    Text("DESIGNED FOR THE GRIND. DATA STORED LOCALLY.")
                        .font(Mono.font(10, .bold))
                        .tracking(1.5)
                        .foregroundStyle(p.faint)
                }
                .buttonStyle(.plain).focusable(false)
                .help("Change accent color (T)")

                Button { state.showShortcuts = true } label: {
                    Text("[ ? ]")
                        .font(Mono.font(10, .bold))
                        .tracking(1.5)
                        .foregroundStyle(p.muted)
                }
                .buttonStyle(.plain).focusable(false)
                .help("Keyboard shortcuts")
            }
        }
    }
}

struct ShortcutsView: View {
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme

    private let global: [(String, String)] = [
        ("SPACE", "Log today"),
        ("← →", "Previous / next year"),
        ("T", "Change accent color"),
        ("G", "Goal / intensity view"),
        ("⇧I", "Import data from file"),
        ("⇧E", "Copy data to clipboard"),
        ("⌘L", "Log today (anywhere)"),
        ("⌘,", "Settings"),
        ("?", "Show shortcuts"),
    ]

    private let editor: [(String, String)] = [
        ("↑ ↓", "Hours ±0.5"),
        ("SPACE", "Toggle shipped"),
        ("↩", "Save entry"),
        ("ESC", "Close"),
        ("⌘CLICK", "Edit a shipped day's note"),
    ]

    var body: some View {
        let p = Palette(scheme)
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("KEYBOARD SHORTCUTS")
                    .font(Mono.font(16, .heavy))
                    .foregroundStyle(p.text)
                Spacer()
                Button { state.showShortcuts = false } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .heavy))
                        .frame(width: 14, height: 14)
                }
                .buttonStyle(BrutalButtonStyle(compact: true))
                .focusable(false)
            }
            section("Global", rows: global, p: p)
            section("Day editor", rows: editor, p: p)
        }
        .padding(26)
        .frame(width: 400)
        .brutalBox(p, shadow: 6)
    }

    private func section(_ title: String, rows: [(String, String)], p: Palette) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Caps(title, size: 10)
            ForEach(rows, id: \.1) { row in
                HStack {
                    Text(row.0)
                        .font(Mono.font(10, .heavy))
                        .foregroundStyle(p.text)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .overlay(Rectangle().strokeBorder(p.line, lineWidth: 2))
                    Spacer()
                    Text(row.1)
                        .font(Mono.font(11, .medium))
                        .foregroundStyle(p.muted)
                }
            }
        }
    }
}
