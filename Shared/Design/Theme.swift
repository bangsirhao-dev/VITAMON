import SwiftUI

enum OD {
    static let background = Color(hex: 0x0E0B17)
    static let panel = Color(hex: 0x211B2F)
    static let raised = Color(hex: 0x32263F)
    static let line = Color(hex: 0xCDA7FF).opacity(0.17)
    static let text = Color(hex: 0xFAF5FF)
    static let muted = Color(hex: 0xADA1BC)
    static let mint = Color(hex: 0xBC85FF)
    static let lilac = Color(hex: 0xD8B6FF)
    static let peach = Color(hex: 0xF1C994)
    static let purple = Color(hex: 0xA461F5)
    static let green = Color(hex: 0x99DFA6)
    static func tint(_ species: Species) -> Color {
        switch species {
        case .nimo: return lilac
        case .velo: return Color(hex: 0xB599FF)
        case .mori: return Color(hex: 0xE3A4E8)
        case .nimbus: return Color(hex: 0xC6B1E9)
        case .thunder: return Color(hex: 0xFFD066)
        case .blaze: return Color(hex: 0xFF9771)
        case .ori: return lilac
        case .sprout: return green
        case .aqua: return Color(hex: 0x87D7FF)
        }
    }
    static func rarity(_ rarity: ArtRarity) -> Color {
        switch rarity {
        case .legendary: return Color(hex: 0xECCE83)
        case .epic: return Color(hex: 0xBE95F1)
        case .rare: return Color(hex: 0x8BD6F2)
        case .uncommon: return green
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255,
                  blue: Double(hex & 255) / 255, opacity: 1)
    }
}

struct CosmicBackground: View {
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                OD.background
                RadialGradient(colors: [OD.purple.opacity(0.15), .clear], center: .init(x: 0.9, y: 0.15), startRadius: 0, endRadius: geometry.size.width * 0.95)
                RadialGradient(colors: [Color(hex: 0x7450B9).opacity(0.1), .clear], center: .init(x: 0.08, y: 0.74), startRadius: 0, endRadius: geometry.size.width * 0.9)
                ForEach(0..<18, id: \.self) { index in
                    Circle().fill(OD.lilac.opacity(index % 3 == 0 ? 0.35 : 0.14))
                        .frame(width: index % 4 == 0 ? 2 : 1, height: index % 4 == 0 ? 2 : 1)
                        .position(x: geometry.size.width * CGFloat((index * 37 + 13) % 100) / 100,
                                  y: geometry.size.height * CGFloat((index * 61 + 7) % 100) / 100)
                }
            }
        }.ignoresSafeArea().accessibilityHidden(true)
    }
}

struct GlassSurface: View {
    var radius: CGFloat = 22
    var highlighted = false
    var body: some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(LinearGradient(colors: [Color.white.opacity(highlighted ? 0.19 : 0.075), OD.panel.opacity(0.9), OD.panel.opacity(0.68)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(
                LinearGradient(colors: [OD.lilac.opacity(highlighted ? 0.95 : 0.35), OD.line, OD.purple.opacity(highlighted ? 0.8 : 0.22)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: highlighted ? 1.3 : 0.8))
            .shadow(color: OD.purple.opacity(highlighted ? 0.3 : 0.05), radius: highlighted ? 12 : 3)
    }
}

struct CompanionGlyph: View {
    var body: some View {
        GeometryReader { geometry in
            let w = geometry.size.width, h = geometry.size.height
            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: w * 0.2, y: h * 0.36))
                    path.addQuadCurve(to: CGPoint(x: w * 0.16, y: h * 0.08), control: CGPoint(x: w * 0.1, y: h * 0.12))
                    path.addQuadCurve(to: CGPoint(x: w * 0.4, y: h * 0.23), control: CGPoint(x: w * 0.2, y: h * 0.02))
                    path.addQuadCurve(to: CGPoint(x: w * 0.6, y: h * 0.23), control: CGPoint(x: w * 0.5, y: h * 0.19))
                    path.addQuadCurve(to: CGPoint(x: w * 0.84, y: h * 0.08), control: CGPoint(x: w * 0.8, y: h * 0.02))
                    path.addQuadCurve(to: CGPoint(x: w * 0.8, y: h * 0.36), control: CGPoint(x: w * 0.9, y: h * 0.12))
                    path.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.92), control1: CGPoint(x: w * 1.08, y: h * 0.78), control2: CGPoint(x: w * 0.78, y: h * 0.94))
                    path.addCurve(to: CGPoint(x: w * 0.2, y: h * 0.36), control1: CGPoint(x: w * 0.22, y: h * 0.94), control2: CGPoint(x: -w * 0.08, y: h * 0.78))
                }.stroke(style: StrokeStyle(lineWidth: max(1.3, w * 0.065), lineCap: .round, lineJoin: .round))
                Circle().frame(width: w * 0.08).position(x: w * 0.35, y: h * 0.57)
                Circle().frame(width: w * 0.08).position(x: w * 0.65, y: h * 0.57)
                Circle().frame(width: w * 0.05).position(x: w * 0.5, y: h * 0.71)
            }
        }.aspectRatio(1, contentMode: .fit)
    }
}

extension View {
    func card(padding: CGFloat = 20) -> some View { self.padding(padding).background(GlassSurface()) }
    func phoneNavigationStyle() -> some View {
        #if os(iOS)
        return self.toolbar(.hidden, for: .navigationBar)
        #else
        return self
        #endif
    }
}

