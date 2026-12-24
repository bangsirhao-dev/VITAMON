import SwiftUI

struct WatchRootView: View {
    @EnvironmentObject private var store: CompanionStore
    @EnvironmentObject private var connection: ConnectivityService
    @EnvironmentObject private var workout: WorkoutManager
    @Environment(\.scenePhase) private var phase
    @State private var page = 0
    @State private var showSession = false
    @State private var replay = 0
    @State private var navigationID = UUID()
    var body: some View {
        NavigationStack {
            Group {
                if store.settings.hasOnboarded { pages }
                else {
                    ScrollView {
                        VStack(spacing: 11) {
                            MoodPetArtwork(species: .ori, mood: .happy).frame(height: 112)
                            Text("VITAMON").font(.system(size: 22, weight: .semibold)).italic()
                            Text("把你的日常，变成它的心情。")
                                .font(.system(size: 10)).foregroundStyle(OD.muted).multilineTextAlignment(.center)
                            Button("连接 iPhone") { store.configure(demo: false); connection.requestPhonePet() }.tint(OD.purple)
                            Button("体验心情") { store.configure(demo: true) }.font(.system(size: 12)).tint(OD.lilac)
                        }.padding(.horizontal, 8)
                    }
                }
            }.background(.black).foregroundStyle(OD.text)
        }
        .id(navigationID)
        .onChange(of: phase) { _, value in
            if value == .active && !store.settings.isDemo { connection.requestPhonePet() }
        }
        .onOpenURL { url in
            if ["offduty", "vitamon"].contains(url.scheme ?? ""), url.host == "companion" {
                // Also dismiss destination-based links such as mood previews or face help.
                navigationID = UUID(); page = 0; replay += 1
            }
        }
        .sheet(isPresented: $showSession) { WatchSessionView() }
        .overlay(alignment: .bottom) {
            if workout.isActive || store.activeAction != nil {
                Button("回到进行中的记录") { showSession = true }.font(.system(size: 10)).tint(OD.purple)
            }
        }
        .alert("运动提示", isPresented: Binding(get: { workout.errorMessage != nil }, set: { if !$0 { workout.errorMessage = nil } })) {
            Button("知道了") { workout.errorMessage = nil }
        } message: { Text(workout.errorMessage ?? "") }
    }
    private var pages: some View {
        let tabs = TabView(selection: $page) {
            WatchCompanionPage(replay: replay).tag(0)
            WatchHealthPage().tag(1)
            WatchStatusPage().tag(2)
        }
        #if os(watchOS)
        return tabs.tabViewStyle(.verticalPage)
        #else
        return tabs
        #endif
    }
}

struct WatchCompanionPage: View {
    @EnvironmentObject private var store: CompanionStore
    @EnvironmentObject private var connection: ConnectivityService
    @Environment(\.isLuminanceReduced) private var dimmed
    var replay = 0
    var previewMood: PetMood? = nil
    @State private var tapped = 0
    @State private var demoDate = Date()
    private var projection: PhonePetSnapshot {
        if store.settings.isDemo || previewMood != nil { return .demo(pet: store.selectedPet, mood: previewMood ?? .happy, at: demoDate, level: store.selectedPet.level(in: store.world.rewardedEvents)) }
        return (connection.phonePet ?? .waiting(species: store.selectedPet.species, rarity: store.selectedPet.rarity)).effective()
    }
    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 4) {
                HStack {
                    Text("VITAMON").font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Text(projection.isDemo ? "DEMO" : "来自 iPhone").font(.system(size: 7)).foregroundStyle(OD.muted)
                }
                Button { tapped += 1 } label: {
                    LivingMoodPet(species: projection.species, mood: projection.mood, replay: replay + tapped, rarity: projection.rarity, stage: projection.growthStage ?? .baby)
                        .frame(height: max(90, min(150, geometry.size.height * 0.61)))
                        .shadow(color: dimmed ? .clear : OD.purple.opacity(0.4), radius: 9)
                }.buttonStyle(.plain).accessibilityLabel("\(projection.mood.title)，轻点播放两秒回应")
                Text(projection.mood.title).font(.system(size: 22, weight: .semibold)).foregroundStyle(dimmed ? OD.muted : OD.lilac)
                Text(projection.mood.message).font(.system(size: 9)).foregroundStyle(OD.muted)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                Text(projection.isDemo ? "演示心情 · 轻点它打个招呼" : "轻点回应 · 下滑看健康数据")
                    .font(.system(size: 7)).foregroundStyle(OD.muted.opacity(0.7)).padding(.top, 3)
            }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, 8)
        }.background(.black)
            .task(id: projection) { PetComplicationStore.save(projection) }
    }
}

