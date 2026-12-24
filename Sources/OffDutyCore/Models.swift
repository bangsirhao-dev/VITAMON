import Foundation

enum Species: String, Codable, CaseIterable, Identifiable, Sendable {
    case nimo, velo, mori, nimbus
    case thunder, blaze, ori, sprout, aqua
    static let coreSpecies: [Self] = [.thunder, .blaze, .ori, .sprout, .aqua]
    static let legacySpecies: [Self] = [.nimo, .velo, .mori, .nimbus]
    var isCore: Bool { Self.coreSpecies.contains(self) }
    var id: String { rawValue }
    var name: String {
        switch self {
        case .nimo: return "Lunara"
        case .velo: return "Nocti"
        case .mori: return "Florin"
        case .nimbus: return "Nimbus"
        case .thunder: return "THUNDER"
        case .blaze: return "BLAZE"
        case .ori: return "ORI"
        case .sprout: return "SPROUT"
        case .aqua: return "AQUA"
        }
    }
    var assetName: String { "pet-" + name.lowercased() }
    var title: String {
        switch self {
        case .nimo: return "月光精灵"
        case .velo: return "星夜守护者"
        case .mori: return "水晶花灵"
        case .nimbus: return "云朵梦游家"
        case .thunder: return "电光守护者"
        case .blaze: return "焰心守护者"
        case .ori: return "星光灵系伙伴"
        case .sprout: return "自然草系伙伴"
        case .aqua: return "流水守护者"
        }
    }
    var note: String {
        switch self {
        case .nimo: return "把世界调成静音，陪你慢慢充电。"
        case .velo: return "一点点好奇，就能发现生活的光。"
        case .mori: return "不必急着长大，每一步都算数。"
        case .nimbus: return "把烦恼放进云里，做一个轻轻的梦。"
        case .thunder: return "由能量凝结而生，充满速度与灵感。"
        case .blaze: return "源于炽热的核心，拥有强大的能量与守护欲。"
        case .ori: return "来自星光的精灵，温柔、聪慧，与你共鸣。"
        case .sprout: return "从自然中诞生，温柔、好奇且充满生命力。"
        case .aqua: return "与水流共鸣，兼具力量与从容的气质。"
        }
    }
    var symbol: String {
        switch self {
        case .nimo: return "moon.stars.fill"
        case .velo: return "bolt.fill"
        case .mori: return "leaf.fill"
        case .nimbus: return "cloud.fill"
        case .thunder: return "bolt.fill"
        case .blaze: return "flame.fill"
        case .ori: return "sparkles"
        case .sprout: return "leaf.fill"
        case .aqua: return "drop.fill"
        }
    }
    var rarity: ArtRarity {
        switch self {
        case .nimo: return .legendary
        case .velo: return .epic
        case .mori: return .rare
        case .nimbus: return .uncommon
        case .thunder, .blaze, .ori, .sprout, .aqua: return .uncommon
        }
    }
}

enum ArtRarity: String, CaseIterable, Identifiable, Sendable {
    case legendary = "Legendary", epic = "Epic", rare = "Rare", uncommon = "Uncommon"
    var id: String { rawValue }
}

enum GuidanceMode: String, CaseIterable, Identifiable, Sendable {
    case reset = "Reset", move = "Move", push = "Push"
    var id: String { rawValue }
    var symbol: String { self == .reset ? "moon.fill" : self == .move ? "figure.walk" : "bolt.fill" }
    var caption: String { self == .reset ? "休息与恢复" : self == .move ? "轻动与平衡" : "按节奏探索" }
    var action: ActionKind { self == .reset ? .rest : self == .move ? .walk : .run }
    static func forAction(_ action: ActionKind) -> Self {
        switch action { case .rest, .stretch: return .reset; case .walk: return .move; case .run: return .push }
    }
}

enum ArtEdition: String, Codable, CaseIterable, Identifiable, Sendable {
    case original, moonlight, aurora
    var id: String { rawValue }
    var series: String { self == .original ? "Series 01 — First Light" : self == .moonlight ? "Series 02 — Moonlight" : "Series 03 — Aurora" }
    var name: String {
        switch self {
        case .original: return "初见系列"
        case .moonlight: return "月光漫游"
        case .aurora: return "极光来信"
        }
    }
}

