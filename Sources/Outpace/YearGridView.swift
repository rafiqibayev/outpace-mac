import AppKit
import SwiftUI

/// Year grid.
/// Wide windows: GitHub-style, one column per week, Monday on top (numbers hide when cells get small).
/// Narrow windows: calendar-style rows of weeks, so days stay big enough to click.
struct YearGridView: View {
    let width: CGFloat

    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme
    /// Mouse position lives in a non-observed object so cursor movement only redraws the card layer.
    @State private var tracker = HoverTracker()
    /// Changes only when the cursor crosses into another day.
    @State private var hoveredDate: Date?
    @AppStorage("showDayNumbers") private var showNumbers = true

    static let minLabelSize: CGFloat = 15
    /// Below this horizontal cell size, switch to the calendar layout.
    static let minHorizontalCell: CGFloat = 12
    private static let weekdays = ["M", "T", "W", "T", "F", "S", "S"]

    /// Geometry of whichever layout is active: maps a point to a day and back.
    struct GridGeometry {
        let cell: CGFloat
        let spacing: CGFloat
        /// rows[r][c] = date at row r, column c
        let rows: [[Date]]
        let gridTop: CGFloat

        /// The day under a point. The gaps between squares count as part of the
        /// nearest day, so moving across the grid never "falls through".
        func date(at point: CGPoint) -> (date: Date, row: Int, col: Int)? {
            let step = cell + spacing
            let y = point.y - gridTop
            guard point.x >= -spacing, y >= -spacing, !rows.isEmpty else { return nil }
            let row = min(max(Int((y + spacing / 2) / step), 0), rows.count - 1)
            let col = min(max(Int((point.x + spacing / 2) / step), 0), rows[row].count - 1)
            guard y <= CGFloat(rows.count) * step, point.x <= CGFloat(rows[row].count) * step else { return nil }
            return (rows[row][col], row, col)
        }

        func cellTop(row: Int) -> CGFloat { gridTop + CGFloat(row) * (cell + spacing) }
        var height: CGFloat { gridTop + CGFloat(rows.count) * (cell + spacing) - spacing }
    }

