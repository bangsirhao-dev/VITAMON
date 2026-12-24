import SwiftUI

@main
struct OffDutyPreviewApp: App {
    @StateObject private var store = CompanionStore(inMemory: true, demo: true)
    @StateObject private var health = HealthService()
    @StateObject private var connection = ConnectivityService()
    @StateObject private var workout = WorkoutManager()
    var body: some Scene {
        WindowGroup("VITAMON · 双端交互预览") {
            ScrollView([.horizontal, .vertical]) { PreviewBoard() }
                .environmentObject(store).environmentObject(health)
                .environmentObject(connection).environmentObject(workout)
                .preferredColorScheme(.dark).tint(OD.mint)
                .frame(minWidth: 1160, minHeight: 900)
        }
    }
}
