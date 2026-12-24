import Foundation
import Combine

@MainActor
final class CompanionStore: ObservableObject {
    @Published private(set) var document: AppDocument
    @Published private(set) var storageError: String?
    @Published var notice: String?
    var onWorldChange: ((WorldState) -> Void)?
    private let fileURL: URL?
    private var unreadableArchive = false

    var settings: AppSettings { document.settings }
    var world: WorldState { settings.isDemo ? document.demoWorld : document.personalWorld }
    var activeAction: ActiveAction? { document.activeAction }
    var habitat: HabitatState { world.habitat }
    var selectedPet: PrivatePet { habitat.selected }
    var careJournal: [CareDay] {
        if settings.isDemo {
            return document.demoCare ?? (0..<7).map {
                CareDay(day: HabitCalendar.day(Date().addingTimeInterval(Double(-$0) * 86400), zone: habitat.timeZoneID), rest: 70, checkedIn: true)
            }
        }
        return document.personalCare ?? []
    }
    func wellness(health: HealthSnapshot) -> PetWellness {
        var journal = careJournal
        if let hours = health.sleepHours, let baseline = health.sleepBaselineHours, baseline > 0 {
            let day = HabitCalendar.day(health.fetchedAt, zone: habitat.timeZoneID)
            if !journal.contains(where: { $0.day == day }) { journal.append(.init(day: day)) }
            if let index = journal.firstIndex(where: { $0.day == day }) { journal[index].rest = min(100, hours / baseline * 100) }
        }
        return .evaluate(events: world.completions, journal: journal, zone: habitat.timeZoneID, completedPlanDays: habitat.completedPlanDays)
    }

