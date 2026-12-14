import SwiftUI

/// Tracking setup: view mode + input / goal / output labels. Wraps on narrow windows.
struct HeaderView: View {
    let width: CGFloat

    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        let theme = store.config.theme

        FlowLayout(spacing: 14, lineSpacing: 16) {
            modePicker(p: p)

            CaptionedField(caption: "Input", width: fieldWidth(store.config.inputLabel)) {
                TextField("", text: limited(\.inputLabel))
            }

            CaptionedField(caption: "Goal (h)", width: 84) {
                TextField("", value: goalBinding, format: .number)
            }
            .help("Daily goal in hours")

            CaptionedField(caption: "Output", tint: theme.color, width: fieldWidth(store.config.outputLabel)) {
                TextField("", text: limited(\.outputLabel))
                    .foregroundStyle(theme.color)
            }

            Button {
                state.editToday()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus").font(.system(size: 10, weight: .heavy))
                    Text("Log today")
                }
            }
            .buttonStyle(BrutalButtonStyle(filled: true))
            .focusable(false)
            .help("Log today (Space / ⌘L)")
        }
        .frame(width: width, alignment: .leading)
        .padding(.top, 26)
        .padding(.bottom, 6)
    }

    private func fieldWidth(_ text: String) -> CGFloat {
        min(max(120, CGFloat(text.count) * 8.4 + 40), min(280, width))
    }

    private func limited(_ keyPath: WritableKeyPath<AppConfig, String>) -> Binding<String> {
        Binding(
            get: { store.config[keyPath: keyPath] },
            set: { store.config[keyPath: keyPath] = String($0.prefix(30)) }
        )
    }

    private var goalBinding: Binding<Double> {
        Binding(
            get: { store.config.dailyGoal },
            set: { store.config.dailyGoal = min(24, max(0.1, $0)) }
        )
    }

    private func modePicker(p: Palette) -> some View {
        HStack(spacing: 0) {
            ForEach(ViewMode.allCases, id: \.self) { mode in
                let selected = store.config.viewMode == mode
                Button {
                    store.config.viewMode = mode
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: mode == .goal ? "target" : "bolt.fill")
                            .font(.system(size: 9, weight: .heavy))
                        Text(mode == .goal ? "GOAL" : "INTENSITY")
                            .font(Mono.font(11, .bold))
                            .tracking(1)
                    }
                    .foregroundStyle(selected ? p.inkText : p.text)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(selected ? p.ink : p.background)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusable(false)

                if mode == .goal {
                    Rectangle().fill(p.line).frame(width: 2, height: 34)
                }
            }
        }
        .brutalBox(p, shadow: 3)
        .help("Goal: did you hit your daily hours? Intensity: how far past them you went. (G)")
    }
}

/// Bordered text field with a small caption sitting on the border.
struct CaptionedField<Content: View>: View {
    let caption: String
    var tint: Color? = nil
    var width: CGFloat
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        content()
            .textFieldStyle(.plain)
            .multilineTextAlignment(.center)
            .font(Mono.font(13, .bold))
            .padding(.horizontal, 10)
            .frame(width: width, height: 34)
            .brutalBox(p, border: tint, shadow: 3)
            .overlay(alignment: .topLeading) {
                Text(caption.uppercased())
                    .font(Mono.font(9, .heavy))
                    .tracking(1)
                    .foregroundStyle(tint ?? p.text)
                    .padding(.horizontal, 4)
                    .background(p.background)
                    .offset(x: 8, y: -7)
            }
    }
}