struct Collectible: Identifiable, Hashable, Sendable {
    let species: Species
    let edition: ArtEdition
    var id: String { "\(species.rawValue)-\(edition.rawValue)" }
    var name: String { "\(species.name) · \(edition.name)" }
    var number: String { String(format: "%03d", (Self.catalog.firstIndex(where: { $0.id == id }) ?? 0) + 1) }
    static let catalog = Species.legacySpecies.flatMap { species in
        ArtEdition.allCases.map { Collectible(species: species, edition: $0) }
    }
    static func find(_ id: String) -> Collectible { catalog.first { $0.id == id } ?? catalog[0] }
}

enum Energy: String, CaseIterable, Codable, Identifiable, Sendable {
    case low, balanced, bright
    var id: String { rawValue }
    var title: String {
        switch self {
        case .low: return "想休息"
        case .balanced: return "还不错"
        case .bright: return "有活力"
        }
    }
    var symbol: String {
        switch self {
        case .low: return "moon.fill"
        case .balanced: return "cloud.sun.fill"
        case .bright: return "sun.max.fill"
        }
    }
}

enum ActionKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case walk, stretch, rest, run
    var id: String { rawValue }
    var title: String {
        switch self {
        case .walk: return "出去走走"
        case .stretch: return "舒展一下"
        case .rest: return "留白五分钟"
        case .run: return "轻松慢跑"
        }
    }
    var subtitle: String {
        switch self {
        case .walk: return "让脚步，带走一点疲惫"
        case .stretch: return "给紧绷的身体一点空间"
        case .rest: return "放下屏幕，按自己的节奏呼吸"
        case .run: return "用舒服的节奏，跑进晚风里"
        }
    }
    var minutes: Int {
        switch self {
        case .walk: return 20
        case .stretch: return 8
        case .rest: return 5
        case .run: return 15
        }
    }
    var symbol: String {
        switch self {
        case .walk: return "figure.walk"
        case .stretch: return "figure.flexibility"
        case .rest: return "wind"
        case .run: return "figure.run"
        }
    }
    var isWorkout: Bool { self != .rest }
}

struct HealthSnapshot: Codable, Equatable, Sendable {
    var steps: Double?
    var exerciseMinutes: Double?
    var sleepHours: Double?
    var activityBaselineMinutes: Double?
    var sleepBaselineHours: Double?
    var fetchedAt: Date
    static var empty: Self { .init(fetchedAt: Date()) }
    // A stable fixture: changing its timestamp during body evaluation retriggers SwiftUI tasks.
    static let demo = Self(steps: 4826, exerciseMinutes: 18, sleepHours: 7.2, activityBaselineMinutes: 15.2542, sleepBaselineHours: 6.4286, fetchedAt: Date())
    var activityTrend: Double? {
        guard let today = exerciseMinutes, let baseline = activityBaselineMinutes, baseline > 0 else { return nil }
        return (today - baseline) / baseline * 100
    }
    var sleepTrend: Double? {
        guard let latest = sleepHours, let baseline = sleepBaselineHours, baseline > 0 else { return nil }
        return (latest - baseline) / baseline * 100
    }
}

struct NextMove: Equatable, Sendable {
    let action: ActionKind
    let reason: String
    var mode: GuidanceMode { .forAction(action) }
    static func recommend(health: HealthSnapshot, energy: Energy, dailyGoal: Int) -> Self {
        if energy == .low {
            return .init(action: .rest, reason: "你今天想休息。给自己五分钟留白，也是在照顾自己。")
        }
        if let sleep = health.sleepHours, sleep < 6 {
            return .init(action: .stretch, reason: "最近一晚可读取的睡眠记录较少，今天可以选择轻一点的活动。")
        }
        if let minutes = health.exerciseMinutes, minutes >= Double(dailyGoal) {
            return .init(action: .rest, reason: "今天的活动已达到你设定的目标。休息，也值得被记录。")
        }
        if health.steps == nil && health.exerciseMinutes == nil {
            return .init(action: .walk, reason: "暂时没有可读取的活动数据。这是一条通用建议，你可以随时换成休息。")
        }
        if energy == .bright, let sleep = health.sleepHours, sleep >= 7,
           let minutes = health.exerciseMinutes, minutes < Double(dailyGoal) / 2 {
            return .init(action: .run, reason: "你自评有活力，最近可读睡眠记录较充足。若身体感觉舒适，可以选择一次轻松慢跑，也随时可以换成散步。")
        }
        return .init(action: .walk, reason: "根据你今天的活动记录和「\(energy.title)」状态，留一点时间轻松走走吧。")
    }
}

