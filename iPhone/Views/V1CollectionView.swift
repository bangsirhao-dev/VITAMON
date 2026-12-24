import SwiftUI

private struct PetDesign: Identifiable {
    let species: Species
    let rarity: PetRarity
    var id: String { species.rawValue + "-" + rarity.rawValue }
    var pet: PrivatePet { .init(id: "preview-" + id, species: species, rarity: rarity, acquiredAt: Date(), origin: "First Light") }
    static var all: [Self] { Species.allCases.flatMap { species in PetRarity.allCases.map { .init(species: species, rarity: $0) } } }
}

struct V1CollectionView: View {
    @EnvironmentObject private var store: CompanionStore
    @StateObject private var art = ArtClient()
    @State private var domain = 0
    @State private var filter: PetRarity?
    @State private var selected: PrivatePet?
    @State private var legacy = false
    @State private var exchange = false
    @State private var odds = false
    @State private var artSpecies = Species.ori
    @State private var confirmArtFusion = false
    private var designs: [PetDesign] { PetDesign.all.filter { design in (design.species.isCore || store.habitat.pets.contains(where: { $0.species == design.species }) || (art.snapshot?.items.contains(where: { $0.species == design.species }) ?? false)) && (filter == nil || design.rarity == filter) } }
    private var artMaterials: [ArtItem] {
        guard let snapshot = art.snapshot else { return [] }
        for species in Species.allCases {
            for rarity in PetRarity.allCases.prefix(3) {
                let group = snapshot.items.filter { $0.species == species && $0.rarity == rarity }
                let available = group.filter { $0.locked == nil }.sorted { $0.id < $1.id }
                if group.count >= 4 && available.count >= 3 && snapshot.dust >= (rarity.fusionCost ?? Int.max) { return Array(available.prefix(3)) }
            }
        }
        return []
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                V1Header(title: "Collection Vault", subtitle: "把相遇，珍藏成一个小小宇宙。")
                Picker("库存", selection: $domain) { Text("私人伙伴").tag(0); Text("艺术收藏").tag(1) }.pickerStyle(.segmented)
                HStack {
                    Text("VITAMON · 核心伙伴系列").font(.system(size: 11)).foregroundStyle(OD.muted)
                    Spacer()
                    Text("\(domain == 0 ? Set(store.habitat.pets.filter { $0.species.isCore }.map(\.designID)).count : Set((store.settings.isDemo ? art.snapshot?.items : nil)?.filter { $0.species.isCore }.map { $0.species.rawValue + $0.rarity.rawValue } ?? []).count) / 25")
                        .font(.system(size: 12, weight: .semibold))
                }
                if domain == 1 { artControls }
                HStack {
                    Tag(text: domain == 0 ? "私人星尘 · \(store.habitat.dust)" : "艺术星尘 · \(store.settings.isDemo ? art.snapshot?.dust ?? 0 : 0)")
                    Spacer()
                    Menu(filter?.rawValue ?? "全部稀有度") {
                        Button("全部") { filter = nil }
                        ForEach(PetRarity.allCases) { rarity in Button(rarity.rawValue + " · " + rarity.title) { filter = rarity } }
                    }.font(.system(size: 11)).foregroundStyle(OD.lilac)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(designs) { design in designCard(design) }
                }
                Label(domain == 0 ? "健康与成长故事，仅属于你。" : "艺术库存独立，不接收健康与私人养成记录。", systemImage: domain == 0 ? "lock" : "arrow.left.arrow.right")
                    .font(.system(size: 10)).foregroundStyle(OD.muted).lineSpacing(4).card(padding: 14)
                Button("查看旧版艺术档案 · \(store.world.ownedItemIDs.count) 款") { legacy = true }
                    .font(.system(size: 11)).foregroundStyle(OD.lilac).buttonStyle(.plain)
                Text("VITAMON 五系 × 五档稀有度，共 25 款设计；三种成长形态独立于稀有度。旧伙伴保留。实例编号不表示发行总量；当前没有钱包、现金寄售或链上铸造。")
                    .font(.system(size: 10)).foregroundStyle(OD.muted).lineSpacing(4)
            }.padding(21)
        }.scrollIndicators(.hidden)
            .sheet(item: $selected) { pet in
                if domain == 0 { PrivatePetDetail(pet: pet).preferredColorScheme(.dark) }
                else { ArtDetail(pet: pet, art: art).preferredColorScheme(.dark) }
            }
            .sheet(isPresented: $legacy) {
                NavigationStack { CollectionView().toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { legacy = false } } } }.preferredColorScheme(.dark)
            }
            .sheet(isPresented: $exchange) { ExchangeView(art: art).preferredColorScheme(.dark) }
            .sheet(isPresented: $odds) { EggOddsView(tier: .e1, isArt: true) }
            .confirmationDialog("艺术融合", isPresented: $confirmArtFusion, titleVisibility: .visible) {
                Button("确认消耗并融合") {
                    let ids = artMaterials.map(\.id)
                    Task { await art.mutate("fuse", body: ["material_ids": ids]) }
                }
            } message: {
                if let first = artMaterials.first { Text("消耗 \(first.species.name) \(first.rarity.rawValue) × 3 和 \(first.rarity.fusionCost ?? 0) 艺术星尘，确定获得 \(first.rarity.next?.rawValue ?? "")。保留至少一份原版本。") }
            }

    }
    @ViewBuilder private var artControls: some View {
        if let snapshot = art.snapshot, store.settings.isDemo {
            VStack(alignment: .leading, spacing: 12) {
                Tag(text: "本机服务端沙盒 · 两个演示账号", tint: OD.peach)
                Text("本周收藏互动 \(snapshot.interaction_days) / 3 天 · 艺术保底 \(min(9,snapshot.misses)) / 9")
                    .font(.system(size: 11)).foregroundStyle(OD.muted)
                SpeciesSelector(selection: $artSpecies)
                HStack {
                    Button("记录收藏互动") { Task { await art.mutate("interact", body: ["kind": "view"]) } }
                    Spacer(); Button("概率") { odds = true }
                }.font(.system(size: 11)).foregroundStyle(OD.lilac).buttonStyle(.plain)
                PrimaryButton(title: snapshot.egg_claimed ? "本周艺术蛋已领取" : "领取本周艺术蛋", symbol: "sparkles") {
                    Task { await art.mutate("hatch", body: ["species": artSpecies.rawValue]) }
                }.disabled(snapshot.egg_claimed || snapshot.interaction_days < 3 || art.isLoading)
                HStack {
                    Button("艺术融合") { confirmArtFusion = true }.disabled(artMaterials.isEmpty)
                    Spacer(); Button("查看交换") { exchange = true }
                    Spacer(); Button("刷新") { Task { await art.refresh() } }
                }.font(.system(size: 12)).foregroundStyle(OD.lilac).buttonStyle(.plain)
            }.card(padding: 15).disabled(art.isLoading)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text("艺术收藏服务尚未开放").font(.system(size: 15, weight: .semibold))
                Text("艺术蛋、艺术星尘与归属独立记录。真实交换需要发布后的账号与库存服务。私人伙伴不进入这里。")
                    .font(.system(size: 11)).foregroundStyle(OD.muted).lineSpacing(4)
                #if os(macOS)
                if store.settings.isDemo {
                    PrimaryButton(title: art.isLoading ? "正在连接…" : "连接本机艺术交换演示", symbol: "network") {
                        Task { await art.connectSandbox(isDemo: store.settings.isDemo) }
                    }.disabled(art.isLoading)
                }
                #endif
            }.card(padding: 16)
        }
        if let error = art.error { Text(error).font(.system(size: 11)).foregroundStyle(OD.peach).textSelection(.enabled) }
    }
    private func designCard(_ design: PetDesign) -> some View {
        let copies = domain == 0 ? store.habitat.pets.filter { $0.designID == design.id } :
            (store.settings.isDemo ? art.snapshot?.items.filter { $0.species == design.species && $0.rarity == design.rarity }.map(\.pet) ?? [] : [])
        return Button {
            if let pet = copies.first { selected = pet }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Tag(text: design.rarity.rawValue + " · " + design.rarity.title, tint: design.rarity.color)
                PetArtwork(species: design.species, edition: design.pet.artwork.edition).frame(height: 106).opacity(copies.isEmpty ? 0.25 : 1)
                Text(design.species.v1Name).font(.system(size: 12, weight: .semibold))
                HStack { Text(design.species.element); Spacer(); Text(copies.isEmpty ? "未发现" : "× \(copies.count)") }
                    .font(.system(size: 9)).foregroundStyle(OD.muted)
            }.padding(12).foregroundStyle(OD.text).background(GlassSurface(radius: 18, highlighted: !copies.isEmpty))
        }.buttonStyle(.plain).disabled(copies.isEmpty)
    }
}

