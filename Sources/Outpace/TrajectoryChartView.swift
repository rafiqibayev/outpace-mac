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
            HStack(alignment: .firstTextBaseline) {
                Text("\(String(state.year)) TRAJECTORY")
                    .font(.system(size: 13, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(p.text)

                Spacer()

                HStack(spacing: 4) {
                    ForEach(ChartMode.allCases, id: \.self) { m in
                        Button {
                            mode = m
                        } label: {
                            Text("[ \(m.rawValue.uppercased()) ]")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(mode == m ? theme : p.muted)
                                .padding(.horizontal, 4)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .focusable(false)
                    }
                }
            }

            HStack(spacing: 20) {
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
                    RoundedRectangle(cornerRadius: 1)
                        .fill(theme.opacity(0.25))
                        .overlay(RoundedRectangle(cornerRadius: 1).strokeBorder(theme, lineWidth: 1))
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
                    .interpolationMethod(.monotone)

                    LineMark(
                        x: .value("Date", pt.date, unit: .day),
                        y: .value("Hours", pt.hours)
                    )
                    .foregroundStyle(theme)
                    .lineStyle(StrokeStyle(lineWidth: 1.6))
                    .interpolationMethod(.monotone)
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
                    .symbolSize(36)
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
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(p.muted)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .foregroundStyle(p.border)
                    AxisValueLabel()
                        .font(.system(size: 10, design: .monospaced))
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
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
            Text(prefix + "\(Fmt.hours(pt.hours.rounded(toPlaces: 1)))h")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color(white: 0.8))
            if pt.output {
                Text("★ SHIPPED")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(theme)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 3).fill(Color(hex: 0x171717)))
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color(hex: 0x404040), lineWidth: 1))
    }
}
