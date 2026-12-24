import SwiftUI

struct ActionDetailView: View {
    @EnvironmentObject private var store: CompanionStore
    @Environment(\.dismiss) private var dismiss
    @State private var kind: ActionKind
    init(kind: ActionKind) { _kind = State(initialValue: kind) }
    var body: some View {
        Group {
            if store.activeAction != nil { ActionSessionView() }
            else {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 25) {
                            Eyebrow(text: "MAKE ROOM FOR YOURSELF", color: OD.mint)
                            HStack {
                                Image(systemName: kind.symbol).font(.system(size: 56, weight: .ultraLight)).foregroundStyle(OD.mint)
                                Spacer()
                                PetArtwork(species: store.world.selectedItem.species).frame(width: 130, height: 150)
                            }.padding(.top, 20)
                            Text(kind.title).font(.system(size: 34, weight: .semibold))
                            Text(kind.subtitle).font(.system(size: 15)).foregroundStyle(OD.muted)
                            HStack(spacing: 8) {
                                Tag(text: "\(kind.minutes) 分钟", tint: OD.mint)
                                Tag(text: "+30 成长值", tint: OD.lilac)
                                Tag(text: "独自也很好", tint: OD.peach)
                            }
                            Text("选一个舒服的节奏。iPhone 提供计时与自主记录；如需记录实时心率及正式体能训练，请在 Apple Watch 上开始运动。")
                                .font(.system(size: 13)).foregroundStyle(OD.muted).lineSpacing(5).card()
                            SectionLabel(title: "也可以，换一种方式")
                            ForEach(ActionKind.allCases.filter { $0 != kind }) { alternative in
                                Button { kind = alternative } label: {
                                    HStack {
                                        Image(systemName: alternative.symbol).frame(width: 27)
                                        Text(alternative.title)
                                        Spacer()
                                        Text("\(alternative.minutes) 分钟").foregroundStyle(OD.muted)
                                        Image(systemName: "arrow.up.right")
                                    }.font(.system(size: 13)).foregroundStyle(OD.text).padding(.vertical, 12)
                                }.buttonStyle(.plain)
                            }
                            PrimaryButton(title: "开始，给自己一点时间", symbol: "play.fill") { store.begin(kind) }
                            Text("至少五分钟可记录成长，每个 UTC 日最多三次。完成完整活动或恢复计划计有效日，伙伴蛋每周结算；超额运动不追加天数。")
                                .font(.system(size: 11)).foregroundStyle(OD.muted).lineSpacing(4)
                        }.padding(26)
                    }.background(OD.background).foregroundStyle(OD.text)
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("关闭") { dismiss() }.tint(OD.mint) } }
                }
            }
        }
    }
}

struct ActionSessionView: View {
    @EnvironmentObject private var store: CompanionStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDiscard = false
    var body: some View {
        NavigationStack {
            Group {
                if let action = store.activeAction {
                    TimelineView(.periodic(from: .now, by: 1)) { timeline in
                        let elapsed = action.elapsed(at: timeline.date)
                        ScrollView {
                            VStack(spacing: 26) {
                                Eyebrow(text: action.isPaused ? "TAKE YOUR TIME" : "THIS MOMENT IS YOURS", color: OD.mint)
                                Text(action.kind.title).font(.system(size: 29, weight: .semibold))
                                ZStack {
                                    Circle().stroke(OD.raised, lineWidth: 5)
                                    Circle().trim(from: 0, to: min(1, elapsed / Double(action.kind.minutes * 60)))
                                        .stroke(OD.mint, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                                    VStack(spacing: 6) {
                                        Image(systemName: action.kind.symbol).font(.system(size: 37, weight: .ultraLight)).foregroundStyle(OD.mint)
                                        Text(String(format: "%02d:%02d", Int(elapsed) / 60, Int(elapsed) % 60))
                                            .font(.system(size: 46, weight: .light, design: .rounded)).monospacedDigit()
                                        Text(action.isPaused ? "已暂停" : "建议 \(action.kind.minutes) 分钟")
                                            .font(.system(size: 12)).foregroundStyle(OD.muted)
                                    }
                                }.frame(width: 255, height: 255).padding(.vertical, 10)
                                Text("不追赶，不比较。\n只和自己，好好待一会儿。")
                                    .font(.system(size: 14)).foregroundStyle(OD.muted).lineSpacing(6).multilineTextAlignment(.center)
                                Button { store.togglePause() } label: {
                                    Label(action.isPaused ? "继续" : "暂停", systemImage: action.isPaused ? "play.fill" : "pause.fill")
                                        .font(.system(size: 15, weight: .medium)).foregroundStyle(OD.text)
                                        .frame(maxWidth: .infinity).frame(height: 52).background(OD.panel, in: RoundedRectangle(cornerRadius: 18))
                                }.buttonStyle(.plain)
                                PrimaryButton(title: elapsed >= 300 ? "结束并记录" : "满五分钟后可记录", symbol: "checkmark") {
                                    if store.finishAction() { dismiss() }
                                }.disabled(elapsed < 300).opacity(elapsed < 300 ? 0.45 : 1)
                                if store.settings.isDemo {
                                    Button("演示：立即完成本次行动") {
                                        if store.finishAction(demoSkip: true) { dismiss() }
                                    }.font(.system(size: 12)).foregroundStyle(OD.lilac).buttonStyle(.plain)
                                }
                                Button("结束，不保存这次行动") { confirmDiscard = true }
                                    .font(.system(size: 12)).foregroundStyle(OD.muted).buttonStyle(.plain)
                            }.padding(26)
                        }
                    }
                } else {
                    EmptyState(symbol: "checkmark.circle", title: "这一刻，已好好收下", message: "可以回到你的日常了。")
                        .onAppear { dismiss() }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity).background(OD.background).foregroundStyle(OD.text)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("收起") { dismiss() }.tint(OD.mint) } }
                .confirmationDialog("结束本次行动？计时不会保存。", isPresented: $confirmDiscard, titleVisibility: .visible) {
                    Button("结束并放弃记录", role: .destructive) { store.discardAction(); dismiss() }
                }
        }
    }
}
