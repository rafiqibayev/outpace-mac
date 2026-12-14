import SwiftUI

struct EditDayView: View {
    let day: EditingDay

    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme
    @FocusState private var focus: Field?
    @State private var hoursText = ""

    enum Field: Hashable { case hours, note }

    private var entry: DailyEntry { store.entry(day.id) }

    var body: some View {
        let p = Palette(scheme)
        let theme = store.config.theme.color
        let met = entry.hours > 0 && entry.hours >= store.config.dailyGoal

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(Day.long(day.date))
                    .font(.system(size: 21, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(p.text)
                Spacer()
                Button { close() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(p.text)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusable(false)
            }
            .padding(.bottom, 24)

            // INPUT
            HStack {
                Caps("\(store.config.inputLabel) (hours)")
                Spacer()
                Caps(met ? "✓ goal met" : "goal \(Fmt.hours(store.config.dailyGoal))h",
                     size: 9,
                     color: met ? p.text : p.faint)
            }
            .padding(.bottom, 12)

            HStack(spacing: 16) {
                SquareIconButton(systemImage: "minus") { store.adjustHours(day.id, by: -0.5) }
                TextField("0", text: $hoursText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 34, weight: .bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(p.text)
                    .focused($focus, equals: .hours)
                    .frame(maxWidth: .infinity)
                SquareIconButton(systemImage: "plus") { store.adjustHours(day.id, by: 0.5) }
            }

            Rectangle().fill(p.border).frame(height: 1).padding(.vertical, 22)

            // OUTPUT
            Button {
                store.toggleOutput(day.id)
            } label: {
                HStack(spacing: 14) {
                    ZStack {
                        Rectangle().fill(entry.output ? theme : Color.clear)
                        Rectangle().strokeBorder(theme, lineWidth: 2)
                        if entry.output {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .heavy))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(width: 22, height: 22)
                    Text(store.config.outputLabel.uppercased())
                        .font(.system(size: 13, weight: .bold))
                        .tracking(1.5)
                        .foregroundStyle(theme)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusable(false)

            if entry.output {
                VStack(spacing: 4) {
                    TextField("What did you ship? (Optional)", text: noteBinding)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .foregroundStyle(p.text)
                        .focused($focus, equals: .note)
                    Rectangle().fill(focus == .note ? p.strongBorder : p.faint).frame(height: 1)
                }
                .padding(.top, 14)
            }

            HStack(alignment: .center) {
                Text("↑↓ hours · space ships · ↩ saves")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(p.faint)
                Spacer()
                Button("Save Entry") { close() }
                    .buttonStyle(PrimaryButtonStyle())
                    .focusable(false)
            }
            .padding(.top, 34)
        }
        .padding(26)
        .frame(width: 400)
        .background(p.background)
        .onAppear {
            hoursText = Fmt.hours(entry.hours)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                focus = (day.focusNote && entry.output) ? .note : .hours
            }
        }
        .onChange(of: focus) { _, f in
            state.noteFocused = (f == .note)
        }
        .onChange(of: hoursText) { _, text in
            if let v = parse(text), v != entry.hours {
                store.setHours(day.id, v)
            }
        }
        .onChange(of: entry.hours) { _, h in
            if parse(hoursText) != h { hoursText = Fmt.hours(h) }
        }
        .onChange(of: entry.output) { _, shipped in
            if shipped { focus = .note }
        }
        .onDisappear { state.noteFocused = false }
    }

    private var noteBinding: Binding<String> {
        Binding(
            get: { store.entry(day.id).note ?? "" },
            set: { store.setNote(day.id, $0) }
        )
    }

    private func parse(_ text: String) -> Double? {
        let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        if t.isEmpty { return 0 }
        guard let v = Double(t) else { return nil }
        return min(24, max(0, v))
    }

    private func close() {
        state.editing = nil
    }
}
