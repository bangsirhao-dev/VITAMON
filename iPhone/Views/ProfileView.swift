import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var store: CompanionStore
    @EnvironmentObject private var health: HealthService
    @EnvironmentObject private var connection: ConnectivityService
    @State private var showHealth = false
    @State private var confirmReset = false
    @State private var showPrivacy = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 25) {
                Eyebrow(text: "LESS NOISE, MORE YOU", color: OD.mint)
                Text("按自己的节奏").font(.system(size: 29, weight: .semibold))
                HStack(spacing: 18) {
                    PetArtwork(species: store.selectedPet.species).frame(width: 87, height: 98)
                    VStack(alignment: .leading, spacing: 9) {
                        Text("我的 VITAMON 星球").font(.system(size: 19, weight: .medium))
                        Text("\(store.habitat.pets.count) 位伙伴 · \(store.habitat.dust) 私人星尘")
                            .font(.system(size: 11)).foregroundStyle(OD.muted)
                        Tag(text: store.settings.isDemo ? "正在体验演示" : "本地私人空间", tint: OD.lilac)
                    }
                    Spacer(minLength: 0)
                }.card(padding: 16)
                VStack(alignment: .leading, spacing: 18) {
                    SectionLabel(title: "给自己一个小目标")
                    HStack {
                        Text("每日活动目标").font(.system(size: 14))
                        Spacer()
                        Text("\(store.settings.dailyGoal) 分钟").font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(OD.mint)
                    }
                    Slider(value: Binding(get: { Double(store.settings.dailyGoal) }, set: { store.updateGoal(Int($0)) }), in: 10...90, step: 5).tint(OD.mint)
                    Text("目标用于调整建议。未达标不会扣除成长值，也不会影响收藏机会。")
                        .font(.system(size: 11)).foregroundStyle(OD.muted).lineSpacing(4)
                }.card()
                VStack(spacing: 0) {
                    if let support = AppLinks.support {
                        Link(destination: support) {
                            HStack {
                                Label("联系支持", systemImage: "questionmark.circle")
                                Spacer()
                                Image(systemName: "arrow.up.right")
                            }.font(.system(size: 14)).foregroundStyle(OD.lilac).padding(.vertical, 15)
                        }
                        Divider().overlay(OD.line)
                    }
                    settingsRow("heart", "Apple 健康", detail: store.settings.isDemo ? "演示不读取健康数据" : health.status) { showHealth = true }
                    Divider().overlay(OD.line)
                    settingsRow("applewatch", "手表与手机", detail: connection.status) { connection.publish(store.document.personalWorld) }
                    Divider().overlay(OD.line)
                    settingsRow("lock.shield", "隐私与收藏", detail: "数据用途、存储和数字收藏说明") { showPrivacy = true }
                }.card()
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("演示模式").font(.system(size: 15, weight: .medium))
                            Text("示例健康数据与独立养成存档").font(.system(size: 11)).foregroundStyle(OD.muted)
                        }
                        Spacer()
                        Toggle("演示模式", isOn: Binding(get: { store.settings.isDemo }, set: { enabled in
                            store.configure(demo: enabled)
                            if enabled { health.clearSnapshot() }
                            else if store.settings.healthRequested { Task { await health.refresh() } }
                        })).labelsHidden().tint(OD.mint).disabled(store.activeAction != nil)
                    }
                    if store.activeAction != nil { Text("请先结束当前行动，再切换模式。").font(.caption).foregroundStyle(OD.peach) }
                    Button(store.settings.isDemo ? "重新开始演示" : "清空养成与收藏记录") { confirmReset = true }
                        .font(.system(size: 12)).foregroundStyle(OD.peach).buttonStyle(.plain).disabled(store.activeAction != nil)
                }.card()
                if let error = store.storageError {
                    Text(error).font(.caption).foregroundStyle(OD.peach).lineSpacing(4).card()
                }
                VStack(spacing: 8) {
                    Text("offduty").font(.system(size: 24, weight: .bold, design: .rounded)).tracking(-1)
                    Eyebrow(text: "OWN YOUR OTHER WORLD")
                    Text("V1 · 原生开发预览").font(.system(size: 10)).foregroundStyle(OD.muted)
                }.frame(maxWidth: .infinity).padding(.vertical, 18)
            }.padding(24)
        }.scrollIndicators(.hidden)
            .sheet(isPresented: $showHealth) { HealthDetailView().preferredColorScheme(.dark) }
            .sheet(isPresented: $showPrivacy) { PrivacyView().preferredColorScheme(.dark) }
            .confirmationDialog("清空当前模式的养成与收藏记录？", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("确认清空", role: .destructive) { store.resetProgress() }
            } message: { Text("个人记录的清空会同步到已配对的设备。Apple 健康内的运动记录不会被删除。") }
    }
    private func settingsRow(_ symbol: String, _ title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.system(size: 20, weight: .light)).foregroundStyle(OD.mint).frame(width: 27)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.system(size: 14, weight: .medium)).foregroundStyle(OD.text)
                    Text(detail).font(.system(size: 10)).foregroundStyle(OD.muted).lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(OD.muted)
            }.padding(.vertical, 15).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