enum CompletionSource: String, Codable, Sendable {
    case phone, watch
    var title: String { self == .phone ? "iPhone 自主记录" : "Apple Watch" }
}

struct ActionCompletion: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    let action: ActionKind
    let completedAt: Date
    let duration: TimeInterval
    let source: CompletionSource
    var companionID: String? = nil
    var planMinutes: Int? = nil
    var isEligible: Bool { duration.isFinite && duration >= 300 && duration <= 24 * 3600 }
}

struct ActiveAction: Codable, Sendable {
    let id: UUID
    let kind: ActionKind
    var elapsedBeforePause: TimeInterval = 0
    var resumedAt: Date?
    var companionID: String? = nil
    var isPaused: Bool { resumedAt == nil }
    func elapsed(at date: Date = Date()) -> TimeInterval {
        max(0, elapsedBeforePause + (resumedAt.map { date.timeIntervalSince($0) } ?? 0))
    }
    mutating func pause(at date: Date = Date()) {
        elapsedBeforePause = elapsed(at: date)
        resumedAt = nil
    }
    mutating func resume(at date: Date = Date()) { if isPaused { resumedAt = date } }
}

/// This payload deliberately contains no raw HealthKit samples, heart rate or sleep data.
struct WorldState: Codable, Equatable, Sendable {
    var schemaVersion = 1
    var completions: [ActionCompletion] = []
    var openedCapsules: [String: Date] = [:]
    var selectedItemID = "nimo-original"
    var selectionUpdatedAt = Date(timeIntervalSince1970: 0)
    var resetAt = Date(timeIntervalSince1970: 0)
    /// Locks rewards to their catalog version so adding characters cannot alter old collections.
    var catalogVersion = 2
    var claimedItems: [String: String] = [:]
    var habitat = HabitatState()

