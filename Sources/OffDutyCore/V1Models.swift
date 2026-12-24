import Foundation

enum PetRarity: String, Codable, CaseIterable, Identifiable, Sendable {
    case n = "N", r = "R", sr = "SR", ssr = "SSR", hidden = "隐藏"
    var id: String { rawValue }
    var rank: Int { Self.allCases.firstIndex(of: self)! }
    var title: String { ["普通", "稀有", "史诗", "典藏", "隐藏款"][rank] }
    var next: Self? { rank < 3 ? Self.allCases[rank + 1] : nil }
    var fusionCost: Int? { [10, 25, 60, nil, nil][rank] }
}

enum EggTier: Int, Codable, CaseIterable, Identifiable, Sendable {
    case e1 = 1, e2, e3, e4
    var id: Int { rawValue }
    var name: String { ["朔光蛋", "月辉蛋", "星云蛋", "极光蛋"][rawValue - 1] }
    var odds: [Double] {
        [[70,24,5,1,0], [55,32,10,2.5,0.5], [40,35,20,4,1], [25,35,30,8,2]][rawValue - 1]
    }
    static let artOdds: [Double] = [70,24,5,0.9,0.1]
    static func draw(odds: [Double], roll: Double, pity: Bool) -> PetRarity {
        let weights = odds.enumerated().map { pity && $0.offset < 2 ? 0 : $0.element }
        let total = weights.reduce(0, +)
        var cursor = min(0.999999999, max(0, roll)) * total
        for (index, weight) in weights.enumerated() {
            if cursor < weight { return PetRarity.allCases[index] }
            cursor -= weight
        }
        return .ssr
    }
}

extension Species {
    var element: String {
        switch self {
        case .nimo: return "月系"; case .velo: return "星系"; case .mori: return "森系"; case .nimbus: return "云系"
        case .thunder: return "电系"; case .blaze: return "火系"; case .ori: return "灵系"; case .sprout: return "草系"; case .aqua: return "水系"
        }
    }
    var v1Name: String {
        switch self {
        case .nimo: return "星梦月兔"; case .velo: return "星夜灵灵"; case .mori: return "晶花精灵"; case .nimbus: return "云朵眠眠"
        case .thunder: return "闪锐"; case .blaze: return "焰王"; case .ori: return "星梦"; case .sprout: return "芽芽"; case .aqua: return "涟霓"
        }
    }
}

enum PetGrowthStage: String, Codable, CaseIterable, Identifiable, Sendable {
    case baby, growing, awakened
    var id: String { rawValue }
    var title: String { self == .baby ? "幼体" : self == .growing ? "成长体" : "觉醒体" }
    var column: Int { Self.allCases.firstIndex(of: self)! }
    static func at(level: Int) -> Self { level >= 20 ? .awakened : level >= 5 ? .growing : .baby }
}

enum GrowthPath: String, Codable, CaseIterable, Identifiable, Sendable {
    case explore = "探索", restore = "休养", balance = "平衡"
    var id: String { rawValue }
    var story: String {
        switch self {
        case .explore: return "把今天的一点好奇，收进我们的星光地图。"
        case .restore: return "把世界调成静音，陪你慢慢充电。"
        case .balance: return "走一段，也停一停，按自己的节奏一起长大。"
        }
    }
}

struct PrivatePet: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let species: Species
    let rarity: PetRarity
    let acquiredAt: Date
    let origin: String
    var designID: String { species.rawValue + "-" + rarity.rawValue }
    var artwork: Collectible { .init(species: species, edition: rarity == .n ? .original : rarity == .r ? .moonlight : .aurora) }
    func xp(in events: [ActionCompletion]) -> Int {
        events.filter { ($0.companionID ?? "starter") == id }.count * WorldState.xpPerAction
    }
    func level(in events: [ActionCompletion]) -> Int { xp(in: events) / 120 + 1 }
    func stage(in events: [ActionCompletion]) -> String {
        let level = level(in: events)
        if species.isCore { return PetGrowthStage.at(level: level).title }
        return level >= 20 ? "星耀形态" : level >= 10 ? "共鸣形态" : level >= 5 ? "初绽形态" : "初见形态"
    }
}

struct WeeklyEgg: Identifiable, Equatable, Sendable {
    let id: String
    let start: Date
    let end: Date
    let settleAt: Date
    let validDays: Int
    let days28: Int
    var tier: EggTier? {
        validDays >= 6 && days28 >= 18 ? .e4 : validDays >= 5 ? .e3 : validDays >= 3 ? .e2 : validDays >= 1 ? .e1 : nil
    }
}

