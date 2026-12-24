#if PORTABLE_CHECKS
import Foundation
class XCTestCase {}
enum PortableChecks {
    static var failures: [String] = []
}
func XCTAssertTrue(_ condition: @autoclosure () -> Bool, file: StaticString = #filePath, line: UInt = #line) {
    if !condition() { PortableChecks.failures.append("\(file):\(line): expected true") }
}
func XCTAssertFalse(_ condition: @autoclosure () -> Bool, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(!condition(), file: file, line: line)
}
func XCTAssertEqual<T: Equatable>(_ first: @autoclosure () -> T, _ second: @autoclosure () -> T, file: StaticString = #filePath, line: UInt = #line) {
    let a = first(), b = second()
    if a != b { PortableChecks.failures.append("\(file):\(line): \(a) != \(b)") }
}
func XCTAssertGreaterThan<T: Comparable>(_ a: T, _ b: T, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(a > b, file: file, line: line)
}
func XCTAssertNil<T>(_ value: T?, file: StaticString = #filePath, line: UInt = #line) { XCTAssertTrue(value == nil, file: file, line: line) }
func XCTAssertNotNil<T>(_ value: T?, file: StaticString = #filePath, line: UInt = #line) { XCTAssertTrue(value != nil, file: file, line: line) }
func XCTUnwrap<T>(_ value: T?) throws -> T {
    guard let value else { throw CocoaError(.coderValueNotFound) }
    return value
}
#else
import XCTest
@testable import OffDutyCore
#endif

final class OffDutyCoreTests: XCTestCase {
    private let day = Date(timeIntervalSince1970: 1_795_300_000)
    private func event(_ offset: TimeInterval = 0, id: UUID = UUID(), action: ActionKind = .walk, duration: TimeInterval = 1200) -> ActionCompletion {
        .init(id: id, action: action, completedAt: day.addingTimeInterval(offset), duration: duration, source: .phone)
    }

    func testMissingHealthUsesGeneralAdviceRatherThanFakeZeroes() {
        let advice = NextMove.recommend(health: .empty, energy: .balanced, dailyGoal: 30)
        XCTAssertEqual(advice.action, .walk)
        XCTAssertTrue(advice.reason.contains("通用建议"))
    }
    func testRestIsPreferredWhenRequestedOrDailyGoalReached() {
        XCTAssertEqual(NextMove.recommend(health: .demo, energy: .low, dailyGoal: 30).action, .rest)
        let health = HealthSnapshot(exerciseMinutes: 45, fetchedAt: day)
        XCTAssertEqual(NextMove.recommend(health: health, energy: .bright, dailyGoal: 30).action, .rest)
    }
    func testShortSleepSuggestsGentlerOption() {
        let health = HealthSnapshot(sleepHours: 5.5, fetchedAt: day)
        XCTAssertEqual(NextMove.recommend(health: health, energy: .balanced, dailyGoal: 30).action, .stretch)
    }
    func testDailyRewardsAreCappedAndRestEarnsTheSameAsExercise() {
        var state = WorldState()
        for index in 0..<7 { state.complete(event(Double(index), action: index % 2 == 0 ? .rest : .run)) }
        XCTAssertEqual(state.xp, 90)
        XCTAssertEqual(state.availableCapsuleIDs.count, 1)
        state.complete(event(86400, action: .rest, duration: 300))
        XCTAssertEqual(state.xp, 120)
        XCTAssertEqual(state.level, 2)
        XCTAssertEqual(state.capsuleIDs.count, 2)
    }
    func testDuplicateDeliveryAndTooShortOrInvalidActionCannotCreateRewards() {
        var state = WorldState()
        let once = event()
        XCTAssertTrue(state.complete(once))
        XCTAssertFalse(state.complete(once))
        XCTAssertFalse(state.complete(event(10, duration: 299)))
        XCTAssertFalse(state.complete(event(20, duration: .infinity)))
        XCTAssertFalse(state.complete(event(30, duration: .nan)))
        XCTAssertEqual(state.xp, 30)
    }
    func testOfflineMergesConvergeWithoutLosingActionsOrDoubleOpening() {
        var phone = WorldState(), watch = WorldState()
        phone.complete(event())
        watch.complete(event(5))
        let a = phone.openCapsule(at: day)
        let b = watch.openCapsule(at: day.addingTimeInterval(5))
        XCTAssertEqual(a, b)
        var mergedPhone = phone, mergedWatch = watch
        mergedPhone.merge(watch)
        mergedWatch.merge(phone)
        XCTAssertEqual(mergedPhone, mergedWatch)
        XCTAssertEqual(mergedPhone.xp, 60)
        XCTAssertEqual(mergedPhone.openedCapsules.count, 1)
        XCTAssertNil(mergedPhone.openCapsule())
        mergedPhone.merge(mergedWatch)
        XCTAssertEqual(mergedPhone, mergedWatch)
    }
    func testLatestCompanionSelectionWinsAfterOfflineMerge() {
        var older = WorldState.demo(now: day)
        let item = Collectible.catalog.first { older.ownedItemIDs.contains($0.id) && $0.id != "nimo-original" }!
        var newer = older
        newer.select(item, at: day)
        older.merge(newer)
        XCTAssertEqual(older.selectedItem, item)
    }
    func testResetTombstonePreventsOldWatchHistoryReturning() {
        let previous = WorldState.demo(now: day)
        var reset = WorldState()
        reset.resetAt = day.addingTimeInterval(100)
        reset.merge(previous)
        XCTAssertEqual(reset.xp, 0)
        var staleDevice = previous
        staleDevice.merge(reset)
        XCTAssertEqual(staleDevice, reset)
    }
    func testLockedCollectionCannotBeSelectedAndOpeningConsumesExactlyOneCapsule() {
        var state = WorldState()
        state.select(Collectible.catalog.last!, at: day)
        XCTAssertEqual(state.selectedItem.id, "nimo-original")
        XCTAssertNil(state.openCapsule())
        state.complete(event())
        let reward = state.openCapsule()
        XCTAssertNotNil(reward)
        XCTAssertTrue(state.ownedItemIDs.contains(reward!.id))
        XCTAssertTrue(state.availableCapsuleIDs.isEmpty)
    }
    func testSleepIntervalsFromDifferentDevicesAreNotDoubleCounted() {
        let intervals = [DateInterval(start: day, duration: 3600),
                         DateInterval(start: day.addingTimeInterval(1800), duration: 3600),
                         DateInterval(start: day.addingTimeInterval(7200), duration: 900)]
        XCTAssertEqual(SleepIntervals.totalDuration(intervals), 6300)
        XCTAssertEqual(SleepIntervals.totalDuration([]), 0)
    }
    func testPausedTimerDoesNotCountBackgroundTimeAndSurvivesPersistence() throws {
        var timer = ActiveAction(id: UUID(), kind: .rest, resumedAt: day)
        timer.pause(at: day.addingTimeInterval(120))
        XCTAssertEqual(timer.elapsed(at: day.addingTimeInterval(1000)), 120)
        timer = try JSONDecoder().decode(ActiveAction.self, from: JSONEncoder().encode(timer))
        timer.resume(at: day.addingTimeInterval(1000))
        XCTAssertEqual(timer.elapsed(at: day.addingTimeInterval(1300)), 420)
    }
    func testDemoPersonalAndCertificateDataStaySeparated() throws {
        var document = AppDocument()
        document.settings.isDemo = true
        XCTAssertGreaterThan(document.demoWorld.xp, 0)
        XCTAssertEqual(document.personalWorld.xp, 0)
        let data = try JSONEncoder().encode(CollectionCertificate(item: Collectible.catalog[0]))
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: String])
        XCTAssertEqual(Set(fields.keys), ["schema", "itemID", "character", "edition", "chainStatus"])
        XCTAssertEqual(fields["chainStatus"], "not_minted")
        let restored = try JSONDecoder().decode(AppDocument.self, from: JSONEncoder().encode(document))
        XCTAssertEqual(restored.personalWorld.xp, 0)
        XCTAssertEqual(restored.demoWorld, document.demoWorld)
    }
    func testResetMovePushUseTransparentConditions() {
        XCTAssertEqual(GuidanceMode.forAction(.stretch), .reset)
        XCTAssertEqual(GuidanceMode.forAction(.walk), .move)
        XCTAssertEqual(GuidanceMode.forAction(.run), .push)
        let suitable = HealthSnapshot(exerciseMinutes: 4, sleepHours: 7.5, fetchedAt: day)
        XCTAssertEqual(NextMove.recommend(health: suitable, energy: .bright, dailyGoal: 30).mode, .push)
        XCTAssertEqual(NextMove.recommend(health: suitable, energy: .low, dailyGoal: 30).mode, .reset)
        XCTAssertEqual(NextMove.recommend(health: .empty, energy: .bright, dailyGoal: 30).mode, .move)
    }
    func testTrendsNeedRealBaselinesAndMissingValuesRemainMissing() {
        XCTAssertNil(HealthSnapshot.empty.activityTrend)
        XCTAssertNil(HealthSnapshot.empty.sleepTrend)
        let measured = HealthSnapshot(exerciseMinutes: 15, sleepHours: 6,
                                      activityBaselineMinutes: 10, sleepBaselineHours: 8, fetchedAt: day)
        XCTAssertEqual(measured.activityTrend, 50)
        XCTAssertEqual(measured.sleepTrend, -25)
        let invalid = HealthSnapshot(exerciseMinutes: 15, activityBaselineMinutes: 0, fetchedAt: day)
        XCTAssertNil(invalid.activityTrend)
    }
    func testSleepWindowsUnionDuplicateSensorsAndSplitAtEighteen() {
        let parse = ISO8601DateFormatter()
        let start = parse.date(from: "2026-11-20T22:00:00Z")!
        let key = parse.date(from: "2026-11-21T00:00:00Z")!
        let windows = SleepIntervals.nightlyHours([DateInterval(start: start, duration: 8 * 3600),
            DateInterval(start: start.addingTimeInterval(3600), duration: 2 * 3600)], calendar: WorldState.utcCalendar)
        XCTAssertEqual(windows[key], 8)
        let crossing = parse.date(from: "2026-11-21T17:00:00Z")!
        let split = SleepIntervals.nightlyHours([DateInterval(start: crossing, duration: 7200)], calendar: WorldState.utcCalendar)
        XCTAssertEqual(split[key], 1)
        XCTAssertEqual(split[key.addingTimeInterval(86400)], 1)
    }
    func testLegacyCollectionsKeepTheirClaimedArtworkWhenCatalogExpands() throws {
        var old = WorldState()
        old.complete(event())
        let token = old.capsuleIDs[0]
        old.openedCapsules[token] = day
        let expected = WorldState.reward(for: token, catalogVersion: 1)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as? [String: Any])
        json.removeValue(forKey: "catalogVersion")
        json.removeValue(forKey: "claimedItems")
        let restored = try JSONDecoder().decode(WorldState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(restored.claimedItems[token], expected.id)
        XCTAssertTrue(restored.ownedItemIDs.contains(expected.id))
        XCTAssertEqual(restored.catalogVersion, 2)
        let persisted = try JSONDecoder().decode(WorldState.self, from: JSONEncoder().encode(restored))
        XCTAssertEqual(persisted, restored)
    }
    func testCatalogExpansionAndConflictingOfflineClaimsConverge() {
        XCTAssertEqual(Collectible.catalog.count, 12)
        XCTAssertEqual(Set(Collectible.catalog.map(\.id)).count, 12)
        var first = WorldState(), second = WorldState()
        first.complete(event()); second = first
        let token = first.capsuleIDs[0]
        first.openedCapsules[token] = day
        second.openedCapsules[token] = day
        first.claimedItems[token] = "nimo-original"
        second.claimedItems[token] = "nimbus-original"
        var a = first, b = second
        a.merge(second); b.merge(first)
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.openedCapsules.count, 1)
        XCTAssertTrue(a.availableCapsuleIDs.isEmpty)
    }
}