    var body: some View {
        let weeks = Day.gridWeeks(year: state.year)
        let p = Palette(scheme)
        let geo = layout(weeks: weeks)
        let horizontal = geo.gridTop == 0
        let year = state.year

        VStack(alignment: .leading, spacing: 0) {
            if !horizontal {
                HStack(spacing: geo.spacing) {
                    ForEach(0..<(geo.rows.first?.count ?? 7), id: \.self) { i in
                        Text(Self.weekdays[i % 7])
                            .font(Mono.font(10, .bold))
                            .foregroundStyle(p.faint)
                            .frame(width: geo.cell)
                    }
                }
                .frame(height: geo.gridTop, alignment: .top)
            }
            VStack(alignment: .leading, spacing: geo.spacing) {
                ForEach(Array(geo.rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: geo.spacing) {
                        ForEach(row, id: \.self) { date in
                            cellView(date, size: geo.cell, hovered: date == hoveredDate, p: p)
                        }
                    }
                }
            }
        }
        .frame(width: width, height: geo.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .pointingHand()
        .onTapGesture(coordinateSpace: .local) { point in
            guard let hit = geo.date(at: point), Day.year(of: hit.date) == year else { return }
            NSApp.keyWindow?.makeFirstResponder(nil)
            let shipped = store.entry(Day.key(hit.date)).output
            state.edit(hit.date, focusNote: NSEvent.modifierFlags.contains(.command) && shipped)
        }
        .onContinuousHover(coordinateSpace: .local) { phase in
            switch phase {
            case .active(let point):
                let hit = geo.date(at: point)
                let date = hit.flatMap { Day.year(of: $0.date) == year ? $0.date : nil }
                tracker.point = date == nil ? nil : point
                tracker.top = hit.map { geo.cellTop(row: $0.row) } ?? 0
                if date != hoveredDate { hoveredDate = date }
            case .ended:
                tracker.point = nil
                if hoveredDate != nil { hoveredDate = nil }
            }
        }
        .overlay(alignment: .topLeading) {
            if let date = hoveredDate, state.editing == nil {
                HoverCardLayer(tracker: tracker, date: date, gridWidth: width)
            }
        }
        .onChange(of: state.year) { _, _ in hoveredDate = nil; tracker.point = nil }
        .zIndex(1)
    }

    /// Builds rows for the active layout. Horizontal: 7 rows (weekdays) x N weeks.
    private func layout(weeks: [[Date]]) -> GridGeometry {
        let hSpacing: CGFloat = 2
        let columns = CGFloat(max(weeks.count, 1))
        let hCell = (width - hSpacing * (columns - 1)) / columns
        if hCell >= Self.minHorizontalCell {
            let rows = (0..<7).map { d in weeks.map { $0[d] } }
            return GridGeometry(cell: hCell, spacing: hSpacing, rows: rows, gridTop: 0)
        }
        // Calendar layout: two weeks per row when there's room, else one.
        let perRow = width >= 420 ? 2 : 1
        let vColumns = CGFloat(7 * perRow)
        let vSpacing: CGFloat = 3
        let vCell = (width - vSpacing * (vColumns - 1)) / vColumns
        let rows: [[Date]] = stride(from: 0, to: weeks.count, by: perRow).map { i in
            Array(weeks[i..<min(i + perRow, weeks.count)].joined())
        }
        return GridGeometry(cell: vCell, spacing: vSpacing, rows: rows, gridTop: 22)
    }

    private func cellView(_ date: Date, size: CGFloat, hovered: Bool, p: Palette) -> some View {
        let key = Day.key(date)
        return DayCellView(
            date: date,
            entry: store.data[key],
            inYear: Day.year(of: date) == state.year,
            isToday: date == Day.today,
            config: store.config,
            size: size,
            showLabel: showNumbers && size >= Self.minLabelSize,
            isHovering: hovered,
            palette: p
        )
        .frame(width: size, height: size)
    }

}

final class HoverTracker: ObservableObject {
    @Published var point: CGPoint?
    /// Top of the hovered day's row, in grid coordinates.
    @Published var top: CGFloat = 0
}

/// The hover card: horizontally follows the cursor, sits just above the hovered day's row.
private struct HoverCardLayer: View {
    @ObservedObject var tracker: HoverTracker
    let date: Date
    let gridWidth: CGFloat
    @State private var cardHeight: CGFloat = 96

    var body: some View {
        if let point = tracker.point {
            let w = DayHoverCard.width
            let left = min(max(point.x - w / 2, -8), gridWidth - w + 8)
            let pointerX = min(max(point.x - left, 12), w - 12)
            VStack(alignment: .leading, spacing: 0) {
                DayHoverCard(date: date)
                TooltipPointer()
                    .fill(Color(hex: 0x171717))
                    .overlay(TooltipPointer().stroke(Color(hex: 0x404040), lineWidth: 1))
                    .frame(width: 12, height: 6)
                    .offset(x: pointerX - 6, y: -1)
            }
            .frame(width: w, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
            .offset(x: left, y: tracker.top - cardHeight - 2)
            .allowsHitTesting(false)
        }
    }
}

private struct TooltipPointer: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return p
    }
}

/// Dark info card, like the web app's grid tooltip.
struct DayHoverCard: View {
    static let width: CGFloat = 230
    let date: Date
    @ObservedObject private var store = TrackerStore.shared

