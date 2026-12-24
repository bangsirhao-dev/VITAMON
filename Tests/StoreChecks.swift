import Foundation

@main
@MainActor
struct StoreChecks {
    static func main() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("OffDutyChecks-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CompanionStore(storageDirectory: directory)
        var published = [WorldState]()
        store.onWorldChange = { published.append($0) }
        store.configure(demo: true)
        let oldPersonal = store.document.personalWorld
        store.begin(.rest)
        precondition(store.finishAction(demoSkip: true))
        precondition(store.document.personalWorld == oldPersonal && published.isEmpty)
        print("PASS  Demo actions never publish or mutate personal progress")
        let demoXP = store.world.xp
        store.configure(demo: false)
        precondition(store.world.xp == 0 && published.count == 1)
        store.begin(.walk)
        precondition(!store.finishAction(demoSkip: true))
        precondition(store.activeAction != nil && store.world.xp == 0)
        print("PASS  Live actions cannot use the demo completion shortcut")
        let restored = CompanionStore(storageDirectory: directory)
        precondition(restored.activeAction?.id == store.activeAction?.id)
        precondition(restored.document.demoWorld.xp == demoXP)
        print("PASS  Personal/demo worlds and active timer survive app restart")
        store.discardAction()
        let event = ActionCompletion(id: UUID(), action: .rest, completedAt: Date(), duration: 300, source: .watch)
        precondition(store.record(event))
        precondition(store.world.xp == 30)
        precondition(!store.record(event))
        let count = store.world.availableCapsuleIDs.count
        precondition(store.openCapsule() != nil)
        precondition(store.world.availableCapsuleIDs.count == count - 1)
        print("PASS  Watch completion, duplicate receipt and capsule flow")
        let stale = store.world
        store.resetProgress()
        store.merge(stale)
        precondition(store.world.xp == 0 && store.world.ownedItemIDs.count == 1)
        print("PASS  Reset survives delayed offline sync")
        let brokenURL = directory.appendingPathComponent("companion-v1.json")
        let broken = Data("{bad archive".utf8)
        try broken.write(to: brokenURL)
        let unreadable = CompanionStore(storageDirectory: directory)
        precondition(unreadable.storageError != nil)
        unreadable.configure(demo: true)
        let unchangedArchive = try Data(contentsOf: brokenURL)
        precondition(unchangedArchive == broken)
        unreadable.resetProgress()
        let backups = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.contains("backup-") }
        precondition(backups.count == 1 && unreadable.storageError == nil)
        print("PASS  Corrupt archive is preserved and backed up before reset")
        let live = CompanionStore(inMemory: true)
        live.markHealthRequested()
        live.rememberRest(.init(exerciseMinutes: 30, fetchedAt: Date()))
        precondition(live.habitat.week(containing: Date(), events: live.world.completions).validDays == 1)
        live.rememberRest(.init(exerciseMinutes: 300, fetchedAt: Date()))
        precondition(live.habitat.completedPlanDays.count == 1)
        live.checkIn()
        precondition(live.careJournal.count == 1)
        let payload = String(decoding: try JSONEncoder().encode(live.world), as: UTF8.self)
        precondition(!payload.contains("checkedIn") && !payload.contains("exerciseMinutes"))
        live.configure(demo: true)
        precondition(live.habitat.completedPlanDays.isEmpty)
        print("PASS  Health-derived day proof is capped; care journal and demo stay isolated")
        let privateDemo = CompanionStore(inMemory: true, demo: true)
        let beforeDust = privateDemo.habitat.dust
        let fused = privateDemo.fuse(species: .nimo, rarity: .r)
        precondition(fused?.rarity == .sr && privateDemo.habitat.dust == beforeDust - 25)
        privateDemo.selectPet(fused!)
        privateDemo.begin(.rest)
        precondition(privateDemo.finishAction(demoSkip: true))
        precondition(privateDemo.selectedPet.xp(in: privateDemo.world.rewardedEvents) == 30)
        print("PASS  Fusion, companion selection and attributed action work through the store")
        print("8 store integration checks passed.")
    }
}
