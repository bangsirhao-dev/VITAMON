import SwiftUI
import ImageIO
#if os(macOS)
import AppKit
#endif

struct PetArtwork: View {
    var species: Species = .ori
    var edition: ArtEdition = .original
    var animated = false
    var growthLevel = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var floating = false
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Group {
                    if species.isCore { MoodPetArtwork(species: species, mood: .calm, stage: .at(level: growthLevel)) }
                    else { image.resizable().interpolation(.high).scaledToFit() }
                }
                    .hueRotation(.degrees(edition == .moonlight ? 17 : edition == .aurora ? -26 : 0))
                    .saturation(edition == .moonlight ? 0.75 : 1)
                    .shadow(color: OD.tint(species).opacity(0.25), radius: 9)
                    .offset(y: animated && !reduceMotion && floating ? -5 : 0)
                if growthLevel >= 3 {
                    StarShape().fill(OD.lilac).frame(width: 8, height: 13).position(x: geometry.size.width * 0.13, y: geometry.size.height * 0.38)
                    StarShape().fill(OD.peach).frame(width: 5, height: 8).position(x: geometry.size.width * 0.88, y: geometry.size.height * 0.2)
                }
            }
        }.accessibilityLabel("\(species.name)，\(species.title)，\(edition.name)")
            .task {
                guard animated && !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) { floating = true }
            }
    }
    private var image: Image { AppArtwork.image(named: species.assetName) }
}

enum AppArtwork {
    #if os(macOS)
    private static let cache: [String: NSImage] = {
        let names = ["pet-lunara", "pet-nocti", "pet-florin", "pet-nimbus", "incubation-chamber", "vitamon-icon-master"]
        var images: [String: NSImage] = [:]
        for name in names {
            let bundled = Bundle.main.url(forResource: name, withExtension: "png")
            let local = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("Shared/Resources/Characters/\(name).png")
            let brand = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Shared/Resources/Brand/\(name).png")
            if let image = NSImage(contentsOf: bundled ?? (FileManager.default.fileExists(atPath: local.path) ? local : brand)) { images[name] = image }
        }
        return images
    }()
    #else
    private static let nativeImages: [String: CGImage] = {
        var result: [String: CGImage] = [:]
        for name in ["pet-lunara", "pet-nocti", "pet-florin", "pet-nimbus", "incubation-chamber", "vitamon-icon-master"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
                  let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
            result[name] = image
        }
        return result
    }()
    #endif
    static func image(named name: String) -> Image {
        #if os(macOS)
        if let native = cache[name] { return Image(nsImage: native) }
        return Image(systemName: "sparkles")
        #else
        if let image = nativeImages[name] { return Image(decorative: image, scale: 1) }
        return Image(systemName: "sparkles")
        #endif
    }
}

struct StarShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: 0))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.midY), control: CGPoint(x: rect.midX, y: rect.midY))
            path.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.midY))
            path.addQuadCurve(to: CGPoint(x: 0, y: rect.midY), control: CGPoint(x: rect.midX, y: rect.midY))
            path.addQuadCurve(to: CGPoint(x: rect.midX, y: 0), control: CGPoint(x: rect.midX, y: rect.midY))
        }
    }
}

struct GlowStar: View {
    var body: some View {
        StarShape().fill(LinearGradient(colors: [.white, OD.lilac, OD.purple], startPoint: .topLeading, endPoint: .bottomTrailing))
            .shadow(color: OD.purple, radius: 9)
    }
}

struct Pedestal: View {
    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack {
                Ellipse().fill(OD.purple.opacity(0.5)).frame(width: width * 0.93, height: 20).blur(radius: 14).offset(y: 22)
                RoundedRectangle(cornerRadius: 9).fill(LinearGradient(colors: [Color(hex: 0x4E3470), Color(hex: 0xAC80D7), Color(hex: 0x342041), Color(hex: 0x9274A6)], startPoint: .leading, endPoint: .trailing)).frame(height: 35).offset(y: 5)
                Ellipse().fill(LinearGradient(colors: [Color(hex: 0xC6A1F5), Color(hex: 0x4D2D71)], startPoint: .top, endPoint: .bottom)).frame(height: 31).offset(y: -12)
                Ellipse().stroke(OD.lilac.opacity(0.85), lineWidth: 2).frame(width: width * 0.95, height: 26).offset(y: -13).shadow(color: OD.purple, radius: 6)
                Ellipse().stroke(OD.purple, lineWidth: 1).frame(width: width * 0.79, height: 19).offset(y: -13)
                GlowStar().frame(width: 13, height: 20).offset(y: 9)
            }
        }.frame(height: 55).accessibilityHidden(true)
    }
}

