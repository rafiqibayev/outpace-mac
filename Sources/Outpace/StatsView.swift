import SwiftUI

struct StatsView: View {
    let width: CGFloat

    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        let theme = store.config.theme.color
        let s = store.stats(year: state.year)
        let wide = width >= 900

        let blocks = FlowLayout(spacing: 0, lineSpacing: 0) {
            StatBlock(value: "\(s.goalMet)", label: "Goal met", valueColor: p.text, labelColor: p.muted)
            StatBlock(value: "\(s.shipped)", label: "Shipped", valueColor: theme, labelColor: theme)
            StatBlock(value: "\(Int(s.totalHours.rounded()))h", label: "Total effort", valueColor: p.muted, labelColor: p.muted)
        }

        Group {
            if wide {
                HStack(alignment: .center, spacing: 28) {
                    blocks
                    Spacer(minLength: 0)
                    NextShipView()
                        .padding(16)
                        .frame(width: min(400, width * 0.38))
                        .brutalBox(p)
                }
            } else {
                VStack(alignment: .leading, spacing: 22) {
                    blocks
                    NextShipView()
                        .padding(16)
                        .frame(maxWidth: .infinity)
                        .brutalBox(p)
                }
            }
        }
        .frame(width: width, alignment: .leading)
        .padding(.vertical, 30)
    }
}

private struct StatBlock: View {
    let value: String
    let label: String
    let valueColor: Color
    let labelColor: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(Mono.font(44, .heavy))
                .tracking(-2)
                .foregroundStyle(valueColor)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Caps(label, size: 10, color: labelColor)
        }
        .padding(.trailing, 28)
        .padding(.vertical, 4)
        .overlay(alignment: .trailing) {
            Rectangle().fill(p.border).frame(width: 2).padding(.trailing, 12)
        }
    }
}

/// The "loading bar": hours logged since your last ship, against your average build.
struct NextShipView: View {
    @ObservedObject private var store = TrackerStore.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        let theme = store.config.theme.color
        let b = store.buildProgress()
        let fraction: Double = {
            guard let avg = b.averageBuild, avg > 0 else { return 0 }
            return min(1, b.hours / avg)
        }()

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Caps("Next ship", size: 10, color: theme)
                Spacer()
                if let avg = b.averageBuild {
                    Text("\(Fmt.hours(b.hours.rounded(toPlaces: 1)))h / ~\(Fmt.hours(avg.rounded(toPlaces: 1)))h")
                        .font(Mono.font(13, .heavy))
                        .foregroundStyle(p.text)
                } else {
                    Text("\(Fmt.hours(b.hours.rounded(toPlaces: 1)))h")
                        .font(Mono.font(13, .heavy))
                        .foregroundStyle(p.text)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(p.background)
                    if b.averageBuild != nil {
                        Rectangle()
                            .fill(theme)
                            .frame(width: max(fraction > 0 ? 4 : 0, (geo.size.width - 4) * fraction))
                            .padding(2)
                    } else {
                        // No completed builds yet: one segment per work day (max 30).
                        HStack(spacing: 2) {
                            ForEach(0..<min(b.workDays, 30), id: \.self) { _ in
                                Rectangle().fill(p.ink).frame(width: max(2, (geo.size.width - 62) / 30))
                            }
                        }
                        .padding(2)
                    }
                    Rectangle().strokeBorder(p.line, lineWidth: 2)
                }
            }
            .frame(height: 16)
            .animation(.easeOut(duration: 0.4), value: fraction)

            Text(caption(b))
                .font(Mono.font(10, .medium))
                .foregroundStyle(p.muted)
                .lineLimit(1)
        }
    }

    private func caption(_ b: BuildProgress) -> String {
        if b.shippedToday { return "⚡ Shipped today. New build starts now." }
        var parts: [String] = []
        parts.append("\(b.workDays) work day\(b.workDays == 1 ? "" : "s") in this build")
        if let last = b.lastShip {
            parts.append("last ship \(Day.monthDay(last))")
        }
        if let avg = b.averageBuild, b.hours >= avg, avg > 0 {
            return "Past your average build. Time to ship."
        }
        if b.averageBuild == nil {
            parts.append("ship once to set your pace")
        }
        return parts.joined(separator: " · ")
    }
}

extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let m = pow(10, Double(places))
        return (self * m).rounded() / m
    }
}
