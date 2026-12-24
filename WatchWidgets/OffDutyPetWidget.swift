import SwiftUI
import WidgetKit

struct PetEntry: TimelineEntry {
    let date: Date
    let snapshot: PhonePetSnapshot
}
struct PetProvider: TimelineProvider {
    func placeholder(in context: Context) -> PetEntry { .init(date: Date(), snapshot: .waiting()) }
    func getSnapshot(in context: Context, completion: @escaping (PetEntry) -> Void) {
        completion(.init(date: Date(), snapshot: PetComplicationStore.load() ?? .waiting()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PetEntry>) -> Void) {
        let now = Date(), value = PetComplicationStore.load() ?? .waiting()
        var entries = [PetEntry(date: now, snapshot: value.effective(at: now))]
        if !value.isDemo, let healthDate = value.healthUpdatedAt {
            let expiry = healthDate.addingTimeInterval(PhonePetSnapshot.lifetime)
            if expiry > now { entries.append(.init(date: expiry, snapshot: value.effective(at: expiry))) }
        }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(3600))))
    }
}

struct PetComplicationView: View {
    let entry: PetEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.redactionReasons) private var redaction
    private var value: PhonePetSnapshot { entry.snapshot.effective(at: entry.date) }
    private var shownMood: PetMood { redaction.isEmpty ? value.mood : .waiting }
    private var portrait: some View {
        // No TimelineView, repeat animation or wrist-wake promise in the complication.
        MoodPetArtwork(species: value.species, mood: shownMood, rarity: value.rarity, stage: value.growthStage ?? .baby)
            .privacySensitive().accessibilityLabel("VITAMON 宠物，\(shownMood.title)")
    }
    var body: some View {
        Group {
            switch family {
            case .accessoryCorner:
                portrait.frame(width: 32, height: 32)
                    .widgetLabel { Text(value.isDemo ? "演示" : shownMood.title).privacySensitive() }
            case .accessoryCircular:
                portrait
            case .accessoryRectangular:
                HStack(spacing: 5) {
                    portrait.frame(width: 55)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("VITAMON").font(.caption).foregroundStyle(.secondary)
                        Text(shownMood.title).font(.headline).privacySensitive()
                        Text(value.isDemo ? "演示心情" : "轻点打个招呼").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            case .accessoryInline:
                Label("VITAMON · \(shownMood.title)", systemImage: shownMood.symbol).privacySensitive()
            default:
                portrait
            }
        }
        .containerBackground(.clear, for: .widget)
        .widgetURL(URL(string: "vitamon://companion"))
    }
}

@main
struct OffDutyPetWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: PetComplicationStore.widgetKind, provider: PetProvider()) { entry in
            PetComplicationView(entry: entry)
        }
        .configurationDisplayName("VITAMON 宠物")
        .description("把伙伴放进表盘角落，轻点进入宠物页。表盘为静态心情，应用中有两秒回应。")
        .supportedFamilies([.accessoryCorner, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