struct WatchHealthPage: View {
    @EnvironmentObject private var store: CompanionStore
    @EnvironmentObject private var connection: ConnectivityService
    private var summary: PhoneHealthSummary {
        store.settings.isDemo ? .demo : connection.phoneHealth ?? .make(.empty)
    }
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("健康数据").font(.system(size: 20, weight: .semibold))
                        Spacer()
                        Text(summary.isDemo ? "DEMO" : "iPhone").font(.system(size: 8)).foregroundStyle(OD.muted)
                    }
                    row("figure.walk", "今日步数", summary.steps.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "—", "步", OD.lilac)
                    row("flame.fill", "活动时间", summary.exerciseMinutes.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "—", "分钟", OD.peach)
                    row("moon.fill", "最近一晚睡眠", summary.sleepHours.map { String(format: "%.1f", $0) } ?? "—", "小时", OD.green)
                    if summary.isDemo {
                        Text("示例数据 · 不是你的健康记录").font(.system(size: 9)).foregroundStyle(OD.peach)
                    } else {
                        Text("来源：Apple 健康 · iPhone").font(.system(size: 9)).foregroundStyle(OD.muted)
                        if let date = summary.fetchedAt {
                            Text("读取于 \(date.formatted(date: .abbreviated, time: .shortened))").font(.system(size: 8)).foregroundStyle(OD.muted)
                            if summary.isStale(at: context.date) { Text("上次同步的历史数据，请刷新手机。").font(.system(size: 9)).foregroundStyle(OD.peach) }
                        }
                        if !summary.hasReadings { Text("请在 iPhone 打开 VITAMON 并连接健康。未授权或没有记录时显示 —。").font(.system(size: 9)).foregroundStyle(OD.muted) }
                        Button("请求手机刷新") { connection.requestPhonePet() }.font(.system(size: 11)).tint(OD.purple)
                    }
                }.padding(.horizontal, 8).padding(.vertical, 5)
            }.scrollIndicators(.hidden).background(.black)
        }.onAppear { if !store.settings.isDemo { connection.requestPhonePet() } }
    }
    private func row(_ symbol: String, _ title: String, _ value: String, _ unit: String, _ color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 14)).foregroundStyle(color).frame(width: 16)
            Text(title).font(.system(size: 9)).foregroundStyle(OD.muted).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.system(size: 20, weight: .semibold, design: .rounded)).monospacedDigit()
                Text(unit).font(.system(size: 9)).foregroundStyle(OD.muted)
            }
        }.padding(.horizontal, 10).padding(.vertical, 7).background(GlassSurface(radius: 15))
            .accessibilityElement(children: .combine)
    }
}