    init() {}
    private enum CodingKeys: String, CodingKey {
        case schemaVersion, completions, openedCapsules, selectedItemID, selectionUpdatedAt, resetAt, catalogVersion, claimedItems, habitat
    }
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try values.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        completions = try values.decodeIfPresent([ActionCompletion].self, forKey: .completions) ?? []
        openedCapsules = try values.decodeIfPresent([String: Date].self, forKey: .openedCapsules) ?? [:]
        selectedItemID = try values.decodeIfPresent(String.self, forKey: .selectedItemID) ?? "nimo-original"
        selectionUpdatedAt = try values.decodeIfPresent(Date.self, forKey: .selectionUpdatedAt) ?? Date(timeIntervalSince1970: 0)
        resetAt = try values.decodeIfPresent(Date.self, forKey: .resetAt) ?? Date(timeIntervalSince1970: 0)
        catalogVersion = try values.decodeIfPresent(Int.self, forKey: .catalogVersion) ?? 1
        claimedItems = try values.decodeIfPresent([String: String].self, forKey: .claimedItems) ?? [:]
        habitat = try values.decodeIfPresent(HabitatState.self, forKey: .habitat) ?? HabitatState()
        for id in openedCapsules.keys where claimedItems[id] == nil {
            claimedItems[id] = Self.reward(for: id, catalogVersion: catalogVersion).id
        }
        catalogVersion = 2
    }

    static let dailyXPEventLimit = 3
    static let xpPerAction = 30
    static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }
    static func dayKey(_ date: Date) -> String {
        let components = utcCalendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year!, components.month!, components.day!)
    }
    var rewardedEvents: [ActionCompletion] {
        Dictionary(grouping: completions.filter(\.isEligible), by: { Self.dayKey($0.completedAt) })
            .values.flatMap { events in
                events.sorted { ($0.completedAt, $0.id.uuidString) < ($1.completedAt, $1.id.uuidString) }
                    .prefix(Self.dailyXPEventLimit)
            }
    }
    var xp: Int { rewardedEvents.count * Self.xpPerAction }
    var level: Int { xp / 120 + 1 }
    var levelProgress: Double { Double(xp % 120) / 120 }
    var growthTitle: String {
        guard rewardedEvents.count >= 3 else { return "初见 · 故事刚刚开始" }
        let recovery = rewardedEvents.filter { $0.action == .rest || $0.action == .stretch }.count
        let movement = rewardedEvents.count - recovery
        if recovery > movement + 1 { return "梦境形态 · 在休息中生长" }
        if movement > recovery + 1 { return "逐光形态 · 在探索中生长" }
        return "平衡形态 · 按自己的节奏生长"
    }
    var capsuleIDs: [String] { Set(completions.filter(\.isEligible).map { Self.dayKey($0.completedAt) }).sorted() }
    var availableCapsuleIDs: [String] { capsuleIDs.filter { openedCapsules[$0] == nil } }
    static func reward(for capsuleID: String, catalogVersion: Int = 2) -> Collectible {
        // Stable on both devices; no paid draws, pricing or health-based rarity.
        let hash = capsuleID.utf8.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
        let catalog = catalogVersion < 2 ? Array(Collectible.catalog.prefix(9)) : Collectible.catalog
        return catalog[Int(hash % UInt64(catalog.count))]
    }
    var ownedItemIDs: Set<String> {
        Set(["nimo-original"] + openedCapsules.keys.filter { capsuleIDs.contains($0) }.map { claimedItems[$0] ?? Self.reward(for: $0, catalogVersion: catalogVersion).id })
    }
    var selectedItem: Collectible { Collectible.find(ownedItemIDs.contains(selectedItemID) ? selectedItemID : "nimo-original") }
    var stardust: Int { max(0, openedCapsules.count - (ownedItemIDs.count - 1)) * 25 }

    @discardableResult
    mutating func complete(_ event: ActionCompletion) -> Bool {
        guard event.isEligible, event.completedAt >= resetAt,
              !completions.contains(where: { $0.id == event.id }) else { return false }
        completions.append(event)
        return true
    }
    mutating func select(_ item: Collectible, at date: Date = Date()) {
        guard ownedItemIDs.contains(item.id) else { return }
        selectedItemID = item.id
        selectionUpdatedAt = date
    }
    @discardableResult
    mutating func openCapsule(at date: Date = Date()) -> Collectible? {
        guard let id = availableCapsuleIDs.first else { return nil }
        openedCapsules[id] = date
        let item = Self.reward(for: id)
        claimedItems[id] = item.id
        return item
    }
    mutating func merge(_ other: Self) {
        guard other.schemaVersion == schemaVersion else { return }
        if other.resetAt > resetAt { self = other; return }
        if other.resetAt < resetAt { return }
        habitat.merge(other.habitat)
        var unique = Dictionary(completions.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for event in other.completions where event.isEligible && event.completedAt >= resetAt {
            if let existing = unique[event.id] {
                // Deterministic tie break, including repeated deliveries from background transfers.
                let incomingKey = (event.completedAt, event.action.rawValue, event.duration, event.source.rawValue, event.companionID ?? "starter", event.planMinutes ?? event.action.minutes)
                let existingKey = (existing.completedAt, existing.action.rawValue, existing.duration, existing.source.rawValue, existing.companionID ?? "starter", existing.planMinutes ?? existing.action.minutes)
                if incomingKey < existingKey { unique[event.id] = event }
            } else { unique[event.id] = event }
        }
        completions = unique.values.sorted { $0.id.uuidString < $1.id.uuidString }
        for (id, date) in other.openedCapsules where capsuleIDs.contains(id) {
            let otherItem = other.claimedItems[id] ?? Self.reward(for: id, catalogVersion: other.catalogVersion).id
            let ourItem = claimedItems[id] ?? Self.reward(for: id, catalogVersion: catalogVersion).id
            if openedCapsules[id] == nil || date < openedCapsules[id]! || (date == openedCapsules[id]! && otherItem < ourItem) {
                claimedItems[id] = otherItem
            } else { claimedItems[id] = ourItem }
            openedCapsules[id] = min(openedCapsules[id] ?? date, date)
        }
        let otherWins = other.selectionUpdatedAt > selectionUpdatedAt ||
            (other.selectionUpdatedAt == selectionUpdatedAt && other.selectedItemID > selectedItemID)
        if otherWins && ownedItemIDs.contains(other.selectedItemID) {
            selectedItemID = other.selectedItemID
            selectionUpdatedAt = other.selectionUpdatedAt
        }
    }

    static func demo(now: Date = Date()) -> Self {
        var state = Self()
        state.habitat = .demo(now: now)
        for offset in 0..<8 {
            let day = utcCalendar.date(byAdding: .day, value: -offset, to: now)!
            let id = UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", offset))!
            state.complete(.init(id: id, action: offset % 3 == 0 ? .rest : .walk,
                                 completedAt: day, duration: 1200, source: .phone))
            if offset > 0 {
                state.openedCapsules[dayKey(day)] = day
                let fixture = offset <= Species.legacySpecies.count
                    ? Collectible(species: Species.legacySpecies[offset - 1], edition: .original)
                    : reward(for: dayKey(day))
                state.claimedItems[dayKey(day)] = fixture.id
            }
        }
        return state
    }
    var hatchProgress: Double { availableCapsuleIDs.isEmpty ? 0 : 1 }
    func energyPercent(at date: Date = Date()) -> Int {
        let todayCount = rewardedEvents.filter { Self.dayKey($0.completedAt) == Self.dayKey(date) }.count
        return min(100, 48 + todayCount * 24)
    }
}