struct PrivatePetDetail: View {
    let pet: PrivatePet
    @EnvironmentObject private var store: CompanionStore
    @Environment(\.dismiss) private var dismiss
    private var copies: [PrivatePet] { store.habitat.pets.filter { $0.designID == pet.designID } }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    V1PetScene(pet: pet, level: pet.level(in: store.world.rewardedEvents)).frame(height: 230)
                    Text(pet.species.v1Name).font(.system(size: 26, weight: .semibold))
                    Tag(text: pet.species.element + " · " + pet.rarity.rawValue)
                    Text("First Light · \(pet.origin)\n私人伙伴 · 不可交换 · \(copies.count) 个实例")
                        .font(.system(size: 11)).foregroundStyle(OD.muted).lineSpacing(5)
                    ForEach(copies) { copy in
                        VStack(alignment: .leading, spacing: 12) {
                            HStack { Text("Lv.\(copy.level(in: store.world.rewardedEvents)) · \(copy.stage(in: store.world.rewardedEvents))"); Spacer(); if copy.id == store.selectedPet.id { Tag(text: "随身") } }
                            Text(String(copy.id.prefix(22))).font(.system(size: 9, design: .monospaced)).foregroundStyle(OD.muted)
                            HStack {
                                Button("设为伙伴") { store.selectPet(copy) }
                                Spacer()
                                Button(store.habitat.preference(copy).locked ? "解除收藏锁定" : "锁定收藏") {
                                    store.setPetPreference(copy, locked: !store.habitat.preference(copy).locked)
                                }
                            }.foregroundStyle(OD.lilac).buttonStyle(.plain)
                        }.font(.system(size: 11)).card(padding: 15)
                    }
                }.padding(23)
            }.background { CosmicBackground() }.foregroundStyle(OD.text)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
}

