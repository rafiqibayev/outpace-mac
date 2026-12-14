import SwiftUI

/// Goal/Intensity switch + Input / Hours / Output fields, styled like the web app's header.
/// Lives in the top bar on wide windows and in `HeaderView` (below it) on narrow ones.
struct ConfigControls: View {
    var body: some View {
        HStack(spacing: 14) {
            ModeSwitch()
            FieldRow()
        }
    }
}

/// Narrow-window version: the same controls, wrapping onto new lines as needed.
struct HeaderView: View {
    let width: CGFloat

    var body: some View {
        FlowLayout(spacing: 14, lineSpacing: 18) {
            ModeSwitch()
            FieldRow()
        }
        .frame(width: width, alignment: .leading)
        .padding(.top, 14)
        .padding(.bottom, 4)
    }
}

/// Segmented Goal / Intensity switch with a sliding, accent-tinted selection.
struct ModeSwitch: View {
    @ObservedObject private var store = TrackerStore.shared
    @Environment(\.colorScheme) private var scheme
    @Namespace private var ns

    var body: some View {
        let p = Palette(scheme)
        let theme = store.config.theme.color

        HStack(spacing: 0) {
            ForEach(ViewMode.allCases, id: \.self) { mode in
                let selected = store.config.viewMode == mode
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                        store.config.viewMode = mode
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: mode == .goal ? "target" : "bolt")
                            .font(.system(size: 10, weight: .semibold))
                        Text(mode == .goal ? "GOAL" : "INTENSITY")
                            .font(Mono.font(10, .bold))
                            .tracking(1.6)
                    }
                    .foregroundStyle(selected ? theme : p.muted)
                    .padding(.horizontal, 14)
                    .frame(height: 30)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(theme.opacity(0.09))
                                .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(theme.opacity(0.28), lineWidth: 1))
                                .matchedGeometryEffect(id: "selection", in: ns)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlainPointerButtonStyle())
                .focusable(false)
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 3).fill(p.surface))
        .help("Goal: did you hit your daily hours? Intensity: how far past them you went. (G)")
    }
}

private struct FieldRow: View {
    @ObservedObject private var store = TrackerStore.shared

    var body: some View {
        let theme = store.config.theme.color
        HStack(spacing: 12) {
            CaptionedField(caption: "Input", width: textWidth(store.config.inputLabel)) {
                TextField("", text: limited(\.inputLabel))
            }
            CaptionedField(caption: "Hours", width: 72) {
                TextField("", value: goalBinding, format: .number)
            }
            .help("Daily goal in hours")
            CaptionedField(caption: "Output", tint: theme, width: textWidth(store.config.outputLabel)) {
                TextField("", text: limited(\.outputLabel))
            }
        }
    }

    private func textWidth(_ text: String) -> CGFloat {
        min(240, max(108, CGFloat(text.count) * 8.2 + 34))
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
}

/// Web-style field: thin outline with a small caption centered on the top edge.
struct CaptionedField<Content: View>: View {
    let caption: String
    var tint: Color? = nil
    var width: CGFloat
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var scheme
    @FocusState private var focused: Bool

    var body: some View {
        let p = Palette(scheme)
        let outline = tint ?? (focused ? p.line : p.field)
        content()
            .focused($focused)
            .textFieldStyle(.plain)
            .multilineTextAlignment(.center)
            .font(Mono.font(13, tint == nil ? .medium : .bold))
            .foregroundStyle(tint ?? p.text)
            .padding(.horizontal, 10)
            .frame(width: width, height: 36)
            .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(outline, lineWidth: 2))
            .overlay(alignment: .top) {
                Text(caption.uppercased())
                    .font(Mono.font(8.5, .bold))
                    .tracking(1)
                    .foregroundStyle(tint?.opacity(0.75) ?? p.muted)
                    .padding(.horizontal, 5)
                    .background(p.background)
                    .offset(y: -6)
                    .allowsHitTesting(false)
            }
    }
}
