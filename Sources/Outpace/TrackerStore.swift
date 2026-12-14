import Foundation
import SwiftUI

struct YearStats {
    var goalMet = 0
    var shipped = 0
    var totalHours: Double = 0
}

/// "Progress bar" toward the next ship: hours logged since the last shipped day.
struct BuildProgress {
    var hours: Double = 0
    var workDays = 0
    var lastShip: Date?
    var averageBuild: Double?
    var completedBuilds = 0
    var shippedToday = false
}

/// Owns all tracker data and saves it to
/// ~/Library/Application Support/Outpace/outpace-data.json
@MainActor
final class TrackerStore: ObservableObject {
    static let shared = TrackerStore()

    @Published private(set) var data: [String: DailyEntry] = [:]
    @Published var config = AppConfig() {
        didSet { if config != oldValue { save() } }
    }

    let folderURL: URL
    let fileURL: URL
    private var isLoading = false

    init() {
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        folderURL = support.appendingPathComponent("Outpace", isDirectory: true)
        fileURL = folderURL.appendingPathComponent("outpace-data.json")
        try? fm.createDirectory(at: folderURL, withIntermediateDirectories: true)
        load()
        makeDailyBackup()
    }

    // MARK: Reading

    func entry(_ key: String) -> DailyEntry { data[key] ?? DailyEntry() }

    func stats(year: Int) -> YearStats {
        let prefix = "\(year)-"
        var s = YearStats()
        for (key, e) in data where key.hasPrefix(prefix) {
            if e.hours > 0 && e.hours >= config.dailyGoal { s.goalMet += 1 }
            if e.output { s.shipped += 1 }
            s.totalHours += e.hours
        }
        return s
    }

    func buildProgress() -> BuildProgress {
        let todayKey = Day.key(Day.today)
        var p = BuildProgress()
        var builds: [Double] = []
        var lastShipKey: String?
        for key in data.keys.sorted() where key <= todayKey {
            guard let e = data[key] else { continue }
            p.hours += e.hours
            if e.hours > 0 { p.workDays += 1 }
            if e.output {
                builds.append(p.hours)
                p.hours = 0
                p.workDays = 0
                lastShipKey = key
            }
        }
        p.completedBuilds = builds.count
        if !builds.isEmpty { p.averageBuild = builds.reduce(0, +) / Double(builds.count) }
        if let k = lastShipKey {
            p.lastShip = Day.date(fromKey: k)
            p.shippedToday = (k == todayKey)
        }
        return p
    }

    // MARK: Writing

    func setHours(_ key: String, _ hours: Double) {
        var e = entry(key)
        let rounded = (hours * 100).rounded() / 100
        e.hours = min(24, max(0, rounded))
        update(key, e)
    }

    func adjustHours(_ key: String, by delta: Double) {
        setHours(key, entry(key).hours + delta)
    }

    func toggleOutput(_ key: String) {
        var e = entry(key)
        e.output.toggle()
        if !e.output { e.note = nil }
        update(key, e)
    }

    func setNote(_ key: String, _ note: String) {
        var e = entry(key)
        let trimmed = String(note.prefix(60))
        e.note = trimmed.isEmpty ? nil : trimmed
        update(key, e)
    }

    private func update(_ key: String, _ e: DailyEntry) {
        if e.isEmpty {
            data.removeValue(forKey: key)
        } else {
            data[key] = e
        }
        save()
    }

    // MARK: Import / export (compatible with the web app's JSON)

    func exportJSON() -> String {
        let file = ExportFile(
            version: 1,
            timestamp: ISO8601DateFormatter().string(from: Date()),
            config: config,
            data: data
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let bytes = try? encoder.encode(file) else { return "{}" }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// Replaces all data. Returns false if the JSON isn't an Outpace export.
    func importJSON(_ text: String) -> Bool {
        guard let raw = text.trimmingCharacters(in: .whitespacesAndNewlines).data(using: .utf8),
              let object = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any],
              let cfg = object["config"] as? [String: Any],
              object["data"] is [String: Any],
              ["inputLabel", "outputLabel", "dailyGoal"].allSatisfy({ cfg[$0] != nil }),
              let file = try? JSONDecoder().decode(ExportFile.self, from: raw)
        else { return false }

        isLoading = true
        config = file.config
        data = file.data.filter { !$0.value.isEmpty }
        isLoading = false
        save()
        return true
    }

    // MARK: Persistence

    private func load() {
        isLoading = true
        defer { isLoading = false }
        guard let raw = try? Data(contentsOf: fileURL),
              let file = try? JSONDecoder().decode(ExportFile.self, from: raw)
        else { return }
        config = file.config
        data = file.data.filter { !$0.value.isEmpty }
    }

    private func save() {
        guard !isLoading else { return }
        let file = ExportFile(
            version: 1,
            timestamp: ISO8601DateFormatter().string(from: Date()),
            config: config,
            data: data
        )
        do {
            let bytes = try JSONEncoder().encode(file)
            try bytes.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("Outpace: failed to save data: \(error)")
        }
    }

    /// Keeps one backup per day (last 14) in .../Outpace/Backups.
    private func makeDailyBackup() {
        let fm = FileManager.default
        guard fm.fileExists(atPath: fileURL.path) else { return }
        let dir = folderURL.appendingPathComponent("Backups", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let target = dir.appendingPathComponent("outpace-\(Day.key(Date())).json")
        if !fm.fileExists(atPath: target.path) {
            try? fm.copyItem(at: fileURL, to: target)
        }
        if let files = try? fm.contentsOfDirectory(atPath: dir.path) {
            let backups = files.filter { $0.hasPrefix("outpace-") && $0.hasSuffix(".json") }.sorted()
            for name in backups.dropLast(14) {
                try? fm.removeItem(at: dir.appendingPathComponent(name))
            }
        }
    }
}
