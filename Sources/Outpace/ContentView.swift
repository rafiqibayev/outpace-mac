import AppKit
import SwiftUI

struct ContentView: View {
    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme
    @State private var chrome = TrafficLightMetrics()

    static let minWidth: CGFloat = 560

    var body: some View {
        let p = Palette(scheme)

        GeometryReader { geo in
            let windowWidth = max(geo.size.width, ContentView.minWidth)
            let hPad: CGFloat = windowWidth < 760 ? 18 : 34
            let contentWidth = windowWidth - hPad * 2

            // The Input/Hours/Output fields stay in the top bar while they actually fit.
            let fieldsInBar = windowWidth >= TopBar.widthNeeded(
                leadingInset: chrome.leadingInset,
                modeSwitchWidth: state.modeSwitchWidth,
                config: store.config
            )

            VStack(spacing: 0) {
                TopBar(metrics: chrome, showFields: fieldsInBar)

                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 0) {
                        if !fieldsInBar {
                            HeaderView(width: contentWidth)
                        }

                        StatsView(width: contentWidth)

                        Rectangle().fill(p.border).frame(height: 1)

                        legendRow(p: p)
                            .frame(width: contentWidth, alignment: .leading)
                            .padding(.top, 28)
                            .padding(.bottom, 18)

                        YearGridView(width: contentWidth)

                        GridHint()
                            .frame(width: contentWidth)
                            .padding(.top, 14)

                        Rectangle().fill(p.border).frame(height: 1).padding(.top, 34).padding(.bottom, 40)

                        TrajectoryChartView()
                            .frame(width: contentWidth)

                        footer(p: p)
                            .frame(width: contentWidth)
                            .padding(.top, 56)
                    }
                    .frame(width: contentWidth, alignment: .leading)
                    .padding(.horizontal, hPad)
                    .padding(.bottom, 32)
                }
                .scrollIndicators(.never)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(
            p.background
                .contentShape(Rectangle())
                .onTapGesture { NSApp.keyWindow?.makeFirstResponder(nil) }
        )
        .background(WindowConfigurator(barHeight: TopBar.height, metrics: $chrome))
        .overlay { modalLayer(p: p) }
        .overlay(alignment: .bottom) {
            if let message = state.toast {
                Text(message.uppercased())
                    .font(Mono.font(11, .bold))
                    .tracking(1)
                    .foregroundStyle(p.inkText)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(p.ink)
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
        return HStack(alignment: .center, spacing: 16) {
            legendItems(p: p, theme: theme)
            Spacer(minLength: 0)
            yearSwitcher(p: p)
        }
    }

    private func yearSwitcher(p: Palette) -> some View {
        HStack(spacing: 6) {
            Button { state.year -= 1 } label: {
                Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(IconButtonStyle(size: 26))
            .focusable(false)
            .help("Previous year (←)")

            Text(String(state.year))
                .font(Mono.font(15, .bold))
                .foregroundStyle(p.text)
                .onTapGesture(count: 2) { state.year = Day.currentYear }
                .help("Double-click to jump to this year")

            Button { state.year += 1 } label: {
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(IconButtonStyle(size: 26))
            .focusable(false)
            .help("Next year (→)")
        }
    }

    private func legendItems(p: Palette, theme: Color) -> some View {
        FlowLayout(spacing: 22, lineSpacing: 10) {
            legendItem(swatch: AnyView(
                Rectangle().fill(p.void)
                    .overlay(Rectangle().strokeBorder(p.field, lineWidth: 1))
            ), text: "Void", color: p.muted)

            if store.config.viewMode == .goal {
                legendItem(swatch: AnyView(Rectangle().fill(p.ink)), text: "Success (goal met)", color: p.text)
            } else {
                HStack(spacing: 8) {
                    Caps("Relative intensity", size: 10, color: p.muted)
                    HStack(spacing: 2) {
                        ForEach([0.2, 0.4, 0.6, 0.8, 1.0], id: \.self) { o in
                            Rectangle().fill(p.ink.opacity(o)).frame(width: 12, height: 12)
                        }
                    }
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
        VStack(spacing: 24) {
            Rectangle().fill(p.border).frame(height: 1)
            HStack(spacing: 16) {
                Button {
                    store.config.theme = store.config.theme.next
                } label: {
                    Text("DESIGNED FOR THE GRIND. DATA STORED LOCALLY.")
                        .font(Mono.font(10, .bold))
                        .tracking(1.5)
                        .foregroundStyle(p.faint)
                }
                .buttonStyle(PlainPointerButtonStyle()).focusable(false)
                .help("Change accent color (T)")

                Button { state.showShortcuts = true } label: {
                    Text("[ ? ]")
                        .font(Mono.font(10, .bold))
                        .tracking(1.5)
                        .foregroundStyle(p.muted)
                }
                .buttonStyle(PlainPointerButtonStyle()).focusable(false)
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
        ("⇧⌘N", "Show / hide day numbers"),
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
                .buttonStyle(IconButtonStyle(size: 24))
                .focusable(false)
            }
            section("Global", rows: global, p: p)
            section("Day editor", rows: editor, p: p)
        }
        .padding(26)
        .frame(width: 400)
        .brutalBox(p, shadow: 4)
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
                        .background(RoundedRectangle(cornerRadius: 2).fill(p.surface))
                    Spacer()
                    Text(row.1)
                        .font(Mono.font(11, .medium))
                        .foregroundStyle(p.muted)
                }
            }
        }
    }
}
