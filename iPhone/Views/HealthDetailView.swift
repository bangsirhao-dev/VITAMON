import SwiftUI

struct HealthDetailView: View {
    @EnvironmentObject private var store: CompanionStore
    @EnvironmentObject private var health: HealthService
    @Environment(\.dismiss) private var dismiss
    private var snapshot: HealthSnapshot { store.settings.isDemo ? .demo : health.snapshot }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Eyebrow(text: "YOUR HEALTH, YOUR SPACE", color: OD.mint)
                    Text("听听身体的声音").font(.system(size: 29, weight: .semibold))
                    Tag(text: store.settings.isDemo ? "示例数据，不是你的健康记录" : "仅保留在设备与 Apple 健康中", tint: OD.lilac)
                    InsightStrip(health: snapshot, energy: store.settings.energy, isDemo: store.settings.isDemo)
                    healthRow("figure.walk", title: "今天的脚步", value: snapshot.steps.map { "\(Int($0).formatted()) 步" } ?? "暂无可读数据", tint: OD.mint)
                    healthRow("flame", title: "今天的活动", value: snapshot.exerciseMinutes.map { "\(Int($0)) 分钟" } ?? "暂无可读数据", tint: OD.peach)
                    healthRow("moon.stars", title: "最近一晚的睡眠", value: snapshot.sleepHours.map { String(format: "%.1f 小时", $0) } ?? "暂无可读数据", tint: OD.lilac)
                    if !store.settings.isDemo {
                        PrimaryButton(title: health.isLoading ? "正在读取…" : (store.settings.healthRequested ? "重新授权与刷新" : "连接 Apple 健康"), symbol: "heart.fill") {
                            Task { if await health.authorize() { store.markHealthRequested() } }
                        }.disabled(health.isLoading)
                        Text(health.status).font(.system(size: 12)).foregroundStyle(OD.muted)
                        if let error = health.errorMessage { Text(error).font(.caption).foregroundStyle(OD.peach) }
                    }
                    VStack(alignment: .leading, spacing: 13) {
                        Text("你始终拥有选择权").font(.system(size: 17, weight: .semibold))
                        Text("没有授权或没有记录时，我们不会用零代替缺失数据，也不会推断你的身体状态。建议会回到通用行动与自主感受。")
                        Text("趋势对比近 7 日内至少 3 个可读日的均值；不足时显示「—」。Activity 为今天截至目前的活动分钟，不等同于完整一天。睡眠按 18:00 为边界归组，重叠记录只计一次。")
                        Text("Readiness 在个人模式显示你的自主精力感受，不是生理评分或医学判断。演示的 76% 仅为界面示例。")
                        Text("这些信息用于日常习惯建议，不能替代医疗判断。你可以在系统「健康 → 个人头像 → App → VITAMON」调整访问权限。")
                    }.font(.system(size: 12)).foregroundStyle(OD.muted).lineSpacing(5).card()
                }.padding(24)
            }.background(OD.background).foregroundStyle(OD.text)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() }.tint(OD.mint) } }
                .navigationTitle("健康空间")
        }
    }
    private func healthRow(_ symbol: String, title: String, value: String, tint: Color) -> some View {
        HStack(spacing: 16) {
            Image(systemName: symbol).font(.system(size: 25, weight: .light)).foregroundStyle(tint).frame(width: 35)
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.system(size: 12)).foregroundStyle(OD.muted)
                Text(value).font(.system(size: 24, weight: .medium, design: .rounded))
            }
            Spacer()
        }.card()
    }
}