struct ArtDetail: View {
    let pet: PrivatePet
    @ObservedObject var art: ArtClient
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                V1PetScene(pet: pet).frame(height: 260)
                Text(pet.species.v1Name).font(.title2)
                Tag(text: pet.rarity.rawValue + " · 艺术收藏")
                Text("First Light · 站内实例档案\n\(pet.id)\n\n本机服务端沙盒 · Not minted\n不包含健康度、运动记录或私人培养历史。")
                    .font(.system(size: 11)).foregroundStyle(OD.muted).multilineTextAlignment(.center).textSelection(.enabled)
                if let item = art.snapshot?.items.first(where: { $0.id == pet.id }) {
                    Button(item.locked == "favorite" ? "解除艺术收藏锁定" : "锁定艺术收藏") {
                        Task { await art.mutate("lock", body: ["item_id": item.id, "locked": item.locked != "favorite"]) }
                    }.foregroundStyle(OD.lilac).disabled(art.isLoading || (item.locked != nil && item.locked != "favorite"))
                }
                if let error = art.error { Text(error).font(.caption).foregroundStyle(OD.peach) }
                Spacer()
            }.padding(24).background { CosmicBackground() }.foregroundStyle(OD.text)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
}

struct ExchangeView: View {
    @ObservedObject var art: ArtClient
    @Environment(\.dismiss) private var dismiss
    private var pair: (ArtItem, ArtItem)? {
        guard let snapshot = art.snapshot else { return nil }
        for own in snapshot.items where own.locked == nil {
            if let peer = snapshot.peers.first(where: { $0.rarity == own.rarity && $0.species != own.species }) { return (own,peer) }
        }
        return nil
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("交换一个新故事").font(.system(size: 26, weight: .semibold))
                    Tag(text: "本机艺术交换沙盒 · V1 免费", tint: OD.peach)
                    Text("同稀有度一对一 · 账号满 14 天 · 持有满 7 天\n每账号每周至多 2 次，提议 24 小时有效。接收方确认时同时过户；撤销或过期释放锁定。")
                        .font(.system(size: 11)).foregroundStyle(OD.muted).lineSpacing(5)
                    if let pair {
                        HStack {
                            VStack { PetArtwork(species: pair.0.species).frame(height: 130); Text(pair.0.species.name + " " + pair.0.rarity.rawValue) }
                            Image(systemName: "arrow.left.arrow.right").foregroundStyle(OD.lilac)
                            VStack { PetArtwork(species: pair.1.species).frame(height: 130); Text(pair.1.species.name + " " + pair.1.rarity.rawValue) }
                        }.font(.system(size: 12))
                        PrimaryButton(title: "向演示账号发送交换提议", symbol: "arrow.left.arrow.right") {
                            Task { await art.mutate("offer", body: ["offered": pair.0.id, "wanted": pair.1.id]) }
                        }.disabled(art.isLoading)
                    }
                    ForEach(art.snapshot?.offers ?? []) { offer in
                        VStack(alignment: .leading, spacing: 11) {
                            Text(status(offer.status)).font(.system(size: 15, weight: .semibold))
                            Text("\(offer.sender) → \(offer.receiver)\n到期：\(Date(timeIntervalSince1970: offer.expires).formatted(date: .abbreviated, time: .shortened))")
                                .font(.system(size: 10)).foregroundStyle(OD.muted)
                            if offer.status == "pending" {
                                PrimaryButton(title: "模拟对方确认 · 服务端同时过户", symbol: "checkmark") {
                                    Task { await art.mutate("accept", body: ["offer_id": offer.id], asFriend: offer.receiver != art.snapshot?.account) }
                                }.disabled(art.isLoading)
                                Button("撤销提议并解除锁定") { Task { await art.mutate("cancel", body: ["offer_id": offer.id]) } }
                                    .buttonStyle(.plain).font(.system(size: 12)).foregroundStyle(OD.lilac).disabled(art.isLoading)
                            }
                        }.card(padding: 17)
                    }
                    if let error = art.error { Text(error).font(.system(size: 11)).foregroundStyle(OD.peach) }
                    Text("本页操作两个演示账号。个人模式未开放真实账号交换；库存判定、锁定、限额和过户由本机服务端处理。")
                        .font(.system(size: 10)).foregroundStyle(OD.muted).lineSpacing(4)
                }.padding(23)
            }.background { CosmicBackground() }.foregroundStyle(OD.text)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
    private func status(_ value: String) -> String {
        ["pending": "等待对方确认 · 藏品已锁定", "completed": "交换完成 · 双方已过户", "cancelled": "提议已撤销", "expired": "提议已过期 · 已解锁"][value] ?? value
    }
}