struct PrimaryButton: View {
    let title: String
    var symbol: String = "arrow.up.right"
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack {
                Text(title).font(.system(size: 15, weight: .semibold))
                Spacer()
                Image(systemName: symbol).font(.system(size: 14, weight: .semibold))
            }.foregroundStyle(.white).padding(.horizontal, 20).frame(minHeight: 52)
                .background(LinearGradient(colors: [Color(hex: 0xBC86F3), Color(hex: 0x7C3AC3)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 17))
                .overlay(RoundedRectangle(cornerRadius: 17).stroke(OD.lilac.opacity(0.8)))
                .shadow(color: OD.purple.opacity(0.35), radius: 9, y: 3)
        }.buttonStyle(.plain)
    }
}

struct NeonProgressBar: View {
    let progress: Double
    var height: CGFloat = 8
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.1))
                Capsule().fill(LinearGradient(colors: [Color(hex: 0x9860ED), OD.lilac, Color(hex: 0xF3DFFF)], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(0, geometry.size.width * min(1, max(0, progress))))
                    .shadow(color: OD.purple.opacity(0.6), radius: 4)
            }
        }.frame(height: height)
    }
}

struct Eyebrow: View {
    let text: String
    var color: Color = OD.muted
    var body: some View {
        Text(text).font(.system(size: 9, weight: .medium)).tracking(1.3).foregroundStyle(color)
    }
}

struct SectionLabel: View {
    let title: String
    var caption: String = ""
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.system(size: 19, weight: .semibold))
            Spacer()
            Text(caption).font(.system(size: 10)).foregroundStyle(OD.muted)
        }.foregroundStyle(OD.text)
    }
}

struct Tag: View {
    let text: String
    var tint: Color = OD.mint
    var body: some View {
        Text(text).font(.system(size: 9, weight: .semibold)).foregroundStyle(tint)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(tint.opacity(0.15), in: Capsule())
            .overlay(Capsule().stroke(tint.opacity(0.2), lineWidth: 0.5))
    }
}

struct ModeSelector: View {
    let selected: GuidanceMode
    var compact = false
    var onSelect: (GuidanceMode) -> Void
    var body: some View {
        HStack(spacing: compact ? 6 : 9) {
            ForEach(GuidanceMode.allCases) { mode in
                Button { onSelect(mode) } label: {
                    VStack(spacing: compact ? 5 : 9) {
                        Image(systemName: mode.symbol).font(.system(size: compact ? 18 : 25, weight: .medium))
                        Text(mode.rawValue).font(.system(size: compact ? 10 : 14, weight: .semibold))
                        if !compact { Text(mode.caption).font(.system(size: 9)).foregroundStyle(OD.text.opacity(0.7)) }
                    }.foregroundStyle(selected == mode ? OD.text : OD.lilac.opacity(0.85))
                        .frame(maxWidth: .infinity).frame(minHeight: compact ? 55 : 108)
                        .background {
                            if selected == mode {
                                LinearGradient(colors: [OD.purple.opacity(0.7), Color(hex: 0x4C256F)], startPoint: .topLeading, endPoint: .bottomTrailing).clipShape(RoundedRectangle(cornerRadius: 17))
                            }
                            GlassSurface(radius: compact ? 14 : 17, highlighted: selected == mode)
                        }.contentShape(RoundedRectangle(cornerRadius: 17))
                }.buttonStyle(.plain).accessibilityAddTraits(selected == mode ? [.isSelected] : [])
            }
        }
    }
}

struct InsightStrip: View {
    let health: HealthSnapshot
    let energy: Energy
    let isDemo: Bool
    var body: some View {
        HStack(spacing: 1) {
            insight("chart.bar.fill", "Activity", value: trend(health.activityTrend), tint: OD.lilac)
            insight("moon.fill", "Sleep", value: trend(health.sleepTrend), tint: OD.lilac)
            insight("bolt.fill", "Readiness", value: isDemo ? "76%" : energy.title, tint: OD.peach)
        }.padding(3).background(GlassSurface(radius: 17))
            .accessibilityLabel(isDemo ? "示例趋势与状态" : "活动、睡眠与主观精力，趋势需至少三个可读历史日")
    }
    private func trend(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%@ %.0f%%", value >= 0 ? "↑" : "↓", abs(value))
    }
    private func insight(_ symbol: String, _ name: String, value: String, tint: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 18)).foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 5) {
                Text(name).font(.system(size: 9, weight: .medium)).foregroundStyle(OD.text)
                Text(value).font(.system(size: 11, weight: .semibold)).foregroundStyle(name == "Readiness" ? OD.green : OD.lilac)
            }
        }.frame(maxWidth: .infinity).padding(.vertical, 13)
    }
}

struct CapsuleArtwork: View {
    var opened = false
    var body: some View { CrystalEgg().frame(width: 90, height: 115).frame(width: 120, height: 130).accessibilityHidden(true) }
}

struct EmptyState: View {
    let symbol: String
    let title: String
    let message: String
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 30, weight: .light)).foregroundStyle(OD.lilac)
            Text(title).font(.headline).foregroundStyle(OD.text)
            Text(message).font(.subheadline).foregroundStyle(OD.muted).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity).padding(.vertical, 28)
    }
}
