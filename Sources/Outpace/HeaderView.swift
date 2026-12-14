import SwiftUI

/// Input / Hours / Output fields shown below the top bar when they don't fit in it.
/// Right-aligned, so they sit under their usual spot.
struct HeaderView: View {
    let width: CGFloat

    var body: some View {
        FlowLayout(spacing: 12, lineSpacing: 18, alignment: .trailing) {
            FieldRow.Input()
            FieldRow.Hours()
            FieldRow.Output()
        }
        .frame(width: width, alignment: .trailing)
        .padding(.top, 16)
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

/// Input / Hours / Output fields.
struct FieldRow: View {
    static let spacing: CGFloat = 12
    static let hoursWidth: CGFloat = 72

    var body: some View {
        HStack(spacing: FieldRow.spacing) {
            Input()
            Hours()
            Output()
        }
    }

    /// Exact width of the row for the given labels (all field widths are fixed).
    static func totalWidth(_ config: AppConfig) -> CGFloat {
        textWidth(config.inputLabel) + hoursWidth + textWidth(config.outputLabel) + spacing * 2
    }

    static func textWidth(_ text: String) -> CGFloat {
        min(240, max(108, CGFloat(text.count) * 8.2 + 34))
    }

    struct Input: View {
        @ObservedObject private var store = TrackerStore.shared
        var body: some View {
            CaptionedField(caption: "Input", width: FieldRow.textWidth(store.config.inputLabel)) {
                TextField("", text: Binding(
                    get: { store.config.inputLabel },
                    set: { store.config.inputLabel = String($0.prefix(30)) }
                ))
            }
        }
    }

    struct Hours: View {
        @ObservedObject private var store = TrackerStore.shared
        var body: some View {
            CaptionedField(caption: "Hours", width: FieldRow.hoursWidth) {
                TextField("", value: Binding(
                    get: { store.config.dailyGoal },
                    set: { store.config.dailyGoal = min(24, max(0.1, $0)) }
                ), format: .number)
            }
            .help("Daily goal in hours")
        }
    }

    struct Output: View {
        @ObservedObject private var store = TrackerStore.shared
        var body: some View {
            CaptionedField(caption: "Output", tint: store.config.theme.color,
                           width: FieldRow.textWidth(store.config.outputLabel)) {
                TextField("", text: Binding(
                    get: { store.config.outputLabel },
                    set: { store.config.outputLabel = String($0.prefix(30)) }
                ))
            }
        }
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
