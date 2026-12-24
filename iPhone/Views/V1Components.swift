import SwiftUI

extension PetRarity {
    var color: Color { [OD.muted, Color(hex: 0x8BD6F2), OD.lilac, OD.peach, Color(hex: 0xF5A6DC)][rank] }
}

struct V1Header: View {
    let title: String
    var subtitle = ""
    @State private var settings = false
    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 7) {
                Text(title).font(.system(size: 25, weight: .semibold)).tracking(-0.7)
                if !subtitle.isEmpty { Text(subtitle).font(.system(size: 11)).foregroundStyle(OD.muted) }
            }
            Spacer()
            Button { settings = true } label: {
                Image(systemName: "slider.horizontal.3").font(.system(size: 17)).foregroundStyle(OD.lilac)
                    .frame(width: 34, height: 34).background(GlassSurface(radius: 17))
            }.buttonStyle(.plain).accessibilityLabel("设置与隐私")
        }.sheet(isPresented: $settings) {
            NavigationStack {
                ProfileView().background(OD.background).toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("完成") { settings = false } }
                }
            }.preferredColorScheme(.dark)
        }
    }
}

struct V1PetScene: View {
    let pet: PrivatePet
    var level = 1
    var body: some View {
        ZStack {
            PetScene(item: pet.artwork, animated: true, growthLevel: level)
                .hueRotation(.degrees(pet.rarity == .ssr ? -12 : pet.rarity == .hidden ? 24 : 0))
            if level >= 5 {
                Circle().stroke(pet.rarity.color.opacity(0.5), lineWidth: 1).frame(width: 175, height: 55).rotationEffect(.degrees(-16)).offset(y: 69)
            }
            if level >= 10 { GlowStar().frame(width: 12, height: 19).offset(x: 85, y: -50) }
            if level >= 20 { Image(systemName: "crown.fill").font(.system(size: 25)).foregroundStyle(OD.peach).offset(y: -100) }
        }
    }
}

struct WellnessCard: View {
    let value: PetWellness
    var compact = false
    private func score(_ value: Double?) -> String { value.map { String(Int($0.rounded())) } ?? "—" }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("伙伴健康度 · 游戏状态", systemImage: "heart").font(.system(size: compact ? 9 : 11)).foregroundStyle(OD.muted)
                Spacer()
                Text(value.status).font(.system(size: 10)).foregroundStyle(OD.green)
                Text(value.total.map(String.init) ?? "—").font(.system(size: compact ? 14 : 20, weight: .semibold))
            }
            if let total = value.total {
                GeometryReader { geometry in
                    Capsule().fill(.white.opacity(0.08)).overlay(alignment: .leading) {
                        Capsule().fill(OD.green).frame(width: geometry.size.width * Double(total) / 100)
                    }
                }.frame(height: 5)
            }
            if !compact {
                HStack {
                    metric("figure.walk", "活力", value.activity)
                    Spacer(); metric("moon", "休养", value.rest)
                    Spacer(); metric("sparkles", "陪伴", value.companionship)
                }.padding(.top, 7)
                Text("近 7 日游戏映射 · 不是身体健康评分\n缺失维度显示 —；至少两项可用才显示总分。")
                    .font(.system(size: 9)).foregroundStyle(OD.muted).lineSpacing(3)
            }
        }
    }
    private func metric(_ symbol: String, _ name: String, _ value: Double?) -> some View {
        VStack(spacing: 7) {
            Image(systemName: symbol).font(.system(size: 20)).foregroundStyle(OD.lilac)
            Text(name).font(.system(size: 10)).foregroundStyle(OD.muted)
            Text(score(value)).font(.system(size: 17, weight: .medium))
        }.frame(maxWidth: .infinity)
    }
}

struct SpeciesSelector: View {
    @Binding var selection: Species
    var body: some View {
        HStack(spacing: 8) {
            ForEach(Species.coreSpecies) { species in
                Button { selection = species } label: {
                    VStack(spacing: 3) {
                        PetArtwork(species: species).frame(height: 48)
                        Text(species.element).font(.system(size: 9))
                    }.foregroundStyle(OD.text).frame(maxWidth: .infinity).padding(.vertical, 6)
                        .background(GlassSurface(radius: 14, highlighted: selection == species))
                }.buttonStyle(.plain).accessibilityLabel(species.name + " " + species.element)
            }
        }
    }
}

struct PetRevealView: View {
    let pet: PrivatePet
    @EnvironmentObject private var store: CompanionStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                Eyebrow(text: "A NEW LITTLE STORY", color: OD.lilac)
                V1PetScene(pet: pet).frame(height: 290)
                Tag(text: pet.rarity.rawValue + " · " + pet.rarity.title, tint: pet.rarity.color)
                Text(pet.species.v1Name).font(.system(size: 29, weight: .semibold))
                Text(pet.species.name + " · " + pet.species.element).foregroundStyle(OD.muted)
                Text(pet.origin).font(.system(size: 12)).foregroundStyle(OD.muted)
                PrimaryButton(title: "设为随身伙伴", symbol: "heart") { store.selectPet(pet); dismiss() }
                Text("私人伙伴 · 本机与配对设备保存 · 不可交换\n实例编号不表示限量；艺术稀有度不会随健康度改变。")
                    .font(.system(size: 10)).foregroundStyle(OD.muted).multilineTextAlignment(.center)
            }.padding(24).background { CosmicBackground() }.foregroundStyle(OD.text)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
}