enum HabitCalendar {
    static func calendar(_ timeZoneID: String) -> Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = TimeZone(identifier: timeZoneID) ?? TimeZone(secondsFromGMT: 0)!
        result.firstWeekday = 2
        return result
    }
    static func day(_ date: Date, zone: String) -> String {
        let parts = calendar(zone).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
    static func weekStart(_ date: Date, zone: String) -> Date {
        let cal = calendar(zone)
        let day = cal.startOfDay(for: date)
        return cal.date(byAdding: .day, value: -(cal.component(.weekday, from: day) + 5) % 7, to: day)!
    }
    static func week(containing date: Date, events: [ActionCompletion], zone: String, completedPlanDays: [Date] = []) -> WeeklyEgg {
        let cal = calendar(zone), start = weekStart(date, zone: zone)
        let end = cal.date(byAdding: .day, value: 7, to: start)!
        let from28 = cal.date(byAdding: .day, value: -28, to: end)!
        let valid = events.filter { event in
            event.isEligible && event.duration >= Double(event.planMinutes ?? event.action.minutes) * 60
        }
        func count(_ from: Date) -> Int {
            let manual = valid.filter { $0.completedAt >= from && $0.completedAt < end }.map { day($0.completedAt, zone: zone) }
            let authorized = completedPlanDays.filter { $0 >= from && $0 < end }.map { day($0, zone: zone) }
            return Set(manual + authorized).count
        }
        return .init(id: day(start, zone: zone), start: start, end: end,
                     settleAt: cal.date(byAdding: .hour, value: 48, to: end)!, validDays: count(start), days28: count(from28))
    }
}

struct HatchClaim: Codable, Equatable, Identifiable, Sendable {
    let id: String // One immutable claim per account week, independent of the claimed tier.
    let tier: EggTier
    let pet: PrivatePet
    let claimedAt: Date
}

struct FusionRecord: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let materialIDs: [String]
    let output: PrivatePet
    let createdAt: Date
}

struct PetPreference: Codable, Equatable, Sendable {
    var path: GrowthPath = .balance
    var locked = false
    var updatedAt = Date(timeIntervalSince1970: 0)
}

