import Foundation

enum PetMood: String, Codable, CaseIterable, Identifiable, Sendable {
    case happy, sleepy, energetic, calm, waiting
    var id: String { rawValue }
    var title: String {
        switch self { case .happy: return "开心"; case .sleepy: return "困困的"; case .energetic: return "元气满满"; case .calm: return "安静陪你"; case .waiting: return "等你回来" }
    }
    var message: String {
        switch self {
        case .happy: return "今天的小节奏，让它很开心。"
        case .sleepy: return "它想打个盹，陪你慢慢充电。"
        case .energetic: return "伸个懒腰，准备发现一点新鲜事。"
        case .calm: return "不必赶路，安安静静待在你身边。"
        case .waiting: return "等 iPhone 带来新的日常记录。"
        }
    }
    var symbol: String {
        switch self { case .happy: return "heart.fill"; case .sleepy: return "moon.zzz.fill"; case .energetic: return "sparkles"; case .calm: return "leaf.fill"; case .waiting: return "iphone" }
    }
}

enum PetMoodReason: String, Codable, Sendable {
    case noData, stale, shortRest, recovery, goodRhythm, gentleActivity, explore, demo
    var explanation: String {
        switch self {
        case .noData: return "iPhone 暂无可读取的健康记录；不会把缺失数据当成零。"
        case .stale: return "上次健康摘要已超过一天，等待 iPhone 刷新。"
        case .shortRest: return "最近的休养记录较少，宠物切换为打盹姿态。"
        case .recovery: return "你选择休息，或当天活动已达个人目标，宠物安静陪伴。"
        case .goodRhythm: return "最近的休养节奏较平稳，宠物露出开心表情。"
        case .gentleActivity: return "最近记录到一些日常活动，宠物开心地回应你。"
        case .explore: return "休养记录与自主精力都较充足，宠物轻快地伸展。"
        case .demo: return "这是独立演示心情，不读取或同步个人健康数据。"
        }
    }
}

/// A phone-derived game projection, never raw health values, clinical scores or routine history.
struct PhonePetSnapshot: Codable, Equatable, Hashable, Sendable {
    var schemaVersion = 1
    let species: Species
    let rarity: PetRarity
    var mood: PetMood
    var reason: PetMoodReason
    let generatedAt: Date
    let healthUpdatedAt: Date?
    let isDemo: Bool
    var growthStage: PetGrowthStage? = nil // Optional for compatibility with the original watch projection.
    static let lifetime: TimeInterval = 24 * 3600
    func effective(at now: Date = Date()) -> Self {
        guard !isDemo else { return self }
        guard let date = healthUpdatedAt else { var copy = self; copy.mood = .waiting; copy.reason = .noData; return copy }
        guard now.timeIntervalSince(date) >= -300 && now.timeIntervalSince(date) < Self.lifetime else {
            var copy = self; copy.mood = .waiting; copy.reason = .stale; return copy
        }
        return self
    }
    static func waiting(species: Species = .ori, rarity: PetRarity = .n) -> Self {
        .init(species: species, rarity: rarity, mood: .waiting, reason: .noData, generatedAt: .distantPast, healthUpdatedAt: nil, isDemo: false)
    }
    static func demo(pet: PrivatePet, mood: PetMood = .happy, at now: Date = Date(), level: Int = 1) -> Self {
        .init(species: pet.species, rarity: pet.rarity, mood: mood, reason: .demo, generatedAt: now, healthUpdatedAt: now, isDemo: true, growthStage: .at(level: level))
    }
    static func make(health: HealthSnapshot, energy: Energy, goal: Int, pet: PrivatePet, now: Date = Date(), level: Int = 1) -> Self {
        let values = [health.steps, health.exerciseMinutes, health.sleepHours].compactMap { $0 }.filter { $0.isFinite && $0 >= 0 }
        guard !values.isEmpty else {
            return .init(species: pet.species, rarity: pet.rarity, mood: .waiting, reason: .noData, generatedAt: now, healthUpdatedAt: nil, isDemo: false, growthStage: .at(level: level))
        }
        let sleep = health.sleepHours.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
        let baseline = health.sleepBaselineHours.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        let activity = health.exerciseMinutes.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
        let shortRest = sleep.map { $0 < (baseline.map { $0 * 0.85 } ?? 6) } ?? false
        let rested = sleep.map { $0 >= (baseline.map { $0 * 0.9 } ?? 7) } ?? false
        let target = Double(min(90, max(10, goal)))
        let mood: PetMood, reason: PetMoodReason
        if shortRest { mood = .sleepy; reason = .shortRest }
        else if energy == .low || (activity ?? 0) >= target { mood = .calm; reason = .recovery }
        else if rested && energy == .bright && activity != nil && activity! < target / 2 { mood = .energetic; reason = .explore }
        else if rested { mood = .happy; reason = .goodRhythm }
        else if (activity ?? 0) > 0 || (health.steps ?? 0) > 0 { mood = .happy; reason = .gentleActivity }
        else { mood = .calm; reason = .recovery }
        return Self(species: pet.species, rarity: pet.rarity, mood: mood, reason: reason, generatedAt: now, healthUpdatedAt: health.fetchedAt, isDemo: false, growthStage: .at(level: level)).effective(at: now)
    }
}

struct PetMotionFrame: Equatable {
    var x = 0.0
    var y = 0.0
    var rotation = 0.0
    var scaleX = 1.0
    var scaleY = 1.0
    static let duration = 2.0
    static func at(_ elapsed: TimeInterval, mood: PetMood) -> Self {
        guard elapsed.isFinite && elapsed > 0 && elapsed < duration else { return .init() }
        let t = elapsed / duration, envelope = sin(.pi * t)
        switch mood {
        case .happy: return .init(x: sin(t * 4 * .pi) * 3 * envelope, y: -abs(sin(t * 3 * .pi)) * 9 * envelope, rotation: sin(t * 4 * .pi) * 6 * envelope, scaleX: 1 + sin(t * 6 * .pi) * 0.035 * envelope, scaleY: 1 - sin(t * 6 * .pi) * 0.035 * envelope)
        case .energetic: return .init(y: -sin(.pi * t) * 18, rotation: sin(t * 2 * .pi) * 8 * envelope, scaleX: 1 - envelope * 0.045, scaleY: 1 + envelope * 0.075)
        case .sleepy: return .init(y: envelope * 3, rotation: envelope * 7, scaleX: 1 + envelope * 0.045, scaleY: 1 - envelope * 0.045)
        case .calm: return .init(y: -envelope * 2, scaleX: 1 + envelope * 0.025, scaleY: 1 + envelope * 0.025)
        case .waiting: return .init(rotation: sin(t * 2 * .pi) * 3 * envelope)
        }
    }
}
