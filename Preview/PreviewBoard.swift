import SwiftUI

struct DevicePhone<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("10:09").font(.system(size: 12, weight: .semibold))
                Spacer()
                Capsule().fill(.black).frame(width: 100, height: 23)
                Spacer()
                Image(systemName: "wifi").font(.system(size: 10))
                Image(systemName: "battery.100percent").font(.system(size: 15))
            }.foregroundStyle(.white).padding(.horizontal, 23).frame(height: 42)
            content()
            Capsule().fill(.white.opacity(0.8)).frame(width: 125, height: 4).padding(.top, 6).padding(.bottom, 9)
        }.frame(width: 365, height: 798).background(OD.background)
            .clipShape(RoundedRectangle(cornerRadius: 45))
            .overlay(RoundedRectangle(cornerRadius: 45).stroke(LinearGradient(colors: [Color(hex: 0xC5B2D9), Color(hex: 0x514459), Color(hex: 0xA07ACB)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 5))
            .padding(4)
    }
}

struct DeviceWatch<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        content().frame(width: 210, height: 300).padding(.horizontal, 9).padding(.vertical, 18).background(.black)
            .clipShape(RoundedRectangle(cornerRadius: 48))
            .overlay(RoundedRectangle(cornerRadius: 48).stroke(LinearGradient(colors: [Color(hex: 0xE5D9EE), Color(hex: 0x4A4350), Color(hex: 0xA89BB9)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 7))
            .background(alignment: .trailing) { Capsule().fill(Color(hex: 0xA99CB7)).frame(width: 12, height: 39).offset(x: 6, y: -62) }
            .padding(8)
    }
}

struct WatchWorkoutPreview: View {
    var body: some View {
        VStack(spacing: 12) {
            WatchWorkoutVisual(item: Collectible.catalog[0], heartRate: 128, progress: 0.68, isDemo: true)
            Tag(text: "记录后可获得成长奖励", tint: OD.lilac)
        }.padding(8).background(.black)
    }
}

struct PreviewBoard: View {
    var body: some View {
        HStack(alignment: .top, spacing: 25) {
            VStack(alignment: .leading, spacing: 23) {
                HStack(spacing: 12) {
                    GlowStar().frame(width: 47, height: 59)
                    Text("VITAMON").font(.system(size: 49, weight: .semibold)).italic().tracking(-1)
                }.padding(.top, 6)
                Text("HEALTH.\nHATCH.\nGROW.")
                    .font(.system(size: 25, weight: .semibold)).lineSpacing(3)
                Text("听懂身体的节奏，\n养大一个小小的世界。")
                    .font(.system(size: 15)).foregroundStyle(OD.muted).lineSpacing(6)
                feature("heart", "Health-Guided Next Move", "Reset / Move / Push\n根据日常记录与自主感受选择下一步。")
                feature("cat", "Companion Growth", "习惯带来能量，\n孵化、成长与长期陪伴。")
                feature("rectangle.on.rectangle", "Collect & Own", "5 位核心伙伴 · 25 款稀有度版本\n独立收藏档案，健康数据保持私密。")
                PetScene(item: Collectible(species: .ori, edition: .original)).frame(width: 290, height: 300).padding(.top, -10)
                Text("SWIFTUI NATIVE · DEMO DATA").font(.system(size: 9, weight: .medium)).tracking(1.7).foregroundStyle(OD.muted)
            }.frame(width: 300, alignment: .leading)
            VStack(alignment: .leading, spacing: 17) {
                HStack(spacing: 28) {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "applewatch").font(.system(size: 30, weight: .light)).foregroundStyle(OD.lilac)
                        Text("Apple Watch\nCompanion").font(.system(size: 21, weight: .semibold))
                        Text("抬腕看心情，轻点回应，\n随身陪伴。").font(.system(size: 12)).foregroundStyle(OD.muted).lineSpacing(4)
                    }.frame(width: 180, alignment: .leading)
                    DeviceWatch { WatchCompanionPage() }.scaleEffect(0.75).frame(width: 183, height: 264)
                    DeviceWatch { WatchHealthPage() }.scaleEffect(0.75).frame(width: 183, height: 264)
                    DeviceWatch { WatchCompanionPage(previewMood: .energetic) }.scaleEffect(0.75).frame(width: 183, height: 264)
                    Spacer(minLength: 0)
                }.padding(.leading, 30).padding(.bottom, 7)
                HStack(alignment: .top, spacing: 10) {
                    DevicePhone { PhoneRootView() }.scaleEffect(0.76).frame(width: 283.5, height: 612.6)
                    DevicePhone { PhoneRootView(initialTab: .companion) }.scaleEffect(0.76).frame(width: 283.5, height: 612.6)
                    DevicePhone { PhoneRootView(initialTab: .collection) }.scaleEffect(0.76).frame(width: 283.5, height: 612.6)
                    DevicePhone { PhoneRootView(initialTab: .eggs) }.scaleEffect(0.76).frame(width: 283.5, height: 612.6)
                    DevicePhone { PhoneRootView(initialTab: .fusion) }.scaleEffect(0.76).frame(width: 283.5, height: 612.6)
                }
                HStack {
                    Text("NEXT MOVE"); Spacer(); Text("COMPANION"); Spacer(); Text("COLLECTION"); Spacer(); Text("HATCHING ROOM"); Spacer(); Text("FUSION LAB")
                }.font(.system(size: 9, weight: .medium)).tracking(1.1).foregroundStyle(OD.muted).padding(.horizontal, 55)
            }
        }.foregroundStyle(OD.text).padding(36).frame(width: 1880, height: 1020, alignment: .topLeading).background { CosmicBackground() }
    }
    private func feature(_ symbol: String, _ title: String, _ description: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(.system(size: 24, weight: .light)).foregroundStyle(OD.lilac)
                .frame(width: 47, height: 47).background(GlassSurface(radius: 24, highlighted: true))
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(description).font(.system(size: 11)).foregroundStyle(OD.muted).lineSpacing(4)
            }
        }
    }
}