    var body: some View {
        let e = store.entry(Day.key(date))
        let theme = store.config.theme.color
        let s = status(e, theme: theme)

        VStack(alignment: .leading, spacing: 8) {
            Text(Day.short(date).uppercased())
                .font(Mono.font(10, .medium))
                .tracking(0.8)
                .foregroundStyle(Color(hex: 0x9CA3AF))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) { Rectangle().fill(Color(hex: 0x262626)).frame(height: 1) }

            Text(s.text)
                .font(Mono.font(12, .bold))
                .foregroundStyle(s.color)

            if e.output, let note = e.note, !note.isEmpty {
                Text("“\(note)”")
                    .font(Mono.font(11, italic: true))
                    .foregroundStyle(Color(hex: 0xD4D4D4))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 8)
                    .overlay(alignment: .leading) { Rectangle().fill(theme).frame(width: 2) }
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Fmt.hours(e.hours))
                    .font(Mono.font(15, .bold))
                    .foregroundStyle(.white)
                Text("HOURS · \(store.config.inputLabel.uppercased())")
                    .font(Mono.font(9, .medium))
                    .foregroundStyle(Color(hex: 0xA3A3A3))
                    .lineLimit(1)
            }
        }
        .padding(12)
        .frame(width: DayHoverCard.width, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 3).fill(Color(hex: 0x171717)))
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color(hex: 0x404040), lineWidth: 1))
        .shadow(color: .black.opacity(0.45), radius: 14, y: 8)
    }

    private func status(_ e: DailyEntry, theme: Color) -> (text: String, color: Color) {
        if e.output { return ("⚡ SHIPPED", theme) }
        if e.hours > 0 && e.hours >= store.config.dailyGoal * 2 { return ("🔥 HIGH INTENSITY", Color(hex: 0xF97316)) }
        if e.hours > 0 && e.hours >= store.config.dailyGoal { return ("✓ GOAL MET", .white) }
        if e.hours > 0 { return ("🔨 BUILDING…", Color(hex: 0x60A5FA)) }
        if date > Day.today { return ("UPCOMING", Color(hex: 0x737373)) }
        return ("VOID", Color(hex: 0x737373))
    }
}

struct DayCellView: View {
    let date: Date
    let entry: DailyEntry?
    let inYear: Bool
    let isToday: Bool
    let config: AppConfig
    let size: CGFloat
    let showLabel: Bool
    let isHovering: Bool
    let palette: Palette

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
    private var isFuture: Bool { date > Day.today }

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
        if intensity > 0 { return intensity > 0.5 ? palette.inkText : palette.text.opacity(0.75) }
        return palette.faint
    }

    private var isFirstOfMonth: Bool { Day.dayOfMonth(date) == 1 }

    private var label: String {
        isFirstOfMonth ? Day.monthAbbrev(date) : "\(Day.dayOfMonth(date))"
    }

    private var cell: some View {
        let corner: CGFloat = size > 16 ? 2 : 1.5
        let bold = shipped || hours > 0 || isToday || isFirstOfMonth
        return ZStack {
            RoundedRectangle(cornerRadius: corner).fill(fill)
            if intensity > 0 {
                RoundedRectangle(cornerRadius: corner).fill(palette.ink.opacity(intensity))
            }
            if showLabel {
                Text(label)
                    .font(Mono.font(min(13, isFirstOfMonth ? size * 0.34 : size * 0.5), bold ? .bold : .medium))
                    .tracking(isFirstOfMonth ? -0.6 : -0.4)
                    .foregroundStyle(textColor.opacity(isFuture && isEmpty ? 0.6 : 1))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(1)
            }
            if isToday {
                RoundedRectangle(cornerRadius: corner)
                    .strokeBorder(
                        config.theme.color.opacity(isEmpty ? (pulse ? 0.95 : 0.3) : 0.55),
                        lineWidth: size >= 12 ? 2 : 1.5
                    )
            }
        }
        .brightness(isHovering ? (palette.dark ? 0.1 : -0.06) : 0)
        .scaleEffect(isHovering ? 1.1 : 1)
        .zIndex(isHovering ? 1 : 0)
        .animation(.easeOut(duration: 0.1), value: isHovering)
        .allowsHitTesting(false)
        .onAppear {
            if isToday {
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
            }
        }
    }
}

/// Hint line under the grid.
struct GridHint: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Text("Click a day to log it · ⌘-click a shipped day to edit its note · Space logs today")
            .font(Mono.font(10, .medium))
            .foregroundStyle(Palette(scheme).faint)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