struct WatchMoodDetailPage: View {
    @EnvironmentObject private var store: CompanionStore
    @EnvironmentObject private var connection: ConnectivityService
    private var projection: PhonePetSnapshot {
        store.settings.isDemo ? .demo(pet: store.selectedPet) : (connection.phonePet ?? .waiting()).effective()
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("它的心情").font(.system(size: 20, weight: .semibold))
                Label(projection.mood.title, systemImage: projection.mood.symbol).font(.system(size: 14)).foregroundStyle(OD.lilac)
                Text(projection.reason.explanation).font(.system(size: 11)).foregroundStyle(OD.muted).lineSpacing(3)
                if let date = projection.healthUpdatedAt {
                    Text(projection.isDemo ? "独立示例数据" : "iPhone 更新于 \(date.formatted(date: .abbreviated, time: .shortened))")
                        .font(.system(size: 9)).foregroundStyle(OD.muted)
                }
                Text("心情是游戏映射，不是身体评分。\n没有新记录时不会推断你健康或疲惫。")
                    .font(.system(size: 9)).foregroundStyle(OD.muted).lineSpacing(3)
                if !store.settings.isDemo {
                    Button("请求 iPhone 更新") { connection.requestPhonePet() }.font(.system(size: 11)).tint(OD.purple)
                }
                NavigationLink("添加到表盘右下角") { WatchFaceHelpView() }.font(.system(size: 11)).tint(OD.purple)
                if store.settings.isDemo {
                    ForEach([PetMood.happy, .sleepy, .energetic, .calm], id: \.self) { mood in
                        NavigationLink(mood.title) { WatchCompanionPage(previewMood: mood) }.font(.system(size: 11))
                    }
                }
            }.padding(.horizontal, 10).padding(.vertical, 8)
        }.scrollIndicators(.hidden).background(.black)
    }
}

struct WatchFaceHelpView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                Text("让它住进表盘").font(.system(size: 19, weight: .semibold))
                Text("1. 长按当前表盘，选择编辑。\n2. 选择支持角落复杂功能的表盘，例如 Infograph。\n3. 点右下角位置，选择 VITAMON 宠物。")
                    .font(.system(size: 11)).lineSpacing(5)
                Text("部分表盘提供圆形位置；可选择 VITAMON 宠物圆形款。位置由你与当前表盘决定。")
                    .font(.system(size: 10)).foregroundStyle(OD.muted)
                Text("表盘显示静态心情；点开宠物，在应用中播放 2 秒回应。保持宠物页在前台时，亮屏恢复可再次播放。系统不保证表盘每次亮屏播放动画，也不能在密码锁定界面覆盖宠物。")
                    .font(.system(size: 10)).foregroundStyle(OD.muted).lineSpacing(4)
            }.padding(.horizontal, 10).padding(.vertical, 8)
        }.background(.black)
    }
}

struct WatchStatusPage: View {
    @EnvironmentObject private var store: CompanionStore
    @EnvironmentObject private var connection: ConnectivityService
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("随身伙伴").font(.system(size: 21, weight: .semibold))
                Text(connection.status).font(.system(size: 10)).foregroundStyle(OD.muted)
                Text("iPhone 读取你已授权的健康记录，同步宠物心情及步数、活动、睡眠到这只手表。\n活动、孵化与融合在 iPhone 上进行。")
                    .font(.system(size: 10)).foregroundStyle(OD.muted).lineSpacing(4)
                if !store.settings.isDemo {
                    Button("请求手机更新心情") { connection.requestPhonePet() }.font(.system(size: 11))
                }
                NavigationLink("表盘设置与动画说明") { WatchFaceHelpView() }.font(.system(size: 11))
                NavigationLink("心情来源与演示") { WatchMoodDetailPage() }.font(.system(size: 11))
                Toggle("演示模式", isOn: Binding(get: { store.settings.isDemo }, set: { store.configure(demo: $0) }))
                    .font(.system(size: 11)).tint(OD.purple).disabled(store.activeAction != nil)
                Text("演示不读取个人健康数据。过期一天的个人摘要会显示等待状态。")
                    .font(.system(size: 9)).foregroundStyle(OD.muted).lineSpacing(3)
                if let error = store.storageError { Text(error).font(.system(size: 9)).foregroundStyle(OD.peach) }
            }.padding(.horizontal, 10).padding(.vertical, 8)
        }.scrollIndicators(.hidden).background(.black)
    }
}

func watchButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        HStack { Text(title); Spacer(); Image(systemName: symbol) }
            .font(.system(size: 12, weight: .semibold)).foregroundStyle(OD.text)
            .padding(12).background(LinearGradient(colors: [OD.purple, Color(hex: 0x653395)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 15))
    }.buttonStyle(.plain)
}
