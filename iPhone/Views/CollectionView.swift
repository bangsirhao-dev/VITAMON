import SwiftUI

struct CollectionView: View {
    @EnvironmentObject private var store: CompanionStore
    @State private var ownedOnly = false
    @State private var series: ArtEdition?
    @State private var rarity: ArtRarity?
    @State private var selected: Collectible?
    private var items: [Collectible] {
        Collectible.catalog.filter {
            (!ownedOnly || store.world.ownedItemIDs.contains($0.id)) && (series == nil || $0.edition == series) && (rarity == nil || $0.species.rarity == rarity)
        }.sorted { lhs, rhs in
            let left = ArtEdition.allCases.firstIndex(of: lhs.edition)!, right = ArtEdition.allCases.firstIndex(of: rhs.edition)!
            return left == right ? lhs.number < rhs.number : left < right
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    Text("旧版艺术档案").font(.system(size: 26, weight: .semibold))
                    Spacer()
                    Text("\(store.world.ownedItemIDs.count) / \(Collectible.catalog.count)").font(.system(size: 11)).foregroundStyle(OD.muted)
                }
                HStack(spacing: 9) {
                    Button { ownedOnly.toggle() } label: {
                        Text(ownedOnly ? "Owned (\(store.world.ownedItemIDs.count))" : "All (\(Collectible.catalog.count))")
                            .font(.system(size: 11, weight: .medium)).foregroundStyle(OD.text)
                            .frame(maxWidth: .infinity).frame(height: 34)
                            .background(LinearGradient(colors: [Color(hex: 0xC491FF), Color(hex: 0x7438BC)], startPoint: .top, endPoint: .bottom), in: Capsule())
                            .overlay(Capsule().stroke(OD.lilac.opacity(0.65)))
                            .shadow(color: OD.purple.opacity(0.3), radius: 6)
                    }.buttonStyle(.plain)
                    Menu {
                        Button("全部系列") { series = nil }
                        ForEach(ArtEdition.allCases) { value in Button(value.series) { series = value } }
                    } label: { filterLabel(series?.name ?? "Series") }.menuStyle(.borderlessButton).menuIndicator(.hidden)
                    Menu {
                        Button("全部艺术等级") { rarity = nil }
                        ForEach(ArtRarity.allCases) { value in Button(value.rawValue) { rarity = value } }
                    } label: { filterLabel(rarity?.rawValue ?? "Rarity") }.menuStyle(.borderlessButton).menuIndicator(.hidden)
                }
                if items.isEmpty {
                    EmptyState(symbol: "sparkles", title: "这个系列，等待下一次相遇", message: "换一个筛选条件，看看其他伙伴吧。")
                    PrimaryButton(title: "查看所有收藏", symbol: "square.grid.2x2") { ownedOnly = false; series = nil; rarity = nil }
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 14) {
                    ForEach(items) { item in
                        Button { selected = item } label: { collectionCard(item) }.buttonStyle(.plain)
                    }
                }
                Text("艺术等级为角色设定，与健康指标、运动量和交易价值无关。当前收藏保存在本地，尚未铸造 NFT。")
                    .font(.system(size: 9)).foregroundStyle(OD.muted).lineSpacing(4)
            }.padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 24)
        }.scrollIndicators(.hidden)
            .sheet(item: $selected) { CollectibleDetailView(item: $0).preferredColorScheme(.dark) }
    }
    private func filterLabel(_ text: String) -> some View {
        HStack(spacing: 3) {
            Text(text).lineLimit(1).minimumScaleFactor(0.75)
            Image(systemName: "chevron.down").font(.system(size: 7))
        }.font(.system(size: 10)).foregroundStyle(OD.text).frame(maxWidth: .infinity).frame(height: 34).background(GlassSurface(radius: 17))
    }
    private func collectionCard(_ item: Collectible) -> some View {
        let owned = store.world.ownedItemIDs.contains(item.id)
        return VStack(alignment: .leading, spacing: 0) {
            PetScene(item: item).frame(height: 145).padding(.horizontal, 5).padding(.top, 7).opacity(owned ? 1 : 0.43)
                .overlay(alignment: .topTrailing) {
                    if !owned { Image(systemName: "lock.fill").font(.system(size: 9)).foregroundStyle(OD.muted).padding(10) }
                }
            VStack(alignment: .leading, spacing: 5) {
                Text(item.species.rarity.rawValue).font(.system(size: 8, weight: .semibold)).foregroundStyle(Color(hex: 0x282032))
                    .padding(.horizontal, 6).padding(.vertical, 3).background(OD.rarity(item.species.rarity), in: RoundedRectangle(cornerRadius: 4))
                HStack(spacing: 4) {
                    Text(item.species.name + " ✦").font(.system(size: 13, weight: .semibold)).foregroundStyle(OD.text)
                    if store.world.selectedItem.id == item.id { Circle().fill(OD.lilac).frame(width: 4, height: 4) }
                }
                Text("\(item.edition.name) · No.\(item.number)").font(.system(size: 8)).foregroundStyle(OD.muted)
            }.padding(.horizontal, 11).padding(.bottom, 12)
        }.background(GlassSurface(radius: 19))
            .accessibilityElement(children: .combine)
    }
}

