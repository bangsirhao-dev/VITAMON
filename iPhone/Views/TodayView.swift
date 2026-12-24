import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var store: CompanionStore
    @EnvironmentObject private var health: HealthService
    @State private var manualMode: GuidanceMode?
    @State private var selectedAction: ActionKind?
    @State private var showHealth = false
    private var snapshot: HealthSnapshot { store.settings.isDemo ? .demo : health.snapshot }
    private var move: NextMove { .recommend(health: snapshot, energy: store.settings.energy, dailyGoal: store.settings.dailyGoal) }
    private var mode: GuidanceMode { manualMode ?? move.mode }
    private var action: ActionKind { manualMode == nil ? move.action : mode.action }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                V1Header(title: "VITAMON", subtitle: store.settings.isDemo ? "HEALTH × COMPANION × COLLECTION · DEMO" : "A LITTLE TIME FOR YOU")
                VStack(alignment: .leading, spacing: 8) {
                    HStack { Text("Next Move").font(.system(size: 21, weight: .semibold)); Spacer(); Text("今天，做点什么？").font(.system(size: 10)).foregroundStyle(OD.muted) }
                    ForEach(GuidanceMode.allCases) { choice in
                        Button { manualMode = choice } label: {
                            HStack(spacing: 14) {
                                Image(systemName: choice.symbol).frame(width: 22)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(choice.rawValue).font(.system(size: 17, weight: .semibold))
                                    Text("\(choice.caption) · \(choice.action.minutes) 分钟").font(.system(size: 10)).foregroundStyle(OD.muted)
                                }
                                Spacer()
                                if mode == choice { Image(systemName: "sparkle").foregroundStyle(OD.lilac) }
                            }.foregroundStyle(OD.text).padding(10).background(GlassSurface(radius: 17, highlighted: mode == choice))
                        }.buttonStyle(.plain).accessibilityAddTraits(mode == choice ? .isSelected : [])
                    }
                }.card(padding: 16)
                V1PetScene(pet: store.selectedPet, level: store.selectedPet.level(in: store.world.rewardedEvents)).frame(height: 170)
                HStack {
                    Text(store.selectedPet.species.v1Name).font(.system(size: 15, weight: .semibold))
                    Text("Lv.\(store.selectedPet.level(in: store.world.rewardedEvents))").font(.system(size: 10)).foregroundStyle(OD.muted)
                    Spacer(); Tag(text: store.selectedPet.species.element + " · " + store.selectedPet.rarity.rawValue)
                }
                WellnessCard(value: store.wellness(health: snapshot), compact: true)
                PrimaryButton(title: "开始 \(mode.rawValue) · \(action.minutes) 分钟", symbol: "play.fill") { selectedAction = action }
                Text(manualMode == nil ? move.reason : "按你舒服的节奏进行。完成活动或恢复计划，都算一个有效日。")
                    .font(.system(size: 10)).foregroundStyle(OD.muted).lineSpacing(4)
                HStack(spacing: 7) {
                    ForEach(Energy.allCases) { energy in
                        Button(energy.title) { store.updateEnergy(energy); manualMode = nil }
                            .font(.system(size: 11)).buttonStyle(.plain).foregroundStyle(store.settings.energy == energy ? OD.lilac : OD.muted)
                            .frame(maxWidth: .infinity).padding(.vertical, 10).background(GlassSurface(radius: 12, highlighted: store.settings.energy == energy))
                    }
                }
                Button("查看健康数据与建议依据") { showHealth = true }.font(.system(size: 11)).foregroundStyle(OD.lilac).buttonStyle(.plain)
            }.padding(21)
        }.scrollIndicators(.hidden)
            .task(id: snapshot.fetchedAt) { store.rememberRest(snapshot) }
            .refreshable { if store.settings.healthRequested && !store.settings.isDemo { await health.refresh() } }
            .sheet(item: $selectedAction) { ActionDetailView(kind: $0).preferredColorScheme(.dark) }
            .sheet(isPresented: $showHealth) { HealthDetailView().preferredColorScheme(.dark) }
    }
}

struct RecommendationCard: View {
    let mode: GuidanceMode
    let action: ActionKind
    var onStart: () -> Void
    var body: some View {
        Button(action: onStart) {
            ZStack(alignment: .leading) {
                LinearGradient(colors: [Color(hex: 0x723AB3), Color(hex: 0x4B286B), Color(hex: 0x8B5CAE)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Ellipse().stroke(Color(hex: 0xE7ABFF).opacity(0.4), lineWidth: 22).frame(width: 390, height: 110).rotationEffect(.degrees(-18)).offset(x: 20, y: 75).blur(radius: 8).frame(width: 0, height: 0)
                Ellipse().stroke(Color(hex: 0xE7C9FF).opacity(0.5), lineWidth: 1).frame(width: 370, height: 95).rotationEffect(.degrees(-16)).offset(x: 50, y: 63).frame(width: 0, height: 0)
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: mode.symbol).font(.system(size: 29, weight: .medium)).shadow(color: OD.lilac, radius: 7).frame(width: 32).padding(.top, 3)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(mode.rawValue).font(.system(size: 25, weight: .semibold))
                        Text(mode == .reset ? "留白 \(action.minutes) 分钟，让今天慢下来。\n恢复，也能给伙伴带来能量。" : mode == .move ? "\(action.minutes) 分钟轻松散步，\n让身体和心情，找回一点平衡。" : "\(action.minutes) 分钟轻松慢跑，\n按舒服的节奏，往前多探索一点。")
                            .font(.system(size: 11)).lineSpacing(4).foregroundStyle(OD.text.opacity(0.85))
                    }
                    Spacer(minLength: 0)
                    GlowStar().frame(width: 12, height: 19).padding(.top, 6)
                }.padding(21)
            }.frame(minHeight: 148).clipShape(RoundedRectangle(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(LinearGradient(colors: [Color.white.opacity(0.8), OD.purple, OD.lilac], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.3))
                .shadow(color: OD.purple.opacity(0.4), radius: 11, y: 3)
        }.buttonStyle(.plain).foregroundStyle(OD.text).accessibilityLabel("开始 \(mode.rawValue)，\(action.title)，\(action.minutes) 分钟")
    }
}