struct AppSettings: Codable, Sendable {
    var hasOnboarded = false
    var isDemo = false
    var healthRequested = false
    var energy = Energy.balanced
    var dailyGoal = 30
}

struct AppDocument: Codable, Sendable {
    var schemaVersion = 1
    var settings = AppSettings()
    var personalWorld = WorldState()
    var demoWorld = WorldState.demo()
    var activeAction: ActiveAction?
    var personalCare: [CareDay]? = nil
    var demoCare: [CareDay]? = nil
}

/// Unions overlapping sleep segments so multiple devices cannot double count sleep.
enum SleepIntervals {
    static func nightlyHours(_ intervals: [DateInterval], calendar: Calendar = .current) -> [Date: Double] {
        var groups: [Date: [DateInterval]] = [:]
        for interval in intervals where interval.duration > 0 {
            var cursor = interval.start
            while cursor < interval.end {
                let shifted = calendar.date(byAdding: .hour, value: 6, to: cursor)!
                let key = calendar.startOfDay(for: shifted)
                let nextDay = calendar.date(byAdding: .day, value: 1, to: key)!
                let boundary = calendar.date(byAdding: .hour, value: -6, to: nextDay)!
                let end = min(interval.end, boundary)
                guard end > cursor else { break }
                groups[key, default: []].append(DateInterval(start: cursor, end: end))
                cursor = end
            }
        }
        return groups.mapValues { totalDuration($0) / 3600 }
    }
    static func totalDuration(_ intervals: [DateInterval]) -> TimeInterval {
        let sorted = intervals.filter { $0.duration > 0 }.sorted { $0.start < $1.start }
        guard var current = sorted.first else { return 0 }
        var total: TimeInterval = 0
        for interval in sorted.dropFirst() {
            if interval.start <= current.end {
                current = DateInterval(start: current.start, end: max(current.end, interval.end))
            } else { total += current.duration; current = interval }
        }
        return total + current.duration
    }
}

struct CollectionCertificate: Encodable, Sendable {
    let schema = "offduty.collectible.v1"
    let itemID: String
    let character: String
    let edition: String
    let chainStatus = "not_minted"
    // No health metrics, personal history, wallet, invented contract or transaction hash.
    init(item: Collectible) { itemID = item.id; character = item.species.name; edition = item.edition.rawValue }
}
