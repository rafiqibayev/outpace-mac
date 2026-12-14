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

        let blocks = HStack(alignment: .top, spacing: width < 640 ? 28 : 44) {
            StatBlock(value: "\(s.goalMet)", label: "Goal met", valueColor: p.text, labelColor: p.muted)
            StatBlock(value: "\(s.shipped)", label: width < 640 ? "Shipped" : "Outputs shipped", valueColor: theme, labelColor: theme.opacity(0.75))
            StatBlock(value: "\(Int(s.totalHours.rounded()))h", label: "Total effort", valueColor: p.muted, labelColor: p.faint)
        }
        // Side by side when there's room for a useful progress bar; otherwise stacked.
        let sideBySide = width >= 860
        let shipWidth = min(460, max(260, width * 0.34))

        Group {
            if sideBySide {
                HStack(alignment: .center, spacing: 32) {
                    blocks
                    Spacer(minLength: 0)
                    NextShipView()
                        .frame(width: shipWidth)
                }
            } else {
                VStack(alignment: .leading, spacing: 28) {
                    blocks
                    NextShipView()
                        .frame(width: width)
                }
            }
        }
        .frame(width: width, alignment: .leading)
        .padding(.top, 34)
        .padding(.bottom, 34)
    }
}

private struct StatBlock: View {
    let value: String
    let label: String
    let valueColor: Color
    let labelColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(value)
                .font(Mono.font(38, .bold))
                .tracking(-1.5)
                .foregroundStyle(valueColor)
                .contentTransition(.numericText())
                .lineLimit(1)
            Caps(label, size: 10, color: labelColor)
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
            if b.shippedToday { return 1 }
            guard let avg = b.averageBuild, avg > 0 else { return 0 }
            return min(1, b.hours / avg)
        }()

        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Caps("Next ship", size: 10, color: p.muted)
                Spacer()
                Group {
                    if let avg = b.averageBuild {
                        Text("\(Fmt.hours(b.hours.rounded(toPlaces: 1)))h")
                            .foregroundStyle(b.hours >= avg ? theme : p.text)
                        + Text(" / ~\(Fmt.hours(avg.rounded(toPlaces: 1)))h")
                            .foregroundStyle(p.muted)
                    } else {
                        Text("\(Fmt.hours(b.hours.rounded(toPlaces: 1)))h")
                            .foregroundStyle(p.text)
                    }
                }
                .font(Mono.font(13, .bold))
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(p.surface)
                    if b.averageBuild != nil || b.shippedToday {
                        Rectangle()
                            .fill(theme)
                            .frame(width: geo.size.width * fraction)
                    } else {
                        // No completed builds yet: one tick per work day (max 30).
                        HStack(spacing: 2) {
                            ForEach(0..<min(b.workDays, 30), id: \.self) { _ in
                                Rectangle().fill(p.ink).frame(width: max(2, (geo.size.width - 58) / 30))
                            }
                        }
                    }
                }
            }
            .frame(height: 6)
            .animation(.easeOut(duration: 0.4), value: fraction)

            Text(caption(b))
                .font(Mono.font(10))
                .foregroundStyle(p.muted)
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }

    private func caption(_ b: BuildProgress) -> String {
        if b.shippedToday { return "⚡ Shipped today. New build starts tomorrow." }
        if let avg = b.averageBuild, b.hours >= avg, avg > 0 {
            return "Past your average build. Time to ship."
        }
        var parts: [String] = []
        parts.append("\(b.workDays) work day\(b.workDays == 1 ? "" : "s") in")
        if let last = b.lastShip {
            parts.append("last ship \(Day.monthDay(last))")
        } else {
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