/// Private companion ledger. It contains no HealthKit readings or wellness scores.
/// Only the phone exposes hatching/fusion; Watch reads the merged ledger and records actions.
struct HabitatState: Codable, Equatable, Sendable {
    var timeZoneID = TimeZone.current.identifier
    var calendarCreatedAt = Date()
    var starterSpecies = Species.ori
    var starterChosenAt: Date? = nil
    var hatches: [String: HatchClaim] = [:]
    var fusions: [String: FusionRecord] = [:]
    var preferences: [String: PetPreference] = [:]
    var selectedID = "starter"
    var selectedAt = Date(timeIntervalSince1970: 0)
    // Only the fact that a chosen activity plan was completed, never the reading or its magnitude.
    var healthPlanDays: [String: Date]? = nil
    var completedPlanDays: [Date] { Array((healthPlanDays ?? [:]).values) }
    func week(containing date: Date, events: [ActionCompletion]) -> WeeklyEgg {
        HabitCalendar.week(containing: date, events: events, zone: timeZoneID, completedPlanDays: completedPlanDays)
    }
    var starter: PrivatePet { .init(id: "starter", species: starterSpecies, rarity: .n, acquiredAt: Date(timeIntervalSince1970: 0), origin: "入门伙伴 · N") }
    var misses: Int {
        var result = 0
        for hatch in hatches.values.sorted(by: { ($0.claimedAt, $0.id) < ($1.claimedAt, $1.id) }).reversed() {
            if hatch.pet.rarity.rank >= 2 { break }
            result += 1
        }
        return result
    }
    private var basePets: [PrivatePet] {
        [starter] + hatches.values.sorted { ($0.claimedAt, $0.id) < ($1.claimedAt, $1.id) }.map(\.pet)
    }
    private var resolved: (pets: [PrivatePet], dust: Int, accepted: Set<String>) {
        var pets = basePets, seen = Set<String>(), dust = 0, accepted = Set<String>()
        for pet in pets { if !seen.insert(pet.designID).inserted { dust += 25 } }
        for record in fusions.values.sorted(by: { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }) {
            let ids = Set(record.materialIDs), materials = pets.filter { ids.contains($0.id) }
            guard ids.count == 3, materials.count == 3, let first = materials.first,
                  let next = first.rarity.next, let cost = first.rarity.fusionCost, dust >= cost,
                  materials.allSatisfy({ $0.species == first.species && $0.rarity == first.rarity }),
                  pets.filter({ $0.designID == first.designID }).count > 3,
                  record.output.species == first.species, record.output.rarity == next,
                  record.output.id == "fusion-" + record.id else { continue }
            pets.removeAll { ids.contains($0.id) }
            pets.append(record.output); dust -= cost; accepted.insert(record.id)
        }
        return (pets, dust, accepted)
    }
    var pets: [PrivatePet] { resolved.pets }
    var dust: Int { resolved.dust }
    var selected: PrivatePet { pets.first { $0.id == selectedID } ?? starter }
    var discovered: Int { Set(pets.map(\.designID)).count }
    func preference(_ pet: PrivatePet) -> PetPreference { preferences[pet.id] ?? .init() }
    func readyWeeks(events: [ActionCompletion], now: Date = Date()) -> [WeeklyEgg] {
        let days = events.filter { $0.completedAt <= now }.map(\.completedAt) + completedPlanDays.filter { $0 <= now }
        let weeks = Set(days.map { HabitCalendar.weekStart($0, zone: timeZoneID) })
        return weeks.sorted().map { week(containing: $0, events: events) }
            .filter { $0.tier != nil && $0.settleAt <= now && hatches[$0.id] == nil }
    }
    @discardableResult
    mutating func hatch(_ week: WeeklyEgg, species: Species, roll: Double, at now: Date = Date()) -> PrivatePet? {
        guard let tier = week.tier, week.settleAt <= now, hatches[week.id] == nil else { return nil }
        let rarity = EggTier.draw(odds: tier.odds, roll: roll, pity: misses >= 9)
        let pet = PrivatePet(id: "egg-" + week.id, species: species, rarity: rarity, acquiredAt: now, origin: "\(tier.name) · 私人孵化")
        hatches[week.id] = .init(id: week.id, tier: tier, pet: pet, claimedAt: now)
        return pet
    }
    func materials(species: Species, rarity: PetRarity) -> [PrivatePet] {
        let candidates = pets.filter { $0.species == species && $0.rarity == rarity }
            .sorted { ($0.acquiredAt, $0.id) < ($1.acquiredAt, $1.id) }
        // Always retain one copy, even when none is currently equipped.
        let retained = candidates.contains(where: { $0.id == selectedID || preference($0).locked }) ? nil : candidates.first?.id
        return candidates.filter { $0.id != selectedID && $0.id != retained && !preference($0).locked }
    }
    @discardableResult
    mutating func fuse(species: Species, rarity: PetRarity, at now: Date = Date(), id: String = UUID().uuidString) -> PrivatePet? {
        guard fusions[id] == nil, let next = rarity.next, let cost = rarity.fusionCost, dust >= cost else { return nil }
        let materials = Array(materials(species: species, rarity: rarity).prefix(3))
        guard materials.count == 3 else { return nil }
        let pet = PrivatePet(id: "fusion-" + id, species: species, rarity: next, acquiredAt: now, origin: "共鸣融合 · \(rarity.rawValue) × 3")
        fusions[id] = .init(id: id, materialIDs: materials.map(\.id), output: pet, createdAt: now)
        guard resolved.accepted.contains(id) else { fusions[id] = nil; return nil }
        return pet
    }
    mutating func select(_ pet: PrivatePet, at now: Date = Date()) {
        guard pets.contains(where: { $0.id == pet.id }) else { return }
        selectedID = pet.id; selectedAt = now
    }
    mutating func setPreference(_ pet: PrivatePet, path: GrowthPath? = nil, locked: Bool? = nil, at now: Date = Date()) {
        var value = preference(pet)
        if let path { value.path = path }; if let locked { value.locked = locked }
        value.updatedAt = now; preferences[pet.id] = value
    }
    mutating func merge(_ other: Self) {
        let epoch = Date(timeIntervalSince1970: 0)
        if (other.starterChosenAt ?? epoch, other.starterSpecies.rawValue) > (starterChosenAt ?? epoch, starterSpecies.rawValue) {
            starterSpecies = other.starterSpecies; starterChosenAt = other.starterChosenAt
        }
        // Stable tie breaks make repeated/offline deliveries converge, including conflicting fusion spends.
        for (key, value) in other.hatches {
            if let old = hatches[key] {
                let a = (value.claimedAt, value.pet.rarity.rank, value.pet.species.rawValue)
                let b = (old.claimedAt, old.pet.rarity.rank, old.pet.species.rawValue)
                if a < b { hatches[key] = value }
            } else { hatches[key] = value }
        }
        for (key, value) in other.fusions {
            if let old = fusions[key] {
                if (value.createdAt, value.materialIDs.sorted().joined()) < (old.createdAt, old.materialIDs.sorted().joined()) { fusions[key] = value }
            } else { fusions[key] = value }
        }
        for (key, value) in other.preferences {
            if let old = preferences[key] {
                if (value.updatedAt, value.path.rawValue, value.locked ? 1 : 0) > (old.updatedAt, old.path.rawValue, old.locked ? 1 : 0) { preferences[key] = value }
            } else { preferences[key] = value }
        }
        for (key, date) in other.healthPlanDays ?? [:] {
            if healthPlanDays == nil { healthPlanDays = [:] }
            let previous = healthPlanDays?[key] ?? date
            healthPlanDays?[key] = min(previous, date)
        }
        if (other.selectedAt, other.selectedID) > (selectedAt, selectedID) { selectedID = other.selectedID; selectedAt = other.selectedAt }
        // Keep the earliest initialized account calendar, independent of the receiving device.
        if (other.calendarCreatedAt, other.timeZoneID) < (calendarCreatedAt, timeZoneID) {
            calendarCreatedAt = other.calendarCreatedAt; timeZoneID = other.timeZoneID
        }
    }
    static func demo(now: Date = Date()) -> Self {
        var result = Self()
        for index in 0..<9 {
            let pet = PrivatePet(id: "demo-\(index)", species: index < 5 ? .nimo : Species.legacySpecies[(index - 5) % 4],
                                 rarity: index < 5 ? .r : .n, acquiredAt: now.addingTimeInterval(Double(index - 40) * 86400), origin: "DEMO · 私人孵化")
            result.hatches[pet.id] = .init(id: pet.id, tier: .e2, pet: pet, claimedAt: pet.acquiredAt)
        }
        result.selectedID = "starter"
        result.addCoreDemoPets(now: now)
        return result
    }
    mutating func addCoreDemoPets(now: Date = Date()) {
        guard hatches["vitamon-demo-ori"] == nil else { return }
        for species in Species.coreSpecies {
            let id = "vitamon-demo-" + species.rawValue
            let pet = PrivatePet(id: id, species: species, rarity: .n, acquiredAt: now, origin: "DEMO · 核心伙伴系列")
            hatches[id] = .init(id: id, tier: .e1, pet: pet, claimedAt: now)
        }
        for index in 0..<5 {
            let id = "vitamon-demo-ori-r-\(index)"
            let pet = PrivatePet(id: id, species: .ori, rarity: .r, acquiredAt: now, origin: "DEMO · 培养副本")
            hatches[id] = .init(id: id, tier: .e2, pet: pet, claimedAt: now)
        }
        if selectedID == "starter" && !starterSpecies.isCore { selectedID = "vitamon-demo-ori" }
    }
}

