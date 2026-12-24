import SwiftUI

struct CompanionView: View {
    @EnvironmentObject private var store: CompanionStore
    @EnvironmentObject private var health: HealthService
    @State private var selectedAction: ActionKind?
    @State private var series = false
    private var pet: PrivatePet { store.selectedPet }
    private var level: Int { pet.level(in: store.world.rewardedEvents) }
    private var snapshot: HealthSnapshot { store.settings.isDemo ? .demo : health.snapshot }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                V1Header(title: "Companion", subtitle: "每一个好习惯，都有它陪你。")
                Button { series = true } label: {
                    HStack { Label("核心伙伴系列 · 五系三形态", systemImage: "sparkles"); Spacer(); Image(systemName: "chevron.right") }
                        .font(.system(size: 11)).foregroundStyle(OD.lilac).padding(13).background(GlassSurface(radius: 15))
                }.buttonStyle(.plain)
                V1PetScene(pet: pet, level: level).frame(height: 225)
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(pet.species.v1Name).font(.system(size: 24, weight: .semibold))
                        Text("\(pet.species.name) · Lv.\(level)").font(.system(size: 12)).foregroundStyle(OD.muted)
                    }
                    Spacer(); Tag(text: pet.species.element + " · " + pet.rarity.rawValue, tint: pet.rarity.color)
                }
                WellnessCard(value: store.wellness(health: snapshot)).card(padding: 17)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(pet.stage(in: store.world.rewardedEvents)).font(.system(size: 14, weight: .semibold))
                        Spacer(); Text("\(pet.xp(in: store.world.rewardedEvents) % 120) / 120 XP").font(.system(size: 10)).foregroundStyle(OD.muted)
                    }
                    NeonProgressBar(progress: Double(pet.xp(in: store.world.rewardedEvents) % 120) / 120)
                    Text("Lv.5 成长体 · Lv.10 共鸣星光 · Lv.20 觉醒体\n普通伙伴也可成长到最高阶段，稀有度保持不变。")
                        .font(.system(size: 10)).foregroundStyle(OD.muted).lineSpacing(3)
                    Picker("成长主题", selection: Binding(get: { store.habitat.preference(pet).path }, set: { store.setPetPreference(pet, path: $0) })) {
                        ForEach(GrowthPath.allCases) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)
                    Text(store.habitat.preference(pet).path.story)
                        .font(.system(size: 10)).foregroundStyle(OD.lilac)
                }.card(padding: 17)
                PrimaryButton(title: "陪伴一下 · 记录今日互动", symbol: "heart") { store.checkIn(); store.notice = "今天的陪伴已记录。一天一次进度，不必反复操作。" }
                PrimaryButton(title: "一起做件小事", symbol: "sparkles") { selectedAction = .rest }
                Menu("更换随身伙伴 · \(store.habitat.pets.count) 位") {
                    ForEach(store.habitat.pets) { item in
                        Button("\(item.species.name) · \(item.rarity.rawValue) · Lv.\(item.level(in: store.world.rewardedEvents))") { store.selectPet(item) }
                    }
                }.font(.system(size: 12)).foregroundStyle(OD.lilac)
                Text("休养、暂停或数据缺失不会让伙伴死亡、消失或降低稀有度。健康度只影响陪伴反馈。")
                    .font(.system(size: 10)).foregroundStyle(OD.muted).lineSpacing(4)
            }.padding(21)
        }.scrollIndicators(.hidden)
            .task(id: snapshot.fetchedAt) { store.rememberRest(snapshot) }
            .sheet(item: $selectedAction) { ActionDetailView(kind: $0).preferredColorScheme(.dark) }
            .sheet(isPresented: $series) { PetSeriesView() }
    }
}
