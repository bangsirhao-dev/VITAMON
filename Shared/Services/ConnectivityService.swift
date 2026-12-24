import Foundation
import Combine
#if os(iOS) || os(watchOS)
import WatchConnectivity
#endif

@MainActor
final class ConnectivityService: NSObject, ObservableObject {
    @Published private(set) var status = "等待连接"
    @Published private(set) var phonePet: PhonePetSnapshot?
    @Published private(set) var phoneHealth: PhoneHealthSummary?
    var onReceive: ((WorldState) -> Void)?
    var onPetRequest: (() -> Void)?
    var displayingDemo = false
    private var pending: WorldState?
    private var lastFileWorld: WorldState?
    private var outgoingPet: PhonePetSnapshot?
    private var outgoingHealth: PhoneHealthSummary?
    private var lastPetRequest = Date.distantPast
    #if os(iOS) || os(watchOS)
    private var session: WCSession?
    #endif
    override init() {
        #if os(watchOS)
        phonePet = PetComplicationStore.load().flatMap { $0.isDemo ? nil : $0 }
        #endif
        super.init()
    }
    func activate() {
        #if os(iOS) || os(watchOS)
        guard WCSession.isSupported() else { status = "此设备不支持手表同步"; return }
        let session = WCSession.default
        self.session = session; session.delegate = self; session.activate()
        #else
        status = "原生设备预览"
        #endif
    }
    func publish(_ world: WorldState) { pending = world; flush() }
    func publishPet(_ snapshot: PhonePetSnapshot) {
        #if os(iOS)
        guard !snapshot.isDemo, snapshot.schemaVersion == 1 else { return }
        outgoingPet = snapshot; flush()
        #endif
    }
    func publishHealth(_ summary: PhoneHealthSummary) {
        #if os(iOS)
        guard !summary.isDemo, summary.schemaVersion == 1 else { return }
        outgoingHealth = summary; flush()
        #endif
    }
    func requestPhonePet() {
        #if os(watchOS)
        guard let session, session.activationState == .activated, session.isReachable else {
            status = "等待 iPhone 连接；显示最近同步的心情"; return
        }
        guard Date().timeIntervalSince(lastPetRequest) >= 5 else { return }
        lastPetRequest = Date()
        session.sendMessage(["petRequest": true], replyHandler: { [weak self] reply in
            let pet = reply["pet"] as? Data, health = reply["health"] as? Data
            Task { @MainActor in self?.receive(world: nil, pet: pet, health: health) }
        }, errorHandler: { [weak self] _ in
            Task { @MainActor in self?.status = "iPhone 暂时不可达，等待后台同步" }
        })
        #endif
    }
    private func flush() {
        #if os(iOS) || os(watchOS)
        guard let session, session.activationState == .activated else { return }
        #if os(iOS)
        guard session.isPaired && session.isWatchAppInstalled else { status = "安装并打开手表端后自动同步"; return }
        #else
        guard session.isCompanionAppInstalled else { status = "安装 iPhone 端后自动同步"; return }
        #endif
        do {
            var packet: [String: Any] = [:]
            if let outgoingHealth { packet["health"] = try JSONEncoder().encode(outgoingHealth) }
            if let outgoingPet { packet["pet"] = try JSONEncoder().encode(outgoingPet) }
            if let pending {
                let data = try JSONEncoder().encode(pending)
                if data.count < 58_000 { packet["world"] = data }
                else if lastFileWorld != pending {
                    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("OffDutyTransfers")
                    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                    let url = directory.appendingPathComponent("\(UUID().uuidString).json")
                    try data.write(to: url, options: .atomic)
                    session.transferFile(url, metadata: ["kind": "world"])
                    lastFileWorld = pending
                }
            }
            // Always publish a combined context: updating the pet must never replace a small world payload.
            try session.updateApplicationContext(packet)
            if session.isReachable && !packet.isEmpty { session.sendMessage(packet, replyHandler: nil, errorHandler: nil) }
            status = session.isReachable ? "双端已连接 · 已提交同步" : "同步已排队，设备连接后送达"
        } catch { status = "同步暂未完成：\(error.localizedDescription)" }
        #endif
    }
    private func receiveWorld(_ data: Data) {
        do {
            let world = try JSONDecoder().decode(WorldState.self, from: data)
            guard world.schemaVersion == 1 else { status = "请更新两台设备上的 VITAMON"; return }
            onReceive?(world); status = "养成记录已同步"
        } catch { status = "无法读取同步数据，请重试" }
    }
    private func receivePet(_ data: Data) {
        #if os(watchOS)
        guard let value = try? JSONDecoder().decode(PhonePetSnapshot.self, from: data), value.schemaVersion == 1, !value.isDemo, value.generatedAt <= Date().addingTimeInterval(300),
              phonePet == nil || value.generatedAt >= phonePet!.generatedAt else { return }
        phonePet = value
        if !displayingDemo { PetComplicationStore.save(value) }
        // UI decides whether a demo projection is currently being displayed in the complication.
        status = "iPhone 心情摘要已同步"
        #endif
    }
    private func receiveHealth(_ data: Data) {
        #if os(watchOS)
        guard let value = try? JSONDecoder().decode(PhoneHealthSummary.self, from: data),
              value.schemaVersion == 1, !value.isDemo,
              value.generatedAt <= Date().addingTimeInterval(300),
              value.fetchedAt == nil || value.fetchedAt! <= Date().addingTimeInterval(300),
              phoneHealth == nil || value.generatedAt >= phoneHealth!.generatedAt else { return }
        let clean = PhoneHealthSummary.make(.init(steps: value.steps, exerciseMinutes: value.exerciseMinutes,
                                                  sleepHours: value.sleepHours, fetchedAt: value.fetchedAt ?? value.generatedAt), now: value.generatedAt)
        phoneHealth = clean
        // This payload stays outside PetComplicationStore and artwork inventories.
        #endif
    }
    private func receive(world: Data?, pet: Data?, health: Data?) {
        if let world { receiveWorld(world) }
        if let pet { receivePet(pet) }
        if let health { receiveHealth(health) }
    }
}

