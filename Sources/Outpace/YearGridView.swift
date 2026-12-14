import AppKit
import SwiftUI

/// GitHub-style year grid: one column per week, Monday on top.
/// Cells always fill the available width; day numbers hide when cells get too small.
struct YearGridView: View {
    let width: CGFloat

    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme
    @State private var hover: HoverTarget?

    struct HoverTarget: Equatable {
        let date: Date
        /// Top-center of the hovered cell, in grid coordinates.
        let anchor: CGPoint
    }

    static let spacing: CGFloat = 2
    /// Below this cell size the numbers are unreadable, so only colors are shown.
    static let minLabelSize: CGFloat = 15

    var body: some View {
        let weeks = Day.gridWeeks(year: state.year)
        let p = Palette(scheme)
        let spacing = Self.spacing
        let columns = CGFloat(max(weeks.count, 1))
        let cell = max(4, (width - spacing * (columns - 1)) / columns)
        let today = Day.today
        let config = store.config

        HStack(alignment: .top, spacing: spacing) {
            ForEach(Array(weeks.enumerated()), id: \.element.first) { w, week in
                VStack(spacing: spacing) {
                    ForEach(Array(week.enumerated()), id: \.element) { d, date in
                        let key = Day.key(date)
                        let anchor = CGPoint(
                            x: CGFloat(w) * (cell + spacing) + cell / 2,
                            y: CGFloat(d) * (cell + spacing)
                        )
                        DayCellView(
                            date: date,
                            entry: store.data[key],
                            inYear: Day.year(of: date) == state.year,
                            isToday: date == today,
                            config: config,
                            size: cell,
                            showLabel: cell >= Self.minLabelSize,
                            palette: p,
                            onTap: { cmd in
                                NSApp.keyWindow?.makeFirstResponder(nil)
                                let shipped = store.entry(key).output
                                state.edit(date, focusNote: cmd && shipped)
                            },
                            onHover: { inside in
                                if inside {
                                    hover = HoverTarget(date: date, anchor: anchor)
                                } else if hover?.date == date {
                                    hover = nil
                                }
                            }
                        )
                        .frame(width: cell, height: cell)
                    }
                }
            }
        }
        .frame(width: width, alignment: .leading)
        .overlay(alignment: .topLeading) {
            if let hover, state.editing == nil {
                DayHoverCard(date: hover.date)
                    .modifier(TooltipPlacement(anchor: hover.anchor, containerWidth: width))
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.08), value: hover)
        .zIndex(1)
    }
}

/// Places a tooltip above an anchor point, kept inside the container horizontally,
/// with its pointer still aimed at the anchor.
struct TooltipPlacement: ViewModifier {
    let anchor: CGPoint
    let containerWidth: CGFloat
    static let width: CGFloat = 230

    func body(content: Content) -> some View {
        let w = TooltipPlacement.width
        let left = min(max(anchor.x - w / 2, -8), containerWidth - w + 8)
        let pointerOffset = anchor.x - (left + w / 2)
        return VStack(spacing: 0) {
            content
            TooltipPointer()
                .fill(Color(hex: 0x171717))
                .overlay(TooltipPointer().stroke(Color(hex: 0x404040), lineWidth: 1))
                .frame(width: 12, height: 6)
                .offset(x: pointerOffset, y: -1)
        }
        .frame(width: w)
        .alignmentGuide(.leading) { _ in -left }
        .alignmentGuide(.top) { d in d.height + 4 - anchor.y }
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
        .frame(width: TooltipPlacement.width, alignment: .leading)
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
        .contentShape(Rectangle())
        .pointingHand()
        .onHover { inside in
            isHovering = inside
            onHover(inside)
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