    init(inMemory: Bool = false, demo: Bool = false, storageDirectory: URL? = nil) {
        if inMemory {
            fileURL = nil
            var fresh = AppDocument()
            fresh.settings.isDemo = demo
            fresh.settings.hasOnboarded = true
            document = fresh
            return
        }
        let directory = storageDirectory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("OffDuty", isDirectory: true)
        fileURL = directory.appendingPathComponent("companion-v1.json")
        document = AppDocument()
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            if let fileURL, FileManager.default.fileExists(atPath: fileURL.path) {
                let saved = try JSONDecoder().decode(AppDocument.self, from: Data(contentsOf: fileURL))
                guard saved.schemaVersion == 1 else { throw CocoaError(.coderReadCorrupt) }
                document = saved
            }
        } catch {
            unreadableArchive = true
            storageError = "存档暂时无法读取，原文件已保留。可在设置中备份并重置。\n\(error.localizedDescription)"
        }
        // Only demo fixtures expand automatically; personal ownership is never granted by a rebrand.
        document.demoWorld.habitat.addCoreDemoPets()
    }

    func configure(demo: Bool) {
        document.activeAction = nil
        document.settings.isDemo = demo
        document.settings.hasOnboarded = true
        save()
        if !demo { onWorldChange?(document.personalWorld) }
    }
    func updateEnergy(_ energy: Energy) { document.settings.energy = energy; checkIn(); save() }
    func checkIn() {
        let day = HabitCalendar.day(Date(), zone: habitat.timeZoneID)
        var journal = careJournal
        if let index = journal.firstIndex(where: { $0.day == day }) { journal[index].checkedIn = true }
        else { journal.append(.init(day: day, checkedIn: true)) }
        journal = Array(journal.sorted { $0.day > $1.day }.prefix(35))
        if settings.isDemo { document.demoCare = journal } else { document.personalCare = journal }
        save()
    }
    func rememberRest(_ health: HealthSnapshot) {
        let today = HabitCalendar.day(Date(), zone: habitat.timeZoneID)
        if !settings.isDemo, settings.healthRequested,
           HabitCalendar.day(health.fetchedAt, zone: habitat.timeZoneID) == today,
           let minutes = health.exerciseMinutes, minutes.isFinite, minutes >= Double(settings.dailyGoal),
           habitat.healthPlanDays?[today] == nil {
            mutateWorld { world in
                if world.habitat.healthPlanDays == nil { world.habitat.healthPlanDays = [:] }
                world.habitat.healthPlanDays?[today] = health.fetchedAt
            }
        }
        guard let hours = health.sleepHours, let baseline = health.sleepBaselineHours, baseline > 0 else { return }
        let day = HabitCalendar.day(health.fetchedAt, zone: habitat.timeZoneID)
        var journal = careJournal
        let rest = min(100, max(0, hours / baseline * 100))
        if let index = journal.firstIndex(where: { $0.day == day }) {
            guard journal[index].rest != rest else { return }
            journal[index].rest = rest
        } else { journal.append(.init(day: day, rest: rest)) }
        if settings.isDemo { document.demoCare = journal } else { document.personalCare = journal }
        save()
    }
    func updateGoal(_ goal: Int) { document.settings.dailyGoal = min(90, max(10, goal)); save() }
    func markHealthRequested() { document.settings.healthRequested = true; save() }

    private func mutateWorld(_ operation: (inout WorldState) -> Void) {
        if settings.isDemo { operation(&document.demoWorld) }
        else { operation(&document.personalWorld) }
        save()
        if !settings.isDemo { onWorldChange?(document.personalWorld) }
    }
    func select(_ item: Collectible) { mutateWorld { $0.select(item) } }
    func selectPet(_ pet: PrivatePet) { mutateWorld { $0.habitat.select(pet) } }
    func chooseStarter(_ species: Species) {
        mutateWorld {
            if $0.completions.isEmpty && $0.habitat.hatches.isEmpty {
                $0.habitat.starterSpecies = species; $0.habitat.starterChosenAt = Date()
            }
        }
    }
    func setPetPreference(_ pet: PrivatePet, path: GrowthPath? = nil, locked: Bool? = nil) {
        mutateWorld { $0.habitat.setPreference(pet, path: path, locked: locked) }
    }
    func hatchWeek(_ id: String, species: Species) -> PrivatePet? {
        var pet: PrivatePet?
        mutateWorld { world in
            guard let week = world.habitat.readyWeeks(events: world.completions).first(where: { $0.id == id }) else { return }
            pet = world.habitat.hatch(week, species: species, roll: Double.random(in: 0..<1))
        }
        return pet
    }
    func fuse(species: Species, rarity: PetRarity) -> PrivatePet? {
        var pet: PrivatePet?
        mutateWorld { pet = $0.habitat.fuse(species: species, rarity: rarity) }
        if pet == nil { notice = "需要 3 个可用副本和足够私人星尘；随身与锁定伙伴会保留。" }
        return pet
    }
    func openCapsule() -> Collectible? {
        var reward: Collectible?
        mutateWorld { reward = $0.openCapsule() }
        return reward
    }
    func begin(_ kind: ActionKind) {
        guard activeAction == nil else { return }
        document.activeAction = ActiveAction(id: UUID(), kind: kind, resumedAt: Date(), companionID: selectedPet.id)
        save()
    }
    func togglePause() {
        guard var action = activeAction else { return }
        if action.isPaused { action.resume() } else { action.pause() }
        document.activeAction = action
        save()
    }
    func discardAction() { document.activeAction = nil; save() }
    func restoreAction(_ action: ActiveAction) { document.activeAction = action; save() }

    @discardableResult
    func finishAction(demoSkip: Bool = false, source: CompletionSource = .phone) -> Bool {
        guard let action = activeAction else { return false }
        let duration = demoSkip && settings.isDemo ? TimeInterval(action.kind.minutes * 60) : action.elapsed()
        guard duration >= 300 else { notice = "持续五分钟后即可记录。随时可以结束并放下手机。"; return false }
        let event = ActionCompletion(id: action.id, action: action.kind, completedAt: Date(), duration: duration, source: source,
                                     companionID: action.companionID, planMinutes: action.kind.minutes)
        return record(event)
    }

    @discardableResult
    func record(_ event: ActionCompletion) -> Bool {
        var added = false
        let oldXP = world.xp
        var attributed = event
        if attributed.companionID == nil { attributed.companionID = activeAction?.companionID ?? selectedPet.id }
        mutateWorld { added = $0.complete(attributed) }
        guard added else { return false }
        document.activeAction = nil
        save()
        notice = world.xp > oldXP ? "今日的小事，变成了 +30 成长值。" : "已记录。今天的成长奖励已满，放心休息吧。"
        return true
    }
    func merge(_ incoming: WorldState) {
        var next = document.personalWorld
        next.merge(incoming)
        guard next != document.personalWorld else { return }
        document.personalWorld = next
        save()
        // Never send demo data. Reply with the merged union so either side can recover offline changes.
        onWorldChange?(next)
    }
    func resetProgress() {
        if unreadableArchive, let fileURL, FileManager.default.fileExists(atPath: fileURL.path) {
            do {
                let backup = fileURL.deletingPathExtension().appendingPathExtension("backup-\(Int(Date().timeIntervalSince1970)).json")
                try FileManager.default.copyItem(at: fileURL, to: backup)
            } catch { storageError = "备份失败，未重置：\(error.localizedDescription)"; return }
        }
        unreadableArchive = false
        storageError = nil
        document.activeAction = nil
        if settings.isDemo { document.demoWorld = .demo(); document.demoCare = nil }
        else { document.personalWorld = WorldState(); document.personalWorld.resetAt = Date(); document.personalCare = nil }
        save()
        if !settings.isDemo { onWorldChange?(document.personalWorld) }
    }
    private func save() {
        guard let fileURL, !unreadableArchive else { return }
        do {
            let data = try JSONEncoder().encode(document)
            #if os(iOS) || os(watchOS)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUnlessOpen])
            #else
            try data.write(to: fileURL, options: .atomic)
            #endif
            var url = fileURL
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try url.setResourceValues(values)
            storageError = nil
        } catch { storageError = "更改尚未保存：\(error.localizedDescription)" }
    }
}
