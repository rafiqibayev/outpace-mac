import SwiftUI

// MARK: - Accent themes (same six colors as the web app)

enum ThemeColor: String, CaseIterable, Codable, Identifiable {
    case cyan, blue, purple, green, red, yellow

    var id: String { rawValue }
    var label: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .cyan: return Color(hex: 0x45C3FB)
        case .blue: return Color(hex: 0x2961F0)
        case .purple: return Color(hex: 0x905EF5)
        case .green: return Color(hex: 0x2DAC5E)
        case .red: return Color(hex: 0xE72224)
        case .yellow: return Color(hex: 0xFEBF00)
        }
    }

    var logoName: String { "logo-\(rawValue)" }

    var next: ThemeColor {
        let all = ThemeColor.allCases
        let index = all.firstIndex(of: self) ?? 0
        return all[(index + 1) % all.count]
    }
}

enum ViewMode: String, Codable, CaseIterable {
    case goal, intensity
}

// MARK: - A single day

struct DailyEntry: Codable, Equatable {
    var hours: Double = 0
    var output: Bool = false
    var note: String? = nil

    init(hours: Double = 0, output: Bool = false, note: String? = nil) {
        self.hours = hours
        self.output = output
        self.note = note
    }

    enum CodingKeys: String, CodingKey { case hours, output, note, input }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let h = try? c.decode(Double.self, forKey: .hours) {
            hours = h
        } else if let legacy = try? c.decode(Bool.self, forKey: .input) {
            // Very old web-app format stored input as a boolean.
            hours = legacy ? AppConfig.defaultGoal : 0
        }
        output = (try? c.decode(Bool.self, forKey: .output)) ?? false
        if let n = try? c.decode(String.self, forKey: .note), !n.isEmpty {
            note = n
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(hours, forKey: .hours)
        try c.encode(output, forKey: .output)
        try c.encodeIfPresent(note, forKey: .note)
    }

    var isEmpty: Bool { hours == 0 && !output && (note ?? "").isEmpty }
}

// MARK: - Settings

struct AppConfig: Codable, Equatable {
    static let defaultGoal: Double = 2

    var inputLabel: String = "Deep Work"
    var outputLabel: String = "Publish Project"
    var dailyGoal: Double = AppConfig.defaultGoal
    var viewMode: ViewMode = .goal
    var theme: ThemeColor = .cyan

    init() {}

    enum CodingKeys: String, CodingKey { case inputLabel, outputLabel, dailyGoal, viewMode, theme }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let v = try? c.decode(String.self, forKey: .inputLabel) { inputLabel = v }
        if let v = try? c.decode(String.self, forKey: .outputLabel) { outputLabel = v }
        if let v = try? c.decode(Double.self, forKey: .dailyGoal) { dailyGoal = v }
        if let s = try? c.decode(String.self, forKey: .viewMode), let m = ViewMode(rawValue: s) { viewMode = m }
        if let s = try? c.decode(String.self, forKey: .theme), let t = ThemeColor(rawValue: s) { theme = t }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(inputLabel, forKey: .inputLabel)
        try c.encode(outputLabel, forKey: .outputLabel)
        try c.encode(dailyGoal, forKey: .dailyGoal)
        try c.encode(viewMode.rawValue, forKey: .viewMode)
        try c.encode(theme.rawValue, forKey: .theme)
    }
}

/// Same shape as the web app's export, so data moves both ways.
struct ExportFile: Codable {
    var version: Int?
    var timestamp: String?
    var config: AppConfig
    var data: [String: DailyEntry]
}

// MARK: - Helpers

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

enum Fmt {
    /// 2 -> "2", 2.5 -> "2.5", 2.25 -> "2.25"
    static func hours(_ value: Double) -> String {
        if value == value.rounded() { return String(Int(value)) }
        let s = String(format: "%.2f", value)
        var trimmed = s
        while trimmed.hasSuffix("0") { trimmed.removeLast() }
        if trimmed.hasSuffix(".") { trimmed.removeLast() }
        return trimmed
    }
}