struct CollectibleDetailView: View {
    let item: Collectible
    @EnvironmentObject private var store: CompanionStore
    @Environment(\.dismiss) private var dismiss
    private var owned: Bool { store.world.ownedItemIDs.contains(item.id) }
    private var certificate: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(data: (try? encoder.encode(CollectionCertificate(item: item))) ?? Data(), encoding: .utf8) ?? ""
    }
    var body: some View {
        NavigationStack {
            ZStack {
                CosmicBackground()
                ScrollView {
                    VStack(spacing: 18) {
                        HStack {
                            Button { dismiss() } label: { Image(systemName: "chevron.left").font(.system(size: 18)).frame(width: 30, height: 32) }.buttonStyle(.plain)
                            Spacer()
                            Text("Collectible").font(.system(size: 16, weight: .medium))
                            Spacer()
                            Menu {
                                if owned {
                                    ShareLink(item: certificate) { Label("导出艺术版本资料", systemImage: "square.and.arrow.up") }
                                    Button("选中旧版档案") { store.select(item); dismiss() }
                                }
                                Button("关闭") { dismiss() }
                            } label: { Image(systemName: "ellipsis").frame(width: 30, height: 32) }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                        }.foregroundStyle(OD.text)
                        CertificatePanel(item: item, owned: owned)
                        if owned {
                            PrimaryButton(title: store.world.selectedItem.id == item.id ? "已选中旧版档案" : "选中这份旧版档案", symbol: "heart") { store.select(item); dismiss() }
                            ShareLink(item: certificate) { Label("导出收藏艺术资料", systemImage: "square.and.arrow.up").font(.system(size: 12)).foregroundStyle(OD.lilac) }
                        } else {
                            Text("旧版图鉴保留历史版本；V1 伙伴请在孵化与图鉴主页面中获取。")
                                .font(.system(size: 11)).foregroundStyle(OD.muted).lineSpacing(4).multilineTextAlignment(.center)
                        }
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "info.circle")
                            Text("可选的链上凭证与私人健康数据分离。当前为应用内收藏档案，尚未铸造，不是链上所有权证明。")
                        }.font(.system(size: 10)).foregroundStyle(OD.muted).lineSpacing(3)
                    }.padding(.horizontal, 21).padding(.top, 16).padding(.bottom, 25)
                }.scrollIndicators(.hidden)
            }.phoneNavigationStyle()
        }.foregroundStyle(OD.text)
    }
}

struct CertificatePanel: View {
    let item: Collectible
    let owned: Bool
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 5) {
                GlowStar().frame(width: 17, height: 21)
                Text("VITAMON").font(.system(size: 20, weight: .semibold)).italic()
            }.padding(.top, 20)
            Text("DIGITAL COLLECTIBLE ARCHIVE").font(.system(size: 8, weight: .medium)).tracking(1.3).foregroundStyle(OD.muted)
            PetScene(item: item, animated: true).frame(height: 230).padding(.horizontal, 8)
            HStack(spacing: 5) {
                Image(systemName: owned ? "folder.fill" : "lock.fill")
                Text(owned ? "Local Collection" : "Not collected")
            }.font(.system(size: 10, weight: .semibold)).foregroundStyle(OD.peach)
                .padding(.horizontal, 13).padding(.vertical, 7).background(Color(hex: 0x50334C).opacity(0.8), in: Capsule())
                .overlay(Capsule().stroke(OD.peach.opacity(0.45)))
            Text(item.species.name + " ✦").font(.system(size: 27, weight: .semibold))
            Text(item.edition.series).font(.system(size: 10)).foregroundStyle(OD.muted)
            VStack(spacing: 0) {
                detailRow("Edition No.", "#\(item.number)")
                detailRow("Ownership", owned ? "本地收藏 · 你" : "尚未获得", color: owned ? OD.green : OD.muted)
                detailRow("Type", "Digital Collectible")
                detailRow("Release", item.edition.name)
                detailRow("Chain", "Not minted", color: OD.peach)
                detailRow("Created by", "VITAMON Studio")
            }.padding(12).background(.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 15)).padding(.horizontal, 16).padding(.bottom, 18)
        }.frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [Color(hex: 0x3E2C52).opacity(0.6), OD.background.opacity(0.75), Color(hex: 0x33213D)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 32))
            .overlay(RoundedRectangle(cornerRadius: 32).stroke(LinearGradient(colors: [.white.opacity(0.8), OD.purple, OD.lilac.opacity(0.3), Color(hex: 0xDDA7D8), OD.purple], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2))
            .overlay(RoundedRectangle(cornerRadius: 27).inset(by: 6).stroke(OD.lilac.opacity(0.23), lineWidth: 0.8))
            .shadow(color: OD.purple.opacity(0.25), radius: 14)
    }
    private func detailRow(_ label: String, _ value: String, color: Color = OD.text) -> some View {
        HStack {
            Text(label).foregroundStyle(OD.muted)
            Spacer()
            Text(value).foregroundStyle(color)
        }.font(.system(size: 10)).padding(.vertical, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(OD.line.opacity(0.5)).frame(height: 0.5) }
    }
}
