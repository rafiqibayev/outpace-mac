import AppKit
import SwiftUI

/// Year grid. Wide windows: GitHub-style (one column per week, Monday on top).
/// Narrow windows: calendar-style rows of weeks, so it never overflows.
struct YearGridView: View {
    let width: CGFloat
    @Binding var hovered: Date?

    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme

    private let labelWidth: CGFloat = 14
    private let labelGap: CGFloat = 6
    private static let weekdays = ["M", "T", "W", "T", "F", "S", "S"]

    var body: some View {
        let weeks = Day.gridWeeks(year: state.year)
        let p = Palette(scheme)

        // Horizontal layout if each cell can be at least 12pt wide.
        let columns = CGFloat(max(weeks.count, 1))
        let hSpacing: CGFloat = width > 1200 ? 3 : 2
        let hCell = floor((width - labelWidth - labelGap - hSpacing * (columns - 1)) / columns)

        Group {
            if hCell >= 12 {
                horizontal(weeks: weeks, cell: hCell, spacing: hSpacing, p: p)
            } else {
                vertical(weeks: weeks, p: p)
            }
        }
        .frame(width: width, alignment: .leading)
    }

    private func horizontal(weeks: [[Date]], cell: CGFloat, spacing: CGFloat, p: Palette) -> some View {
        HStack(alignment: .top, spacing: labelGap) {
            VStack(spacing: spacing) {
                ForEach(0..<7, id: \.self) { i in
                    Text(Self.weekdays[i])
                        .font(Mono.font(9, .bold))
                        .foregroundStyle(p.faint)
                        .frame(width: labelWidth, height: cell)
                }
            }
            HStack(spacing: spacing) {
                ForEach(weeks, id: \.first) { week in
                    VStack(spacing: spacing) {
                        ForEach(week, id: \.self) { date in
                            cellView(date, size: cell, p: p)
                        }
                    }
                }
            }
        }
    }

    private func vertical(weeks: [[Date]], p: Palette) -> some View {
        // Two weeks per row when there's room, else one.
        let perRow = width >= 440 ? 2 : 1
        let columns = CGFloat(7 * perRow)
        let spacing: CGFloat = 3
        let cell = max(10, min(46, floor((width - spacing * (columns - 1)) / columns)))
        let rows: [[Date]] = stride(from: 0, to: weeks.count, by: perRow).map { i in
            Array(weeks[i..<min(i + perRow, weeks.count)].joined())
        }

        return VStack(alignment: .leading, spacing: spacing) {
            HStack(spacing: spacing) {
                ForEach(0..<Int(columns), id: \.self) { i in
                    Text(Self.weekdays[i % 7])
                        .font(Mono.font(9, .bold))
                        .foregroundStyle(p.faint)
                        .frame(width: cell)
                }
            }
            .padding(.bottom, 4)
            ForEach(rows, id: \.first) { row in
                HStack(spacing: spacing) {
                    ForEach(row, id: \.self) { date in
                        cellView(date, size: cell, p: p)
                    }
                }
            }
        }
    }

    private func cellView(_ date: Date, size: CGFloat, p: Palette) -> some View {
        let key = Day.key(date)
        return DayCellView(
            date: date,
            entry: store.data[key],
            inYear: Day.year(of: date) == state.year,
            isToday: date == Day.today,
            config: store.config,
            size: size,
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
        .frame(width: size, height: size)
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
        let corner: CGFloat = 1
        let bold = shipped || hours > 0 || isToday || isFirstOfMonth
        return ZStack {
            RoundedRectangle(cornerRadius: corner).fill(fill)
            if intensity > 0 {
                RoundedRectangle(cornerRadius: corner).fill(palette.ink.opacity(intensity))
            }
            if size >= 15 {
                Text(label)
                    .font(Mono.font(min(13, isFirstOfMonth ? size * 0.3 : size * 0.4), bold ? .heavy : .medium))
                    .tracking(-0.5)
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
        .overlay {
            if isHovering {
                Rectangle().strokeBorder(palette.line, lineWidth: 2)
            }
        }
        .offset(x: isHovering ? -1 : 0, y: isHovering ? -1 : 0)
        .background {
            if isHovering { Rectangle().fill(palette.line).offset(x: 2, y: 2) }
        }
        .zIndex(isHovering ? 1 : 0)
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
                    .font(Mono.font(11, .bold))
                    .foregroundStyle(p.muted)

                status(e, p: p, theme: theme)

                Text("\(Fmt.hours(e.hours))h")
                    .font(Mono.font(13, .heavy))
                    .foregroundStyle(p.text)
                + Text("  \(store.config.inputLabel.uppercased())")
                    .font(Mono.font(10, .semibold))
                    .foregroundStyle(p.muted)

                if e.output, let note = e.note, !note.isEmpty {
                    Text("“\(note)”")
                        .font(Mono.font(12, italic: true))
                        .foregroundStyle(p.text.opacity(0.8))
                        .padding(.leading, 8)
                        .overlay(alignment: .leading) { Rectangle().fill(theme).frame(width: 2) }
                        .lineLimit(1)
                }
            } else {
                Text("Click a day to log it · ⌘-click a shipped day to edit its note · Space logs today")
                    .font(Mono.font(10, .medium))
                    .foregroundStyle(p.faint)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 0)
        }
        .frame(height: 22)
        .clipped()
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
            .font(Mono.font(11, .bold))
            .foregroundStyle(color)
    }
}
