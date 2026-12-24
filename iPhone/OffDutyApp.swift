import SwiftUI

@main
struct OffDutyApp: App {
    @StateObject private var store = CompanionStore()
    @StateObject private var health = HealthService()
    @StateObject private var connection = ConnectivityService()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            PhoneRootView()
                .environmentObject(store).environmentObject(health).environmentObject(connection)
                .preferredColorScheme(.dark)
                .tint(OD.mint)
                .task { [store, health, connection] in
                    connection.onReceive = { [weak store] world in store?.merge(world) }
                    store.onWorldChange = { [weak connection] world in connection?.publish(world) }
                    connection.onPetRequest = { [weak store, weak health, weak connection] in
                        guard let store, let health, let connection, !store.settings.isDemo else { return }
                        Task { @MainActor in
                            if store.settings.healthRequested { await health.refresh() }
                            guard !store.settings.isDemo else { return }
                            connection.publishPet(.make(health: health.snapshot, energy: store.settings.energy, goal: store.settings.dailyGoal, pet: store.selectedPet, level: store.selectedPet.level(in: store.world.rewardedEvents)))
                            connection.publishHealth(.make(health.snapshot))
                        }
                    }
                    connection.activate()
                    connection.publish(store.document.personalWorld)
                    if store.settings.healthRequested && !store.settings.isDemo { await health.refresh() }
                    publishPet()
                }
                .onChange(of: health.snapshot.fetchedAt) { _, _ in publishPet() }
                .onChange(of: store.document.settings.isDemo) { _, _ in publishPet() }
                .onChange(of: store.document.settings.energy) { _, _ in publishPet() }
                .onChange(of: store.document.settings.dailyGoal) { _, _ in publishPet() }
                .onChange(of: store.world.habitat) { _, _ in publishPet() }
                .onChange(of: store.world.completions) { _, _ in publishPet() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active && store.settings.healthRequested && !store.settings.isDemo {
                        Task { await health.refresh() }
                    }
                }
        }
    }
    private func publishPet() {
        guard !store.settings.isDemo else { return }
        connection.publishPet(.make(health: health.snapshot, energy: store.settings.energy, goal: store.settings.dailyGoal, pet: store.selectedPet, level: store.selectedPet.level(in: store.world.rewardedEvents)))
        connection.publishHealth(.make(health.snapshot))
    }
}
