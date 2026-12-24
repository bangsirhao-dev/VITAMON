import SwiftUI

struct FusionView: View {
    @EnvironmentObject private var store: CompanionStore
    @State private var species = Species.ori
    @State private var rarity = PetRarity.r
    @State private var confirm = false
    @State private var result: PrivatePet?
    private var materials: [PrivatePet] { Array(store.habitat.materials(species: species, rarity: rarity).prefix(3)) }
    private var ready: Bool { materials.count == 3 && store.habitat.dust >= (rarity.fusionCost ?? Int.max) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 21) {
                V1Header(title: "Fusion Lab", subtitle: "共鸣融合 · 让重复成为新的发现。")
                HStack { Tag(text: "私人伙伴"); Spacer(); Text("私人星尘 · \(store.habitat.dust)").font(.system(size: 12)).foregroundStyle(OD.lilac) }
                SpeciesSelector(selection: $species)
                Menu("旧系列融合") {
                    ForEach(Species.legacySpecies) { item in Button(item.name) { species = item } }
                }.font(.system(size: 10)).foregroundStyle(OD.muted)
                Picker("材料稀有度", selection: $rarity) {
                    ForEach(Array(PetRarity.allCases.prefix(3))) { Text($0.rawValue + " → " + ($0.next?.rawValue ?? "")).tag($0) }
                }.pickerStyle(.segmented)
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { index in
                        VStack(spacing: 7) {
                            if index < materials.count {
                                PetArtwork(species: species, edition: materials[index].artwork.edition).frame(height: 74)
                                Text(rarity.rawValue + " · 副本").font(.system(size: 10))
                            } else {
                                Image(systemName: "plus").font(.system(size: 24, weight: .ultraLight)).frame(height: 74)
                                Text("等待副本").font(.system(size: 10)).foregroundStyle(OD.muted)
                            }
                        }.frame(maxWidth: .infinity).padding(.vertical, 12).background(GlassSurface(radius: 17))
                    }
                }
                Image(systemName: "arrow.down").foregroundStyle(OD.lilac).frame(maxWidth: .infinity)
                V1PetScene(pet: .init(id: "preview", species: species, rarity: rarity.next ?? .sr, acquiredAt: Date(), origin: "融合预览"))
                    .frame(height: 205)
                HStack { Spacer(); Tag(text: "确定产出 · " + (rarity.next?.rawValue ?? ""), tint: OD.peach); Spacer() }
                Text(species.v1Name).font(.system(size: 24, weight: .semibold)).frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 11) {
                    Label("\(rarity.rawValue) 副本 × 3 ＋ \(rarity.fusionCost ?? 0) 私人星尘", systemImage: "sparkles")
                        .font(.system(size: 13, weight: .medium))
                    Text("随身伙伴、锁定伙伴和唯一一份收藏会保留。材料扣除与产物生成一次完成；隐藏款不参与融合。")
                        .font(.system(size: 11)).foregroundStyle(OD.muted).lineSpacing(4)
                }.card(padding: 17)
                PrimaryButton(title: ready ? "查看消耗并融合" : "等待足够副本与私人星尘", symbol: "arrow.triangle.merge") { confirm = true }
                    .disabled(!ready).opacity(ready ? 1 : 0.5)
                Text("私人材料与产物保持绑定，不会转入艺术库存。艺术融合在图鉴 → 艺术收藏中单独进行。")
                    .font(.system(size: 10)).foregroundStyle(OD.muted).lineSpacing(4)
            }.padding(21)
        }.scrollIndicators(.hidden)
            .confirmationDialog("消耗 \(rarity.rawValue) 副本 × 3 和 \(rarity.fusionCost ?? 0) 私人星尘，获得 \(species.name) \(rarity.next?.rawValue ?? "")？", isPresented: $confirm, titleVisibility: .visible) {
                Button("确认融合") { result = store.fuse(species: species, rarity: rarity) }
            } message: { Text("融合会消耗选定副本。随身伙伴与锁定项会保留。") }
            .sheet(item: $result) { PetRevealView(pet: $0).preferredColorScheme(.dark) }
    }
}
