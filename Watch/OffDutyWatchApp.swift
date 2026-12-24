import SwiftUI
import WatchKit

@MainActor
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
    let store = CompanionStore()
    let workout = WorkoutManager()
    func handleActiveWorkoutRecovery() {
        Task {
            if let action = await workout.recover(store.activeAction) { store.restoreAction(action) }
        }
    }
}

@main
struct OffDutyWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var delegate
    @StateObject private var health = HealthService()
    @StateObject private var connection = ConnectivityService()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environmentObject(delegate.store).environmentObject(health)
                .environmentObject(connection).environmentObject(delegate.workout)
                .tint(OD.mint).preferredColorScheme(.dark)
                .task { [connection] in
                    let store = delegate.store
                    connection.onReceive = { [weak store] in store?.merge($0) }
                    store.onWorldChange = { [weak connection] in connection?.publish($0) }
                    connection.displayingDemo = store.settings.isDemo
                    connection.activate()
                    connection.publish(store.document.personalWorld)
                }
                .onChange(of: delegate.store.settings.isDemo) { _, demo in
                    connection.displayingDemo = demo
                    if !demo {
                        PetComplicationStore.save(connection.phonePet ?? .waiting(species: delegate.store.selectedPet.species))
                        connection.requestPhonePet()
                    }
                }
                .onChange(of: phase) { _, value in
                    if value == .active && !delegate.store.settings.isDemo { connection.requestPhonePet() }
                }
        }
    }
}
