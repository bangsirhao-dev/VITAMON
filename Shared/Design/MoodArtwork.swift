import SwiftUI
import ImageIO
#if WIDGET_EXTENSION
import WidgetKit
#endif

/// Decodes a small atlas thumbnail and crops only one cell; safe for complication memory budgets.
struct MoodPetArtwork: View {
    let species: Species
    let mood: PetMood
    var rarity: PetRarity = .n
    var stage: PetGrowthStage = .baby
    var body: some View {
        Group {
            if let image = MoodImageCache.image(species: species, mood: mood, stage: stage) {
                let picture = Image(decorative: image, scale: 1).resizable().interpolation(.high)
                #if WIDGET_EXTENSION
                if #available(watchOS 11, iOS 18, macOS 15, *) {
                    // Preserve facial shading when a watch face tints complications.
                    picture.widgetAccentedRenderingMode(.accentedDesaturated).scaledToFit()
                } else {
                    picture.scaledToFit().luminanceToAlpha()
                }
                #else
                picture.scaledToFit()
                #endif
            } else { Image(systemName: "sparkles").resizable().scaledToFit() }
        }.hueRotation(.degrees(rarity == .r ? 17 : rarity == .sr ? -26 : rarity == .ssr ? -12 : rarity == .hidden ? 24 : 0))
            .accessibilityLabel(species.name + "，" + mood.title)
    }
}

enum MoodImageCache {
    private static let cache: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.totalCostLimit = 16 * 1024 * 1024
        return cache
    }()
    static func image(species: Species, mood: PetMood, stage: PetGrowthStage = .baby) -> CGImage? {
        let legacyAtlas = mood == .sleepy ? "mood-sleepy-atlas" : (mood == .happy || mood == .energetic) ? "mood-happy-atlas" : nil
        let atlas = species.isCore ? "vitamon-\(species.rawValue)-atlas" : legacyAtlas
        let row = mood == .sleepy ? 2 : mood == .happy || mood == .energetic ? 1 : 0
        let key = (species.rawValue + ":" + (atlas ?? "base") + (species.isCore ? ":\(stage.rawValue):\(row)" : "")) as NSString
        if let image = cache.object(forKey: key) { return image }
        let name = atlas ?? species.assetName
        let bundled = Bundle.main.url(forResource: name, withExtension: "png")
        #if os(macOS)
        let local = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Shared/Resources/Characters/\(name).png")
        let url: URL? = bundled ?? local
        #else
        let url = bundled
        #endif
        guard let url, let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        #if WIDGET_EXTENSION
        // WidgetKit archives the source pixels, not just the SwiftUI display frame.
        // Keep each cell at 64px so even small watch-face corners stay in budget.
        let side = species.isCore ? 192 : atlas == nil ? 64 : 128
        #else
        let side = species.isCore ? 1152 : 768
        #endif
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: side, kCGImageSourceShouldCacheImmediately: true]
        guard var image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        if species.isCore {
            let w = image.width / 3, h = image.height / 3
            guard let cell = image.cropping(to: CGRect(x: stage.column * w, y: row * h, width: w, height: h)) else { return nil }
            image = cell
        } else if atlas != nil {
            let index = Species.legacySpecies.firstIndex(of: species)!
            let w = image.width / 2, h = image.height / 2
            guard let cell = image.cropping(to: CGRect(x: (index % 2) * w, y: (index / 2) * h, width: w, height: h)) else { return nil }
            image = cell
        }
        cache.setObject(image, forKey: key, cost: side * side * 4)
        return image
    }
}

/// Two-second foreground greeting. Watch-face widgets intentionally use MoodPetArtwork without a timer.
struct LivingMoodPet: View {
    let species: Species
    let mood: PetMood
    var replay = 0
    var rarity: PetRarity = .n
    var stage: PetGrowthStage = .baby
    @Environment(\.scenePhase) private var phase
    @Environment(\.isLuminanceReduced) private var dimmed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var beganAt: Date?
    private var enabled: Bool { phase == .active && !dimmed && !reduceMotion }
    private var requestKey: String { "\(enabled)-\(replay)-\(mood.rawValue)-\(stage.rawValue)" }
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: beganAt == nil || !enabled)) { context in
            let elapsed = beganAt.map { context.date.timeIntervalSince($0) } ?? PetMotionFrame.duration
            let frame = PetMotionFrame.at(elapsed, mood: mood)
            MoodPetArtwork(species: species, mood: mood, rarity: rarity, stage: stage)
                .scaleEffect(x: frame.scaleX, y: frame.scaleY, anchor: .bottom)
                .rotationEffect(.degrees(frame.rotation), anchor: .bottom)
                .offset(x: frame.x, y: frame.y)
                .overlay(alignment: .topTrailing) {
                    if mood == .sleepy { Text("z Z").font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(Color.purple.opacity(0.8)).rotationEffect(.degrees(-12)) }
                }
        }
        .accessibilityValue(beganAt == nil ? "安静陪伴" : "正在回应")
        .task(id: requestKey) {
            guard enabled else { beganAt = nil; return }
            beganAt = Date()
            do { try await Task.sleep(for: .seconds(PetMotionFrame.duration)) }
            catch { return }
            guard !Task.isCancelled else { return }
            beganAt = nil
        }
    }
}
