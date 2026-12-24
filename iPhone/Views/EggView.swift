import SwiftUI

struct EggView: View {
    @EnvironmentObject private var store: CompanionStore
    @State private var tier = EggTier.e2
    @State private var species = Species.ori
    @State private var showOdds = false
    @State private var revealed: PrivatePet?
    private var current: WeeklyEgg { store.habitat.week(containing: Date(), events: store.world.completions) }
    private var ready: [WeeklyEgg] { store.habitat.readyWeeks(events: store.world.completions) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                V1Header(title: "Hatching Room", subtitle: "每一个好习惯，都在给予它能量。")
                HStack { Tag(text: "私人伙伴蛋 · 不可交换"); Spacer(); if store.settings.isDemo { Tag(text: "DEMO") } }
                IncubationChamber().frame(height: 245).hueRotation(.degrees(Double(tier.rawValue - 1) * 10))
                HStack(spacing: 6) {
                    ForEach(EggTier.allCases) { item in
                        Button { tier = item } label: {
                            VStack(spacing: 5) {
                                Text("E\(item.rawValue)").font(.system(size: 15, weight: .semibold))
                                Text(item.name).font(.system(size: 9))
                            }.foregroundStyle(OD.text).frame(maxWidth: .infinity).padding(.vertical, 10)
                                .background(GlassSurface(radius: 12, highlighted: tier == item))
                        }.buttonStyle(.plain)
                    }
                }
                HStack {
                    Text(tier.name).font(.system(size: 25, weight: .semibold))
                    Spacer(); Button("查看概率") { showOdds = true }.font(.system(size: 11)).foregroundStyle(OD.lilac).buttonStyle(.plain)
                }
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("本周有效日").font(.system(size: 13))
                        Spacer(); Text("\(current.validDays) / 7").font(.system(size: 18, weight: .semibold))
                    }
                    NeonProgressBar(progress: Double(current.validDays) / 7)
                    HStack {
                        Text("当前预计：\(current.tier?.name ?? "等待第一次行动")")
                        Spacer(); Text("近 28 日 \(current.days28) 天")
                    }.font(.system(size: 10)).foregroundStyle(OD.muted)
                    Text("E1 · 1 天　E2 · 3 天　E3 · 5 天\nE4 · 本周 6 天，且近 28 日 18 天")
                        .font(.system(size: 10)).foregroundStyle(OD.muted).lineSpacing(4)
                    Text("时区 \(store.habitat.timeZoneID) · 周一开始\n周末结束后预留 48 小时补算；每周只领最高档一枚。")
                        .font(.system(size: 9)).foregroundStyle(OD.muted).lineSpacing(4)
                }.card(padding: 16)
                Text("选择相遇的属性").font(.system(size: 13, weight: .medium))
                SpeciesSelector(selection: $species)
                if let week = ready.first, let earnedTier = week.tier {
                    Text("已结算 · \(week.id) 周 · \(earnedTier.name)").font(.system(size: 11)).foregroundStyle(OD.green)
                    PrimaryButton(title: "孵化 \(earnedTier.name) · 免费", symbol: "sparkles") {
                        revealed = store.hatchWeek(week.id, species: species)
                    }
                } else {
                    Text("本周尚未结算。先完成适合自己的计划，下一次相遇会如期到来。")
                        .font(.system(size: 12)).foregroundStyle(OD.muted).lineSpacing(5).card(padding: 16)
                }
                Text("连续 \(min(9, store.habitat.misses)) / 9 次未得 SR+；下一次触发保底时至少 SR。\n授权活动分钟达到个人目标，或完成完整自主活动／恢复计划，都算有效日；五分钟可先获得成长。超额运动不追加天数；自主计时与恢复享同等机会。")
                    .font(.system(size: 10)).foregroundStyle(OD.muted).lineSpacing(4)
            }.padding(21)
        }.scrollIndicators(.hidden)
            .sheet(isPresented: $showOdds) { EggOddsView(tier: tier, isArt: false) }
            .sheet(item: $revealed) { PetRevealView(pet: $0).preferredColorScheme(.dark) }
    }
}

struct EggOddsView: View {
    let tier: EggTier
    var isArt = false
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 23) {
                Text(isArt ? "艺术蛋概率" : tier.name + " · 概率").font(.system(size: 27, weight: .semibold))
                Text("VITAMON · 五系属性均可选择\n概率稀缺，不宣称固定发行数量。")
                    .font(.system(size: 12)).foregroundStyle(OD.muted).lineSpacing(4)
                ForEach(PetRarity.allCases) { rarity in
                    HStack {
                        Tag(text: rarity.rawValue + " · " + rarity.title, tint: rarity.color)
                        Spacer()
                        Text(String(format: "%g%%", (isArt ? EggTier.artOdds : tier.odds)[rarity.rank]))
                    }
                }
                Text("连续 9 次未获得 SR、SSR 或隐藏款，第 10 次至少 SR，按当前池中这三档相对权重重新分配。获得 SR+ 后重新计数。私人与艺术分开累计，融合不参与保底。")
                    .font(.system(size: 12)).foregroundStyle(OD.muted).lineSpacing(6)
                Text("蛋档位不会直接领取不同艺术库存。私人健康习惯只影响私人蛋，不影响艺术发行、交换、融合或价格。")
                    .font(.system(size: 11)).foregroundStyle(OD.muted).lineSpacing(5)
                Spacer()
            }.padding(25).background { CosmicBackground() }.foregroundStyle(OD.text)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }.preferredColorScheme(.dark)
    }
}
