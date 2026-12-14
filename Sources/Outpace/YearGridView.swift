import AppKit
import SwiftUI

/// GitHub-style year grid: one column per week, Monday at the top.
struct YearGridView: View {
    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @Binding var hovered: Date?
    @State private var width: CGFloat = 1100
    @Environment(\.colorScheme) private var scheme

    private let spacing: CGFloat = 3
    private let labelWidth: CGFloat = 16

    var body: some View {
        let weeks = Day.gridWeeks(year: state.year)
        let columns = CGFloat(max(weeks.count, 1))
        let available = width - labelWidth - 8
        let cell = max(9, floor((available - spacing * (columns - 1)) / columns))
        let p = Palette(scheme)
        let today = Day.today
        let config = store.config

        HStack(alignment: .top, spacing: 8) {
            VStack(spacing: spacing) {
                ForEach(Array(["M", "T", "W", "T", "F", "S", "S"].enumerated()), id: \.offset) { _, d in
                    Text(d)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(p.faint)
                        .frame(width: labelWidth, height: cell)
                }
            }

            HStack(spacing: spacing) {
                ForEach(weeks, id: \.first) { week in
                    VStack(spacing: spacing) {
                        ForEach(week, id: \.self) { date in
                            let key = Day.key(date)
                            DayCellView(
                                date: date,
                                entry: store.data[key],
                                inYear: Day.year(of: date) == state.year,
                                isToday: date == today,
                                config: config,
                                size: cell,
                                palette: p,
                                onTap: { cmd in
                                    NSApp.keyWindow?.makeFirstResponder(nil)
                                    let shipped = store.entry(key).output
                                    state.edit(date, focusNote: cmd && shipped)
                                },
                                onHover: { inside in
                                    if inside { hovered = date } else if hovered == date { hovered = nil }
                                }
                            )
                            .frame(width: cell, height: cell)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { width = geo.size.width }
                    .onChange(of: geo.size.width) { _, w in width = w }
            }
        )
    }
}

struct DayCellView: View {
    let date: Date
    let entry: DailyEntry?
    let inYear: Bool
    let isToday: Bool
    let config: AppConfig
    let size: CGFloat
    let palette: Palette
    let onTap: (_ commandKey: Bool) -> Void
    let onHover: (Bool) -> Void

    @State private var isHovering = false
    @State private var pulse = false

    var body: some View {
        if !inYear {
            Color.clear
        } else {
            cell
        }
    }

    private var hours: Double { entry?.hours ?? 0 }
    private var shipped: Bool { entry?.output ?? false }
    private var isEmpty: Bool { hours == 0 && !shipped }

    /// 0 when not in intensity mode
    private var intensity: Double {
        guard !shipped, hours > 0, config.viewMode == .intensity else { return 0 }
        let goal = config.dailyGoal > 0 ? config.dailyGoal : 1
        if hours < goal { return 0.2 }
        if hours < goal * 2 { return 0.4 }
        if hours < goal * 3 { return 0.6 }
        if hours < goal * 4 { return 0.8 }
        return 1
    }

    private var fill: Color {
        if shipped { return config.theme.color }
        if hours > 0 && config.viewMode == .goal {
            return hours >= config.dailyGoal ? palette.ink : palette.partial
        }
        return palette.void
    }

    private var textColor: Color {
        if shipped { return .white }
        if config.viewMode == .goal && hours > 0 {
            return hours >= config.dailyGoal ? palette.inkText : palette.muted
        }
        if intensity > 0 { return intensity > 0.5 ? palette.inkText : palette.text.opacity(0.7) }
        return palette.faint
    }

    private var isFirstOfMonth: Bool { Day.dayOfMonth(date) == 1 }

    private var label: String {
        isFirstOfMonth ? Day.monthAbbrev(date) : "\(Day.dayOfMonth(date))"
    }

    private var cell: some View {
        let corner: CGFloat = size > 14 ? 3 : 2
        let bold = shipped || hours > 0 || isToday || isFirstOfMonth
        return ZStack {
            RoundedRectangle(cornerRadius: corner).fill(fill)
            if intensity > 0 {
                RoundedRectangle(cornerRadius: corner).fill(palette.ink.opacity(intensity))
            }
            if size >= 15 {
                Text(label)
                    .font(.system(size: isFirstOfMonth ? size * 0.32 : size * 0.42, weight: bold ? .bold : .medium))
                    .tracking(-0.3)
                    .foregroundStyle(textColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(1)
            }
            if isToday {
                RoundedRectangle(cornerRadius: corner)
                    .strokeBorder(
                        config.theme.color.opacity(isEmpty ? (pulse ? 0.95 : 0.3) : 0.5),
                        lineWidth: 2
                    )
            }
        }
        .brightness(isHovering ? (palette.dark ? 0.08 : -0.06) : 0)
        .scaleEffect(isHovering ? 1.12 : 1)
        .zIndex(isHovering ? 1 : 0)
        .animation(.easeOut(duration: 0.12), value: isHovering)
        .contentShape(Rectangle())
        .onHover { inside in
            isHovering = inside
            onHover(inside)
            if inside { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
        }
        .onTapGesture {
            onTap(NSEvent.modifierFlags.contains(.command))
        }
        .onAppear {
            if isToday {
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
            }
        }
    }
}

/// One-line readout under the grid (replaces the web tooltip).
struct HoverReadout: View {
    let date: Date?
    @ObservedObject private var store = TrackerStore.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        let theme = store.config.theme.color

        HStack(spacing: 12) {
            if let date {
                let e = store.entry(Day.key(date))
                Text(Day.short(date).uppercased())
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(p.muted)

                status(e, p: p, theme: theme)

                Text("\(Fmt.hours(e.hours))h")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(p.text)
                + Text("  \(store.config.inputLabel.uppercased())")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(p.muted)

                if e.output, let note = e.note, !note.isEmpty {
                    Text("“\(note)”")
                        .font(.system(size: 12).italic())
                        .foregroundStyle(p.text.opacity(0.8))
                        .padding(.leading, 8)
                        .overlay(alignment: .leading) { Rectangle().fill(theme).frame(width: 2) }
                        .lineLimit(1)
                }
            } else {
                Text("Click a day to log it · ⌘-click a shipped day to edit its note · Space/Return logs today")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(p.faint)
            }
            Spacer()
        }
        .frame(height: 22)
    }

    @ViewBuilder
    private func status(_ e: DailyEntry, p: Palette, theme: Color) -> some View {
        let (text, color): (String, Color) = {
            if e.output { return ("⚡ SHIPPED", theme) }
            if e.hours > 0 && e.hours >= store.config.dailyGoal { return ("✓ GOAL MET", p.text) }
            if e.hours > 4 { return ("🔥 HIGH INTENSITY", .orange) }
            if e.hours > 0 { return ("🔨 BUILDING…", Color(hex: 0x60A5FA)) }
            return ("VOID", p.muted)
        }()
        Text(text)
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .foregroundStyle(color)
    }
}
