import SwiftUI

struct StatsView: View {
    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        let theme = store.config.theme.color
        let s = store.stats(year: state.year)

        HStack(alignment: .bottom, spacing: 44) {
            StatBlock(value: "\(s.goalMet)", label: "Goal Met", valueColor: p.text, labelColor: p.muted)
            StatBlock(value: "\(s.shipped)", label: "Outputs Shipped", valueColor: theme, labelColor: theme.opacity(0.7))
            StatBlock(value: "\(Int(s.totalHours.rounded()))h", label: "Total Effort", valueColor: p.muted, labelColor: p.faint)
            Spacer(minLength: 30)
            NextShipView()
                .frame(width: 360)
        }
        .padding(.vertical, 26)
        .overlay(alignment: .bottom) { Rectangle().fill(p.border).frame(height: 1) }
    }
}

private struct StatBlock: View {
    let value: String
    let label: String
    let valueColor: Color
    let labelColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(size: 40, weight: .bold))
                .tracking(-1.5)
                .foregroundStyle(valueColor)
                .contentTransition(.numericText())
            Caps(label, size: 11, color: labelColor)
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
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(p.text)
                } else {
                    Text("\(Fmt.hours(b.hours.rounded(toPlaces: 1)))h")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(p.text)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(p.surface)
                    if b.averageBuild != nil {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(theme)
                            .frame(width: max(fraction > 0 ? 4 : 0, geo.size.width * fraction))
                    } else {
                        // No completed builds yet: show raw progress segments, one per work day (max 30).
                        HStack(spacing: 2) {
                            ForEach(0..<min(b.workDays, 30), id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 1).fill(p.ink).frame(width: max(2, (geo.size.width - 58) / 30))
                            }
                        }
                    }
                }
            }
            .frame(height: 10)
            .animation(.easeOut(duration: 0.4), value: fraction)

            Text(caption(b))
                .font(.system(size: 11, weight: .medium))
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
