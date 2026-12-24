#if PORTABLE_CHECKS
import Foundation
#else
import XCTest
@testable import OffDutyCore
#endif

final class V1Tests: XCTestCase {
    private func date(_ value: String) -> Date { ISO8601DateFormatter().date(from: value)! }
    private func event(_ value: String, action: ActionKind = .rest, minutes: Int = 5, pet: String = "starter") -> ActionCompletion {
        .init(id: UUID(), action: action, completedAt: date(value), duration: Double(minutes * 60), source: .phone, companionID: pet, planMinutes: action.minutes)
    }
    func testWeeklyTiersAndLocalDays() {
        let zone = "America/Los_Angeles"
        let now = date("2026-11-23T12:00:00Z")
        let cal = HabitCalendar.calendar(zone)
        let start = HabitCalendar.weekStart(now, zone: zone)
        XCTAssertEqual(HabitCalendar.day(start, zone: zone), "2026-11-23")
        let end = cal.date(byAdding: .day, value: 7, to: start)!
        let records = (0..<28).map { day in
            ActionCompletion(id: UUID(), action: .rest, completedAt: end.addingTimeInterval(-Double(day+1)*86400+3600), duration: 300, source: .watch)
        }
        let highest = HabitCalendar.week(containing: start, events: records+records, zone: zone)
        XCTAssertEqual(highest.validDays, 7); XCTAssertEqual(highest.days28, 28); XCTAssertEqual(highest.tier, .e4)
        let short = [event("2026-11-24T12:00:00Z", action: .walk), event("2026-11-25T12:00:00Z")]
        XCTAssertEqual(HabitCalendar.week(containing: start, events: short, zone: zone).validDays, 1)
        XCTAssertEqual(HabitCalendar.week(containing: start, events: short, zone: zone).tier, .e1)
        let boundary = [event("2026-11-24T00:01:00Z"),event("2026-11-24T07:59:00Z")]
        XCTAssertEqual(HabitCalendar.week(containing: start, events: boundary, zone: zone).validDays, 1)
    }
    func testSettlementAndOneClaimPerWeek() {
        var habitat = HabitatState()
        habitat.timeZoneID = "Asia/Shanghai"
        let events = [event("2026-11-23T12:00:00Z")]
        let week = HabitCalendar.week(containing: events[0].completedAt, events: events, zone: habitat.timeZoneID)
        XCTAssertTrue(habitat.readyWeeks(events: events, now: week.end).isEmpty)
        XCTAssertNil(habitat.hatch(week, species: .nimo, roll: 0, at: week.settleAt.addingTimeInterval(-1)))
        XCTAssertEqual(habitat.readyWeeks(events: events, now: week.settleAt).count, 1)
        XCTAssertNotNil(habitat.hatch(week, species: .nimo, roll: 0, at: week.settleAt))
        XCTAssertNil(habitat.hatch(week, species: .mori, roll: .infinity, at: week.settleAt))
        XCTAssertTrue(habitat.readyWeeks(events: events, now: week.settleAt).isEmpty)
        XCTAssertEqual(habitat.hatches.count, 1)
    }
    func testOddsAndPity() {
        for tier in EggTier.allCases { XCTAssertEqual(tier.odds.reduce(0,+), 100) }
        XCTAssertEqual(EggTier.artOdds.reduce(0,+), 100)
        XCTAssertEqual(EggTier.draw(odds: EggTier.e1.odds, roll: 0.999, pity: false), .ssr)
        XCTAssertEqual(EggTier.draw(odds: EggTier.e2.odds, roll: 0.999, pity: false), .hidden)
        var habitat = HabitatState()
        for offset in 0..<10 {
            let start = date("2026-01-05T00:00:00Z").addingTimeInterval(Double(offset) * 7 * 86400)
            let week = WeeklyEgg(id: "week-\(offset)", start: start, end: start, settleAt: start, validDays: 1, days28: 1)
            let pet = habitat.hatch(week, species: .nimo, roll: 0, at: start)!
            XCTAssertEqual(pet.rarity, offset == 9 ? .sr : .n)
        }
        XCTAssertEqual(habitat.misses, 0)
    }
    func testIndependentGrowthAndWellness() {
        let now = date("2026-11-29T12:00:00Z")
        var world = WorldState()
        world.complete(event("2026-11-29T11:00:00Z"))
        world.complete(event("2026-11-29T11:10:00Z", pet: "other"))
        XCTAssertEqual(world.habitat.starter.xp(in: world.rewardedEvents), 30)
        let other = PrivatePet(id: "other", species: .mori, rarity: .hidden, acquiredAt: now, origin: "test")
        XCTAssertEqual(other.xp(in: world.rewardedEvents), 30)
        let missing = PetWellness.evaluate(events: [], journal: [], zone: "UTC", now: now)
        XCTAssertNil(missing.total); XCTAssertNil(missing.activity); XCTAssertNil(missing.rest)
        let onlyOne = PetWellness(activity: nil, rest: 80, companionship: nil)
        XCTAssertNil(onlyOne.total)
        XCTAssertEqual(PetWellness(activity: 100, rest: nil, companionship: 40).total, 80)
        let rest = PetWellness.evaluate(events: world.completions, journal: [], zone: "UTC", now: now)
        XCTAssertEqual(rest.rest, 100)
        XCTAssertNotNil(rest.total)
        XCTAssertEqual(other.rarity, .hidden)
    }
    func testFusionProtectionAndConvergence() throws {
        let now = date("2026-11-29T12:00:00Z")
        var initial = HabitatState.demo(now: now)
        XCTAssertEqual(initial.dust, 225)
        let locked = initial.pets.first { $0.id == "demo-0" }!
        initial.setPreference(locked, locked: true, at: now)
        let equipped = initial.pets.first { $0.id == "demo-1" }!
        initial.select(equipped, at: now)
        XCTAssertEqual(initial.materials(species: .nimo, rarity: .r).count, 3)
        var first = initial, second = initial
        let output = try XCTUnwrap(first.fuse(species: .nimo, rarity: .r, at: now, id: "a"))
        XCTAssertEqual(output.rarity, .sr); XCTAssertEqual(first.dust, 200)
        XCTAssertTrue(first.pets.contains { $0.id == locked.id }); XCTAssertTrue(first.pets.contains { $0.id == equipped.id })
        XCTAssertNil(first.fuse(species: .nimo, rarity: .r, at: now, id: "a"))
        XCTAssertNotNil(second.fuse(species: .nimo, rarity: .r, at: now, id: "b"))
        var ab = first, ba = second; ab.merge(second); ba.merge(first)
        XCTAssertEqual(ab, ba); XCTAssertEqual(ab.pets.filter { $0.origin.contains("融合") }.count, 1)
        XCTAssertEqual(ab.dust, 200)
        var single = HabitatState()
        XCTAssertNil(single.fuse(species: .nimo, rarity: .n))
        XCTAssertEqual(single.pets.count, 1)
    }
    func testV1PersistenceMigrationAndPrivacy() throws {
        let legacy = Data("{\"schemaVersion\":1,\"settings\":{\"hasOnboarded\":true,\"isDemo\":false,\"healthRequested\":false,\"energy\":\"balanced\",\"dailyGoal\":30},\"personalWorld\":{},\"demoWorld\":{}}".utf8)
        let migrated = try JSONDecoder().decode(AppDocument.self, from: legacy)
        XCTAssertNil(migrated.personalCare); XCTAssertEqual(migrated.personalWorld.habitat.pets.count, 1)
        var document = migrated
        document.personalCare = [.init(day: "2026-11-29", rest: 70, checkedIn: true)]
        let payload = try JSONEncoder().encode(document.personalWorld)
        let text = String(decoding: payload, as: UTF8.self)
        XCTAssertFalse(text.contains("personalCare")); XCTAssertFalse(text.contains("sleepHours")); XCTAssertFalse(text.contains("checkedIn"))
        let decodedWorld = try JSONDecoder().decode(WorldState.self, from: payload)
        XCTAssertEqual(decodedWorld, document.personalWorld)
        let decodedDocument = try JSONDecoder().decode(AppDocument.self, from: JSONEncoder().encode(document))
        XCTAssertEqual(decodedDocument.personalCare, document.personalCare)
    }
}
