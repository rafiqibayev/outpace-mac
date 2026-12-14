import Charts
import SwiftUI

enum ChartMode: String, CaseIterable {
    case daily, weekly, build
}

struct ChartPoint: Identifiable {
    let date: Date
    let hours: Double
    let output: Bool
    var id: Date { date }
}

struct ChartSeries {
    var points: [ChartPoint]
    var average: Double?
    var domain: ClosedRange<Date>

    static func make(data: [String: DailyEntry], year: Int, mode: ChartMode) -> ChartSeries {
        let start = Day.startOfYear(year)
        let end = Day.endOfYear(year)
        let today = Day.today
        let past = Day.daysInYear(year).filter { $0 <= today }

        func hours(_ d: Date) -> Double { data[Day.key(d)]?.hours ?? 0 }
        func shipped(_ d: Date) -> Bool { data[Day.key(d)]?.output ?? false }

        var points: [ChartPoint] = []
        var average: Double?

        switch mode {
        case .daily:
            points = past.map { ChartPoint(date: $0, hours: hours($0), output: shipped($0)) }
            if !points.isEmpty {
                average = points.map(\.hours).reduce(0, +) / Double(points.count)
            }

        case .weekly:
            var order: [Date] = []
            var totals: [Date: (Double, Bool)] = [:]
            for d in past {
                let w = max(Day.weekStart(d), start)
                if totals[w] == nil { order.append(w); totals[w] = (0, false) }
                let current = totals[w] ?? (0, false)
                totals[w] = (current.0 + hours(d), current.1 || shipped(d))
            }
            points = order.map { ChartPoint(date: $0, hours: totals[$0]?.0 ?? 0, output: totals[$0]?.1 ?? false) }
            if !points.isEmpty {
                average = points.map(\.hours).reduce(0, +) / Double(points.count)
            }

        case .build:
            var running = 0.0
            for d in past {
                running += hours(d)
                let s = shipped(d)
                points.append(ChartPoint(date: d, hours: running, output: s))
                if s { running = 0 }
            }
        }

        return ChartSeries(points: points, average: average, domain: start...end)
    }
}

struct TrajectoryChartView: View {
    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme
    @State private var mode: ChartMode = .daily
    @State private var selection: Date?

    var body: some View {
        let p = Palette(scheme)
        let theme = store.config.theme.color
        let series = ChartSeries.make(data: store.data, year: state.year, mode: mode)
        let selected = nearest(to: selection, in: series.points)

        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center) {
                Text("\(String(state.year)) TRAJECTORY")
                    .font(Mono.font(15, .heavy))
                    .tracking(1)
                    .foregroundStyle(p.text)
                    .lineLimit(1)

                Spacer(minLength: 12)

                HStack(spacing: 0) {
                    ForEach(ChartMode.allCases, id: \.self) { m in
                        Button {
                            mode = m
                        } label: {
                            Text(m.rawValue.uppercased())
                                .font(Mono.font(10, .bold))
                                .tracking(1)
                                .foregroundStyle(mode == m ? p.inkText : p.text)
                                .padding(.horizontal, 10)
                                .frame(height: 26)
                                .background(mode == m ? p.ink : p.background)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .focusable(false)
                        if m != .build {
                            Rectangle().fill(p.line).frame(width: 2, height: 26)
                        }
                    }
                }
                .brutalBox(p, shadow: 3)
            }

            FlowLayout(spacing: 20, lineSpacing: 8) {
                if mode != .build, let avg = series.average {
                    HStack(spacing: 6) {
                        Rectangle()
                            .stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            .foregroundStyle(p.muted)
                            .frame(width: 18, height: 1)
                        Caps("avg \(Fmt.hours(avg.rounded(toPlaces: 1)))h / \(mode == .weekly ? "week" : "day")", size: 9)
                    }
                }
                if mode == .build {
                    Caps("Hours accumulated per build · resets each time you ship", size: 9)
                }
                HStack(spacing: 6) {
                    Rectangle()
                        .fill(theme.opacity(0.25))
                        .overlay(Rectangle().strokeBorder(theme, lineWidth: 2))
                        .frame(width: 10, height: 10)
                    Caps("Shipped", size: 9, color: theme)
                }
            }

            Chart {
                ForEach(series.points) { pt in
                    AreaMark(
                        x: .value("Date", pt.date, unit: .day),
                        y: .value("Hours", pt.hours)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [theme.opacity(0.35), theme.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.linear)

                    LineMark(
                        x: .value("Date", pt.date, unit: .day),
                        y: .value("Hours", pt.hours)
                    )
                    .foregroundStyle(theme)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                    .interpolationMethod(.linear)
                }

                ForEach(series.points.filter { $0.output }) { pt in
                    RuleMark(x: .value("Shipped", pt.date, unit: .day))
                        .foregroundStyle(theme.opacity(0.45))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    PointMark(
                        x: .value("Date", pt.date, unit: .day),
                        y: .value("Hours", pt.hours)
                    )
                    .foregroundStyle(theme)
                    .symbolSize(46)
                    .symbol(.square)
                }

                if mode != .build, let avg = series.average {
                    RuleMark(y: .value("Average", avg))
                        .foregroundStyle(p.muted)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }

                if let sel = selected {
                    RuleMark(x: .value("Selected", sel.date, unit: .day))
                        .foregroundStyle(p.muted.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .annotation(
                            position: .top,
                            spacing: 4,
                            overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                        ) {
                            tooltip(sel, theme: theme)
                        }
                }
            }
            .chartXScale(domain: series.domain)
            .chartXSelection(value: $selection)
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated), centered: false)
                        .font(Mono.font(10))
                        .foregroundStyle(p.muted)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .foregroundStyle(p.border)
                    AxisValueLabel()
                        .font(Mono.font(10))
                        .foregroundStyle(p.muted)
                }
            }
            .frame(height: 280)
            .overlay {
                if series.points.isEmpty {
                    Caps("Nothing logged for \(String(state.year)) yet", size: 10)
                }
            }
        }
    }

    private func nearest(to date: Date?, in points: [ChartPoint]) -> ChartPoint? {
        guard let date, !points.isEmpty else { return nil }
        return points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    @ViewBuilder
    private func tooltip(_ pt: ChartPoint, theme: Color) -> some View {
        let title: String = {
            switch mode {
            case .weekly: return "Week of \(Day.monthDay(pt.date))"
            default: return Day.monthDay(pt.date)
            }
        }()
        let prefix: String = {
            switch mode {
            case .daily: return "Effort: "
            case .weekly: return "Total: "
            case .build: return "Build so far: "
            }
        }()
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(Mono.font(11, .bold))
                .foregroundStyle(.white)
            Text(prefix + "\(Fmt.hours(pt.hours.rounded(toPlaces: 1)))h")
                .font(Mono.font(11))
                .foregroundStyle(Color(white: 0.8))
            if pt.output {
                Text("★ SHIPPED")
                    .font(Mono.font(11, .bold))
                    .foregroundStyle(theme)
            }
        }
        .padding(10)
        .background(Color(hex: 0x0A0A0A))
        .overlay(Rectangle().strokeBorder(theme, lineWidth: 2))
        .background(Rectangle().fill(theme).offset(x: 3, y: 3))
    }
}
