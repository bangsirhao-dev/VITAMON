import SwiftUI

struct WatchWorkoutVisual: View {
    let item: Collectible
    var heartRate: Double?
    var progress: Double = 0
    var isDemo = false
    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Label("Workout", systemImage: "figure.run").font(.system(size: 14, weight: .semibold))
                Spacer()
                if isDemo { Text("DEMO").font(.system(size: 7)).foregroundStyle(OD.muted) }
            }
            HStack(spacing: 0) {
                PetScene(item: item, animated: true).frame(maxWidth: .infinity).frame(height: 145)
                VStack(spacing: 9) {
                    HStack(spacing: 3) {
                        Image(systemName: "heart.fill").font(.system(size: 10)).foregroundStyle(Color(hex: 0xD77B9C))
                        Text(heartRate.map { String(Int($0)) } ?? "—").font(.system(size: 17, weight: .semibold))
                    }
                    Text("bpm").font(.system(size: 8)).foregroundStyle(OD.muted).padding(.top, -7)
                    ZStack {
                        Circle().stroke(OD.raised, lineWidth: 5)
                        Circle().trim(from: 0, to: min(1, max(0, progress))).stroke(OD.purple, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                        Circle().stroke(OD.lilac.opacity(0.4), lineWidth: 1).padding(5)
                    }.frame(width: 38, height: 38)
                }.frame(width: 55)
            }
            Text("Companion growing!").font(.system(size: 14, weight: .semibold))
            Text("照顾好自己，也在给予它能量。")
                .font(.system(size: 8)).foregroundStyle(OD.muted)
        }.foregroundStyle(OD.text)
    }
}

struct WatchSessionView: View {
    @EnvironmentObject private var store: CompanionStore
    @EnvironmentObject private var workout: WorkoutManager
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDiscard = false
    @State private var finishing = false
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            ScrollView {
                if let action = store.activeAction {
                    let elapsed = workout.isActive ? workout.elapsed : action.elapsed(at: timeline.date)
                    let paused = workout.isActive ? workout.isPaused : action.isPaused
                    VStack(spacing: 12) {
                        WatchWorkoutVisual(item: store.selectedPet.artwork,
                            heartRate: store.settings.isDemo ? 128 : workout.heartRate,
                            progress: elapsed / Double(action.kind.minutes * 60), isDemo: store.settings.isDemo)
                        HStack {
                            Text(action.kind.title).font(.system(size: 10)).foregroundStyle(OD.muted)
                            Spacer()
                            Text(String(format: "%02d:%02d", Int(elapsed) / 60, Int(elapsed) % 60))
                                .font(.system(size: 24, weight: .medium, design: .rounded)).monospacedDigit()
                        }
                        if workout.isActive {
                            HStack {
                                Text("活动能量").foregroundStyle(OD.muted)
                                Spacer()
                                Text(workout.calories.map { "\(Int($0)) kcal" } ?? "—")
                            }.font(.system(size: 10))
                        }
                        Text(paused ? "已暂停" : "完成并记录后，获得今日可用的成长奖励。")
                            .font(.system(size: 9)).foregroundStyle(OD.lilac)
                        HStack(spacing: 7) {
                            Button {
                                if workout.isActive { workout.togglePause() } else { store.togglePause() }
                            } label: {
                                Image(systemName: paused ? "play.fill" : "pause.fill").font(.system(size: 14))
                                    .foregroundStyle(OD.lilac).frame(width: 42, height: 40).background(GlassSurface(radius: 14))
                            }.buttonStyle(.plain).disabled(finishing).accessibilityLabel(paused ? "继续" : "暂停")
                            watchButton(finishing ? "保存中…" : "结束记录", symbol: "checkmark") { finish() }
                                .disabled(finishing || (!workout.isActive && elapsed < 300))
                        }
                        if let error = workout.errorMessage { Text(error).font(.system(size: 10)).foregroundStyle(OD.peach) }
                        if store.settings.isDemo {
                            Button("演示：立即完成") { _ = store.finishAction(demoSkip: true, source: .watch); dismiss() }
                                .font(.system(size: 10)).foregroundStyle(OD.lilac).buttonStyle(.plain)
                        }
                        Text("满五分钟可获得成长奖励。").font(.system(size: 8)).foregroundStyle(OD.muted)
                        Button("结束，不保存") { confirmDiscard = true }
                            .font(.system(size: 9)).foregroundStyle(OD.peach).buttonStyle(.plain).disabled(finishing)
                    }.padding(.horizontal, 8).padding(.top, 9)
                } else { Text("已完成").onAppear { dismiss() } }
            }.foregroundStyle(OD.text).background(.black)
        }.confirmationDialog("放弃本次记录？", isPresented: $confirmDiscard) {
            Button("放弃记录", role: .destructive) { workout.discard(); store.discardAction(); dismiss() }
        }
    }
    private func finish() {
        if workout.isActive {
            finishing = true
            Task {
                if let event = await workout.finish() {
                    if !store.record(event) { store.discardAction(); store.notice = "运动已保存。满五分钟后可获得成长奖励。" }
                    dismiss()
                }
                finishing = false
            }
        } else if store.finishAction(source: .watch) { dismiss() }
        else { store.notice = nil }
    }
}
