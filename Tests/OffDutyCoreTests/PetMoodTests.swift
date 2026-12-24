#if PORTABLE_CHECKS
import Foundation
#else
import XCTest
@testable import OffDutyCore
#endif

final class PetMoodTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_795_900_000)
    private var pet: PrivatePet { HabitatState().starter }
    func testMoodUsesOptionalPhoneReadingsAndRestHasPriority() {
        XCTAssertEqual(PhonePetSnapshot.make(health: .empty, energy: .bright, goal: 30, pet: pet, now: now).mood, .waiting)
        let short = HealthSnapshot(exerciseMinutes: 15, sleepHours: 5, fetchedAt: now)
        XCTAssertEqual(PhonePetSnapshot.make(health: short, energy: .bright, goal: 30, pet: pet, now: now).mood, .sleepy)
        let good = HealthSnapshot(exerciseMinutes: 5, sleepHours: 8, sleepBaselineHours: 7.5, fetchedAt: now)
        XCTAssertEqual(PhonePetSnapshot.make(health: good, energy: .bright, goal: 30, pet: pet, now: now).mood, .energetic)
        XCTAssertEqual(PhonePetSnapshot.make(health: good, energy: .balanced, goal: 30, pet: pet, now: now).mood, .happy)
        XCTAssertEqual(PhonePetSnapshot.make(health: good, energy: .low, goal: 30, pet: pet, now: now).mood, .calm)
        let complete = HealthSnapshot(exerciseMinutes: 60, sleepHours: 8, fetchedAt: now)
        XCTAssertEqual(PhonePetSnapshot.make(health: complete, energy: .bright, goal: 30, pet: pet, now: now).mood, .calm)
        let onlySteps = HealthSnapshot(steps: 100, fetchedAt: now)
        XCTAssertEqual(PhonePetSnapshot.make(health: onlySteps, energy: .balanced, goal: 30, pet: pet, now: now).mood, .happy)
        let invalid = HealthSnapshot(steps: .nan, exerciseMinutes: -1, fetchedAt: now)
        XCTAssertEqual(PhonePetSnapshot.make(health: invalid, energy: .balanced, goal: 30, pet: pet, now: now).mood, .waiting)
    }
    func testOldOrFutureReadingsCannotPretendToBeCurrentAndProjectionHasNoRawData() throws {
        let snapshot = PhonePetSnapshot.make(health: .init(exerciseMinutes: 10, sleepHours: 8, fetchedAt: now), energy: .balanced, goal: 30, pet: pet, now: now)
        XCTAssertEqual(snapshot.effective(at: now.addingTimeInterval(PhonePetSnapshot.lifetime)).mood, .waiting)
        XCTAssertEqual(snapshot.effective(at: now.addingTimeInterval(-301)).mood, .waiting)
        XCTAssertEqual(snapshot.effective(at: now.addingTimeInterval(3600)).mood, .happy)
        let payload = try JSONEncoder().encode(snapshot)
        let text = String(decoding: payload, as: UTF8.self)
        for field in ["sleepHours", "exerciseMinutes", "steps", "heartRate", "completions", "energy", "dailyGoal"] { XCTAssertFalse(text.contains(field)) }
        let decoded = try JSONDecoder().decode(PhonePetSnapshot.self, from: payload)
        XCTAssertEqual(decoded, snapshot)
        XCTAssertTrue(PhonePetSnapshot.demo(pet: pet, at: now).isDemo)
    }
    func testGreetingIsBoundedAndStopsExactlyAtTwoSeconds() {
        for mood in PetMood.allCases {
            XCTAssertEqual(PetMotionFrame.at(0, mood: mood), .init())
            XCTAssertEqual(PetMotionFrame.at(2, mood: mood), .init())
            XCTAssertEqual(PetMotionFrame.at(100, mood: mood), .init())
            XCTAssertEqual(PetMotionFrame.at(.nan, mood: mood), .init())
            for tick in 1..<60 {
                let frame = PetMotionFrame.at(Double(tick)/30, mood: mood)
                XCTAssertTrue(abs(frame.rotation) <= 8 && abs(frame.y) <= 18)
                XCTAssertTrue(frame.scaleX > 0.9 && frame.scaleX < 1.1 && frame.scaleY > 0.9 && frame.scaleY < 1.1)
            }
        }
        XCTAssertFalse(PetMotionFrame.at(0.5, mood: .happy) == PetMotionFrame.at(0.5, mood: .sleepy))
    }
}