/// Kept in the local AppDocument, never included in WatchConnectivity or artwork exports.
struct CareDay: Codable, Equatable, Sendable {
    let day: String
    var rest: Double?
    var checkedIn = false
}

struct PetWellness: Equatable, Sendable {
    let activity: Double?
    let rest: Double?
    let companionship: Double?
    var total: Int? {
        let pairs: [(Double?, Double)] = [(activity, 0.4), (rest, 0.4), (companionship, 0.2)]
        let available = pairs.compactMap { value, weight -> (Double, Double)? in value.map { ($0, weight) } }
        guard available.count >= 2 else { return nil }
        return Int((available.reduce(0) { $0 + $1.0 * $1.1 } / available.reduce(0) { $0 + $1.1 }).rounded())
    }
    var status: String { total.map { $0 >= 70 ? "焕活" : $0 >= 40 ? "平稳" : "休养" } ?? "等待更多陪伴" }
    static func evaluate(events: [ActionCompletion], journal: [CareDay], zone: String, now: Date = Date(), completedPlanDays: [Date] = []) -> Self {
        let cal = HabitCalendar.calendar(zone), today = cal.startOfDay(for: now)
        let start = cal.date(byAdding: .day, value: -6, to: today)!
        let recent = events.filter { $0.isEligible && $0.completedAt >= start && $0.completedAt <= now }
        let validDays = Set(recent.filter { $0.duration >= Double($0.planMinutes ?? $0.action.minutes) * 60 }.map { HabitCalendar.day($0.completedAt, zone: zone) } + completedPlanDays.filter { $0 >= start && $0 <= now }.map { HabitCalendar.day($0, zone: zone) })
        let keys = Set((0..<7).map { HabitCalendar.day(cal.date(byAdding: .day, value: -$0, to: today)!, zone: zone) })
        let logs = journal.filter { keys.contains($0.day) }
        var restByDay: [String: Double] = [:]
        for log in logs { if let rest = log.rest, rest.isFinite { restByDay[log.day] = min(100, max(0, rest)) } }
        for event in recent where event.action == .rest || event.action == .stretch {
            let day = HabitCalendar.day(event.completedAt, zone: zone)
            restByDay[day] = max(restByDay[day] ?? 0, 100)
        }
        return .init(activity: recent.isEmpty && validDays.isEmpty ? nil : Double(validDays.count) / 7 * 100,
                     rest: restByDay.isEmpty ? nil : restByDay.values.reduce(0, +) / Double(restByDay.count),
                     companionship: logs.contains(where: \.checkedIn) ? Double(Set(logs.filter(\.checkedIn).map(\.day)).count) / 7 * 100 : nil)
    }
}