#if os(iOS) || os(watchOS)
extension ConnectivityService: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let world = session.receivedApplicationContext["world"] as? Data, pet = session.receivedApplicationContext["pet"] as? Data, health = session.receivedApplicationContext["health"] as? Data
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let error { self.status = "连接失败：\(error.localizedDescription)"; return }
            self.receive(world: world, pet: pet, health: health); self.flush()
        }
    }
    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let world = applicationContext["world"] as? Data, pet = applicationContext["pet"] as? Data, health = applicationContext["health"] as? Data
        Task { @MainActor [weak self] in self?.receive(world: world, pet: pet, health: health) }
    }
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let world = message["world"] as? Data, pet = message["pet"] as? Data, health = message["health"] as? Data
        Task { @MainActor [weak self] in self?.receive(world: world, pet: pet, health: health) }
    }
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        guard message["petRequest"] as? Bool == true else { replyHandler([:]); return }
        Task { @MainActor [weak self] in
            #if os(iOS)
            var reply: [String: Any] = [:]
            if let pet = self?.outgoingPet, let data = try? JSONEncoder().encode(pet) { reply["pet"] = data }
            if let health = self?.outgoingHealth, let data = try? JSONEncoder().encode(health) { reply["health"] = data }
            replyHandler(reply)
            // Reply immediately, then refresh already-authorized readings; never open an authorization prompt remotely.
            self?.onPetRequest?()
            #else
            replyHandler([:])
            #endif
        }
    }
    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
        guard file.metadata?["kind"] as? String == "world", let data = try? Data(contentsOf: file.fileURL) else { return }
        Task { @MainActor [weak self] in self?.receiveWorld(data) }
    }
    nonisolated func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        try? FileManager.default.removeItem(at: fileTransfer.file.fileURL)
        if let error { Task { @MainActor [weak self] in self?.lastFileWorld = nil; self?.status = "同步文件未送达：\(error.localizedDescription)" } }
    }
    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor [weak self] in
            #if os(watchOS)
            self?.requestPhonePet()
            #else
            self?.flush()
            #endif
        }
    }
    #if os(iOS)
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) { Task { @MainActor [weak self] in self?.flush() } }
    #endif
}
#endif
