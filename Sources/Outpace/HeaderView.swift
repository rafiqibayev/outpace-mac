import SwiftUI

struct HeaderView: View {
    @ObservedObject private var store = TrackerStore.shared
    @AppStorage(Appearance.storageKey) private var appearanceRaw = Appearance.system.rawValue
    @Environment(\.colorScheme) private var scheme
    @Namespace private var modeNamespace

    var body: some View {
        let p = Palette(scheme)
        let theme = store.config.theme

        HStack(alignment: .center, spacing: 14) {
            HStack(spacing: 10) {
                Button { DataTransfer.importFromFile() } label: {
                    LogoView(theme: theme).frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .help("Import data from a JSON file")

                Button { DataTransfer.copyToClipboard() } label: {
                    Text("OUTPACE")
                        .font(.system(size: 28, weight: .heavy))
                        .tracking(-1.2)
                        .foregroundStyle(p.text)
                }
                .buttonStyle(.plain)
                .help("Copy your data to the clipboard")
            }

            Spacer(minLength: 20)

            modePicker(p: p, theme: theme)

            CaptionedField(caption: "Input", width: fieldWidth(store.config.inputLabel)) {
                TextField("", text: limited(\.inputLabel))
            }

            CaptionedField(caption: "Hours", width: 72) {
                TextField("", value: goalBinding, format: .number)
            }
            .help("Daily goal in hours")

            CaptionedField(caption: "Output", tint: theme.color, width: fieldWidth(store.config.outputLabel)) {
                TextField("", text: limited(\.outputLabel))
                    .foregroundStyle(theme.color)
            }

            Button {
                Appearance.set(Appearance.current.next)
                appearanceRaw = Appearance.current.rawValue
            } label: {
                Image(systemName: (Appearance(rawValue: appearanceRaw) ?? .system).symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(p.muted)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusable(false)
            .help("Appearance: \((Appearance(rawValue: appearanceRaw) ?? .system).rawValue.capitalized)")
        }
        .padding(.vertical, 26)
    }

    private func fieldWidth(_ text: String) -> CGFloat {
        min(260, max(110, CGFloat(text.count) * 8.5 + 34))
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

    @ViewBuilder
    private func modePicker(p: Palette, theme: ThemeColor) -> some View {
        HStack(spacing: 0) {
            ForEach(ViewMode.allCases, id: \.self) { mode in
                let selected = store.config.viewMode == mode
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        store.config.viewMode = mode
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: mode == .goal ? "target" : "bolt.fill")
                            .font(.system(size: 9, weight: .bold))
                        Text(mode == .goal ? "GOAL" : "INTENSITY")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.5)
                    }
                    .foregroundStyle(selected ? theme.color : p.muted)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(theme.color.opacity(0.09))
                                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(theme.color.opacity(0.3), lineWidth: 1))
                                .matchedGeometryEffect(id: "mode", in: modeNamespace)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusable(false)
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 4).fill(p.surface))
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
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(width: width)
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(tint ?? p.border, lineWidth: 2))
            .overlay(alignment: .top) {
                Text(caption.uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(tint?.opacity(0.8) ?? p.muted)
                    .padding(.horizontal, 4)
                    .background(p.background)
                    .offset(y: -6)
            }
    }
}