struct PetScene: View {
    let item: Collectible
    var animated = false
    var growthLevel = 1
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottom) {
                RadialGradient(colors: [OD.purple.opacity(0.22), .clear], center: .center, startRadius: 5, endRadius: geometry.size.width * 0.55)
                Ellipse().stroke(OD.purple.opacity(0.45), lineWidth: 1).frame(width: geometry.size.width * 0.8, height: 66).rotationEffect(.degrees(-12)).offset(y: -38)
                Pedestal().frame(width: geometry.size.width * 0.76).padding(.bottom, 9)
                PetArtwork(species: item.species, edition: item.edition, animated: animated, growthLevel: growthLevel)
                    .frame(width: geometry.size.width * 0.87, height: geometry.size.height * 0.86).padding(.bottom, 40)
                GlowStar().frame(width: 9, height: 15).position(x: geometry.size.width * 0.1, y: geometry.size.height * 0.27)
                GlowStar().frame(width: 6, height: 10).position(x: geometry.size.width * 0.87, y: geometry.size.height * 0.16)
            }
        }
    }
}

struct EggShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: 0))
            path.addCurve(to: CGPoint(x: rect.midX, y: rect.maxY), control1: CGPoint(x: rect.width * 0.94, y: rect.height * 0.03), control2: CGPoint(x: rect.width * 1.3, y: rect.height * 0.99))
            path.addCurve(to: CGPoint(x: rect.midX, y: 0), control1: CGPoint(x: -rect.width * 0.3, y: rect.height * 0.99), control2: CGPoint(x: rect.width * 0.06, y: rect.height * 0.03))
        }
    }
}

struct CrystalEgg: View {
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                EggShape().fill(RadialGradient(colors: [Color(hex: 0xFFF1E7), Color(hex: 0xDFC0E9), Color(hex: 0x9F6DD5), Color(hex: 0x462761)], center: .topLeading, startRadius: 3, endRadius: geometry.size.height))
                EggShape().stroke(LinearGradient(colors: [.white.opacity(0.9), OD.lilac.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                Path { path in
                    let w = geometry.size.width, h = geometry.size.height
                    path.move(to: CGPoint(x: w * 0.44, y: h * 0.07))
                    path.addLines([CGPoint(x: w * 0.3, y: h * 0.24), CGPoint(x: w * 0.38, y: h * 0.36), CGPoint(x: w * 0.2, y: h * 0.5), CGPoint(x: w * 0.33, y: h * 0.65), CGPoint(x: w * 0.2, y: h * 0.78)])
                }.stroke(Color(hex: 0x73527E).opacity(0.5), lineWidth: 1)
                GlowStar().frame(width: geometry.size.width * 0.46, height: geometry.size.height * 0.47).offset(x: 5, y: 5)
            }.shadow(color: OD.purple.opacity(0.45), radius: 16)
        }.accessibilityLabel("发光的水晶伙伴蛋")
    }
}

struct IncubationChamber: View {
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                RadialGradient(colors: [OD.purple.opacity(0.22), .clear], center: .center, startRadius: 3, endRadius: geometry.size.width * 0.48)
                AppArtwork.image(named: "incubation-chamber").resizable().interpolation(.high).scaledToFit()
                    .shadow(color: OD.purple.opacity(0.18), radius: 16)
            }.frame(width: geometry.size.width, height: geometry.size.height)
        }.accessibilityLabel("玻璃孵化舱，内有发光的水晶伙伴蛋")
    }
}
