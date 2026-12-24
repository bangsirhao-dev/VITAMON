import Foundation

@main
struct CoreCheckRunner {
    static func main() throws {
        let tests = OffDutyCoreTests()
        let v1 = V1Tests()
        let moods = PetMoodTests()
        let vitamon = VitamonTests()
        let cases: [(String, () throws -> Void)] = [
            ("VITAMON five species, growth stages and legacy IDs", vitamon.testFiveCoreSpeciesAndThreeGrowthStagesKeepLegacyIDs),
            ("VITAMON demo expansion and private ownership", vitamon.testDemoExpansionPreservesOldInventoryAndDoesNotGrantPersonalPets),
            ("Watch health values, missing data and stale timestamps", vitamon.testWatchHealthReadingsPreserveMissingAndZeroAndRejectInvalidValues),
            ("Growth projection backwards compatibility and privacy", vitamon.testGrowthProjectionRemainsBackwardCompatibleAndContainsNoHealthReadings),
            ("Phone-derived mood and missing readings", moods.testMoodUsesOptionalPhoneReadingsAndRestHasPriority),
            ("Mood expiry and projection privacy", moods.testOldOrFutureReadingsCannotPretendToBeCurrentAndProjectionHasNoRawData),
            ("Two-second motion boundaries", moods.testGreetingIsBoundedAndStopsExactlyAtTwoSeconds),
            ("V1 timezone tiers and plan days", v1.testWeeklyTiersAndLocalDays),
            ("V1 weekly settlement and idempotent claim", v1.testSettlementAndOneClaimPerWeek),
            ("V1 probability pools and tenth-hatch pity", v1.testOddsAndPity),
            ("V1 independent growth and missing wellness", v1.testIndependentGrowthAndWellness),
            ("V1 fusion protection and concurrent spends", v1.testFusionProtectionAndConvergence),
            ("V1 migration and privacy", v1.testV1PersistenceMigrationAndPrivacy),
            ("Missing health", tests.testMissingHealthUsesGeneralAdviceRatherThanFakeZeroes),
            ("Rest recommendations", tests.testRestIsPreferredWhenRequestedOrDailyGoalReached),
            ("Sleep recommendations", tests.testShortSleepSuggestsGentlerOption),
            ("Daily reward caps", tests.testDailyRewardsAreCappedAndRestEarnsTheSameAsExercise),
            ("Duplicate and invalid events", tests.testDuplicateDeliveryAndTooShortOrInvalidActionCannotCreateRewards),
            ("Offline merge and double opening", tests.testOfflineMergesConvergeWithoutLosingActionsOrDoubleOpening),
            ("Companion selection merge", tests.testLatestCompanionSelectionWinsAfterOfflineMerge),
            ("Reset propagation", tests.testResetTombstonePreventsOldWatchHistoryReturning),
            ("Locked items and capsule consumption", tests.testLockedCollectionCannotBeSelectedAndOpeningConsumesExactlyOneCapsule),
            ("Sleep overlap", tests.testSleepIntervalsFromDifferentDevicesAreNotDoubleCounted),
            ("Paused timer persistence", tests.testPausedTimerDoesNotCountBackgroundTimeAndSurvivesPersistence),
            ("Demo and certificate privacy", tests.testDemoPersonalAndCertificateDataStaySeparated),
            ("Reset Move Push conditions", tests.testResetMovePushUseTransparentConditions),
            ("Measured trends and missing baselines", tests.testTrendsNeedRealBaselinesAndMissingValuesRemainMissing),
            ("Sleep windows and midnight overlap", tests.testSleepWindowsUnionDuplicateSensorsAndSplitAtEighteen),
            ("Legacy collection migration", tests.testLegacyCollectionsKeepTheirClaimedArtworkWhenCatalogExpands),
            ("Expanded catalog offline convergence", tests.testCatalogExpansionAndConflictingOfflineClaimsConverge)
        ]
        for (name, run) in cases {
            let before = PortableChecks.failures.count
            do { try run() } catch { PortableChecks.failures.append("\(name): \(error)") }
            print("\(PortableChecks.failures.count == before ? "PASS" : "FAIL")  \(name)")
        }
        guard PortableChecks.failures.isEmpty else {
            PortableChecks.failures.forEach { print($0) }
            exit(1)
        }
        print("\(cases.count) core checks passed.")
    }
}