struct PrivacyView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Eyebrow(text: "PRIVATE BY DESIGN", color: OD.mint)
                    Text("小小世界，\n属于你自己。").font(.system(size: 30, weight: .semibold)).lineSpacing(6)
                    if let privacy = AppLinks.privacyPolicy {
                        Link(destination: privacy) {
                            Label("查看公开隐私政策", systemImage: "safari")
                                .font(.system(size: 14, weight: .medium)).foregroundStyle(OD.lilac)
                        }
                    }
                    block("健康数据", "经你授权后，iPhone 读取步数、活动分钟和最近一晚睡眠，生成建议与宠物心情，并通过 WatchConnectivity 将这三项读数发送至你的配对 Watch 健康页。系统可能缓存同步消息；表盘共享缓存只含宠物心情及外观，不含这些读数。休养映射保存在本机；健康数据不上传艺术服务、不用于广告或收藏凭证。旧训练恢复仍使用单独的训练权限。")
                    block("养成与同步", "角色实例、行动类型、时长、时间、个人计划达成日、培养主题和私人收藏进度存放在设备应用目录；通过 WatchConnectivity 与已配对设备同步。休养映射和陪伴日记仅保存在本机，不进入同步与艺术服务。演示存档独立保存，不参与双端同步。")
                    block("数字收藏", "私人伙伴与艺术收藏使用独立库存、星尘与保底。本机艺术沙盒仅保存演示账号、艺术实例、发行、融合与交换事件；不接收私人培养或健康信息。正式账号与真实交换尚未开放，无钱包和链上铸造，也不承诺升值、限量或商业版权。")
                    block("奖励规则", "至少五分钟可记录成长；每个 UTC 日前三次各 30 XP，归属行动开始时的伙伴。授权活动达到个人目标，或完成所选完整自主活动或恢复计划计一个有效日；每周按固定时区只结算最高档一枚私人蛋，周末结束后预留 48 小时补算。私人蛋档位只取决于计划持续性；艺术蛋按独立收藏互动日发行。不存在付费抽取，身体读数与超额运动不增加艺术稀有度。")
                    block("清空与撤回", "设置中可清空个人养成记录，并将清空同步到配对设备。撤回健康权限请前往系统健康设置。本应用内的清空不会删除 Apple 健康中已经保存的训练。")
                }.padding(24)
            }.background(OD.background).foregroundStyle(OD.text)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() }.tint(OD.mint) } }
        }
    }
    private func block(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 17, weight: .semibold))
            Text(text).font(.system(size: 13)).foregroundStyle(OD.muted).lineSpacing(6)
        }
    }
}
