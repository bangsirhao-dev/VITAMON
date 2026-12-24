import Foundation

/// Three requested readings for the paired Watch health page only.
/// Never included in a pet projection, artwork export, art request or complication cache.
struct PhoneHealthSummary: Codable, Equatable, Sendable {
    var schemaVersion = 1
    let steps: Double?
    let exerciseMinutes: Double?
    let sleepHours: Double?
    let fetchedAt: Date?
    let generatedAt: Date
    let isDemo: Bool
    var hasReadings: Bool { steps != nil || exerciseMinutes != nil || sleepHours != nil }
    func isStale(at now: Date = Date()) -> Bool {
        guard let date = fetchedAt else { return false }
        return now.timeIntervalSince(date) >= 86400 || date.timeIntervalSince(now) > 300
    }
    static func make(_ value: HealthSnapshot, isDemo: Bool = false, now: Date = Date()) -> Self {
        func valid(_ value: Double?, limit: Double) -> Double? {
            value.flatMap { $0.isFinite && $0 >= 0 && $0 <= limit ? $0 : nil }
        }
        let steps = valid(value.steps, limit: 1_000_000)
        let minutes = valid(value.exerciseMinutes, limit: 1440)
        let sleep = valid(value.sleepHours, limit: 48)
        return .init(steps: steps, exerciseMinutes: minutes, sleepHours: sleep,
                     fetchedAt: steps == nil && minutes == nil && sleep == nil ? nil : value.fetchedAt,
                     generatedAt: now, isDemo: isDemo)
    }
    static var demo: Self { make(.demo, isDemo: true) }
}
