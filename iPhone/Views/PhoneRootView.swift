import SwiftUI

enum PhoneTab: String, CaseIterable {
    case today = "今日", companion = "伙伴", eggs = "孵化", fusion = "融合", collection = "图鉴"
    var symbol: String {
        switch self {
        case .today: return "house"
        case .companion: return "cat"
        case .eggs: return "oval"
        case .fusion: return "arrow.triangle.merge"
        case .collection: return "diamond"
        }
    }
}

struct PhoneRootView: View {
    @EnvironmentObject private var store: CompanionStore
    @State private var tab = PhoneTab.today
    @State private var showSession = false
    init(initialTab: PhoneTab = .today) { _tab = State(initialValue: initialTab) }
    var body: some View {
        Group {
            if store.settings.hasOnboarded {
                ZStack {
                    CosmicBackground()
                    Group {
                        switch tab {
                        case .today: TodayView()
                        case .companion: CompanionView()
                        case .eggs: EggView()
                        case .fusion: FusionView()
                        case .collection: V1CollectionView()
                        }
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(spacing: 0) {
                        if let action = store.activeAction {
                            Button { showSession = true } label: {
                                HStack {
                                    Image(systemName: action.kind.symbol)
                                    Text("\(action.kind.title) · \(action.isPaused ? "已暂停" : "正在进行")")
                                    Spacer()
                                    Image(systemName: "arrow.up.right")
                                }.font(.system(size: 13, weight: .medium)).foregroundStyle(OD.mint)
                                    .padding(16).background(OD.raised)
                            }.buttonStyle(.plain)
                        }
                        tabBar
                    }.background(OD.background)
                }
                .sheet(isPresented: $showSession) { ActionSessionView().preferredColorScheme(.dark) }
                .overlay(alignment: .top) {
                    if let notice = store.notice {
                        Text(notice).font(.subheadline).foregroundStyle(OD.background)
                            .padding(16).background(OD.mint, in: RoundedRectangle(cornerRadius: 18))
                            .padding(20).shadow(radius: 20).onTapGesture { store.notice = nil }
                            .task(id: notice) {
                                try? await Task.sleep(for: .seconds(4))
                                if store.notice == notice { store.notice = nil }
                            }
                    }
                }
            } else { WelcomeView() }
        }.foregroundStyle(OD.text)
    }
    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(PhoneTab.allCases, id: \.self) { item in
                Button { tab = item } label: {
                    VStack(spacing: 7) {
                        Group {
                            if item == .companion { CompanionGlyph().frame(width: 22, height: 22) }
                            else { Image(systemName: item.symbol).font(.system(size: 19, weight: .medium)).frame(height: 22) }
                        }
                        Text(item.rawValue).font(.system(size: 8, weight: .medium))
                    }.foregroundStyle(tab == item ? OD.mint : OD.muted.opacity(0.7))
                        .frame(maxWidth: .infinity).frame(minHeight: 57)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(tab == item ? [.isSelected] : [])
            }
        }.padding(.horizontal, 12).padding(.top, 6)
            .overlay(alignment: .top) { Rectangle().fill(OD.line).frame(height: 1) }
    }
}

struct WelcomeView: View {
    @EnvironmentObject private var store: CompanionStore
    @EnvironmentObject private var health: HealthService
    @State private var connecting = false
    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack {
                        BrandMark()
                        Spacer()
                        Eyebrow(text: "A LITTLE TIME FOR YOU")
                    }
                    VStack(alignment: .leading, spacing: 13) {
                        Eyebrow(text: "YOUR OTHER WORLD", color: OD.mint)
                        Text("把一点时间，\n还给自己。").font(.system(size: 38, weight: .semibold)).lineSpacing(4)
                        Text("照顾好自己，也养大一个小小的世界。")
                            .font(.system(size: 14)).foregroundStyle(OD.muted)
                    }
                    PetScene(item: .init(species: store.habitat.starterSpecies, edition: .original), animated: true)
                        .frame(height: min(geometry.size.height * 0.36, 320))
                        .clipShape(RoundedRectangle(cornerRadius: 32))
                        .overlay(alignment: .bottomLeading) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("MEET " + store.habitat.starterSpecies.name.uppercased()).font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(2)
                                Text("选择你的第一位 N 伙伴。").font(.system(size: 14, weight: .medium))
                            }.padding(22)
                        }
                    SpeciesSelector(selection: Binding(get: { store.habitat.starterSpecies }, set: { store.chooseStarter($0) }))
                    Text("入门伙伴固定为 N，不占每周蛋和孵化保底。可先选择恢复计划，不必连接健康数据。").font(.system(size: 11)).foregroundStyle(OD.muted)
                    VStack(spacing: 15) {
                        PrimaryButton(title: connecting ? "正在连接…" : "连接 Apple 健康", symbol: "heart.fill") {
                            connecting = true
                            Task {
                                let requested = await health.authorize()
                                if requested { store.markHealthRequested(); store.configure(demo: false) }
                                connecting = false
                            }
                        }.disabled(connecting)
                        Button("暂不连接，开始我的养成") { store.configure(demo: false) }
                            .font(.system(size: 14, weight: .medium)).foregroundStyle(OD.text).buttonStyle(.plain)
                        Button("先体验演示 →") { store.configure(demo: true) }
                            .font(.system(size: 12)).foregroundStyle(OD.muted).buttonStyle(.plain)
                        if let error = health.errorMessage { Text(error).font(.caption).foregroundStyle(OD.peach) }
                    }
                    Text("数据读取由你授权。健康数据仅用于个人建议，不进入数字收藏凭证。")
                        .font(.system(size: 11)).foregroundStyle(OD.muted).lineSpacing(4).multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }.padding(26).frame(minHeight: geometry.size.height, alignment: .top)
            }.scrollIndicators(.hidden).background(OD.background)
        }
    }
}

struct BrandMark: View {
    var body: some View {
        HStack(spacing: 8) {
            AppArtwork.image(named: "vitamon-icon-master").resizable().scaledToFit()
                .frame(width: 38, height: 38).clipShape(RoundedRectangle(cornerRadius: 9))
            Text("VITAMON").font(.system(size: 25, weight: .semibold, design: .rounded)).tracking(0.6)
        }.foregroundStyle(OD.text).accessibilityLabel("VITAMON")
    }
}
