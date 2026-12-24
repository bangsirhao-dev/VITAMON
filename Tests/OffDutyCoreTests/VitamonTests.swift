#if PORTABLE_CHECKS
import Foundation
#else
import XCTest
@testable import OffDutyCore
#endif

final class VitamonTests: XCTestCase {
    func testFiveCoreSpeciesAndThreeGrowthStagesKeepLegacyIDs() throws {
        XCTAssertEqual(Species.coreSpecies.map(\.name), ["THUNDER", "BLAZE", "ORI", "SPROUT", "AQUA"])
        XCTAssertEqual(Set(Species.coreSpecies.map(\.element)).count, 5)
        XCTAssertEqual(PetGrowthStage.at(level: 4), .baby)
        XCTAssertEqual(PetGrowthStage.at(level: 5), .growing)
        XCTAssertEqual(PetGrowthStage.at(level: 19), .growing)
        XCTAssertEqual(PetGrowthStage.at(level: 20), .awakened)
        let legacy = try JSONDecoder().decode(Species.self, from: Data("\"nimo\"".utf8))
        XCTAssertEqual(legacy, .nimo)
        XCTAssertEqual(Collectible.catalog.count, 12)
        XCTAssertEqual(Set(Collectible.catalog.map(\.id)).count, 12)
    }
    func testDemoExpansionPreservesOldInventoryAndDoesNotGrantPersonalPets() throws {
        var old = HabitatState.demo()
        old.starterSpecies = .nimo
        old.hatches = old.hatches.filter { !$0.key.hasPrefix("vitamon-demo-") }
        old.selectedID = "starter"
        let oldIDs = Set(old.pets.map(\.id))
        let roundTrip = try JSONDecoder().decode(HabitatState.self, from: JSONEncoder().encode(old))
        XCTAssertEqual(roundTrip.starterSpecies, .nimo)
        var expanded = roundTrip
        expanded.addCoreDemoPets()
        let firstIDs = Set(expanded.pets.map(\.id))
        expanded.addCoreDemoPets()
        XCTAssertTrue(oldIDs.isSubset(of: firstIDs))
        XCTAssertEqual(Set(expanded.pets.map(\.id)), firstIDs)
        XCTAssertTrue(Species.coreSpecies.allSatisfy { species in expanded.pets.contains { $0.species == species } })
        XCTAssertEqual(HabitatState().pets.count, 1)
        XCTAssertEqual(HabitatState().starter.species, .ori)
    }
    func testWatchHealthReadingsPreserveMissingAndZeroAndRejectInvalidValues() throws {
        let now = Date(timeIntervalSince1970: 1_795_900_000)
        let partial = PhoneHealthSummary.make(.init(steps: 0, sleepHours: 7.2, fetchedAt: now), now: now)
        XCTAssertEqual(partial.steps, 0)
        XCTAssertNil(partial.exerciseMinutes)
        XCTAssertTrue(partial.hasReadings)
        XCTAssertFalse(partial.isStale(at: now.addingTimeInterval(86399)))
        XCTAssertTrue(partial.isStale(at: now.addingTimeInterval(86400)))
        XCTAssertTrue(partial.isStale(at: now.addingTimeInterval(-301)))
        let invalid = PhoneHealthSummary.make(.init(steps: .nan, exerciseMinutes: -1, sleepHours: .infinity, fetchedAt: now), now: now)
        XCTAssertFalse(invalid.hasReadings); XCTAssertNil(invalid.fetchedAt)
        let data = try JSONEncoder().encode(partial)
        let decoded = try JSONDecoder().decode(PhoneHealthSummary.self, from: data)
        XCTAssertEqual(decoded, partial)
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertFalse(text.contains("Baseline")); XCTAssertFalse(text.contains("heartRate"))
        XCTAssertTrue(PhoneHealthSummary.demo.isDemo)
    }
    func testGrowthProjectionRemainsBackwardCompatibleAndContainsNoHealthReadings() throws {
        let value = PhonePetSnapshot.make(health: .demo, energy: .balanced, goal: 30, pet: HabitatState().starter, level: 20)
        XCTAssertEqual(value.growthStage, .awakened)
        let data = try JSONEncoder().encode(value)
        var old = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        old.removeValue(forKey: "growthStage")
        let decoded = try JSONDecoder().decode(PhonePetSnapshot.self, from: JSONSerialization.data(withJSONObject: old))
        XCTAssertNil(decoded.growthStage)
        XCTAssertEqual(decoded.species, .ori)
        let text = String(decoding: data, as: UTF8.self)
        for field in ["steps", "sleepHours", "exerciseMinutes"] { XCTAssertFalse(text.contains(field)) }
    }
}
