import SwiftUI

struct PetSeriesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var species = Species.ori
    @State private var stage = PetGrowthStage.growing
    @State private var mood = PetMood.calm
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Eyebrow(text: "VITAMON · CORE COMPANIONS", color: OD.lilac)
                    Text("五系伙伴，同你成长").font(.system(size: 26, weight: .semibold))
                    SpeciesSelector(selection: $species)
                    MoodPetArtwork(species: species, mood: mood, stage: stage)
                        .frame(maxWidth: .infinity).frame(height: 260)
                        .shadow(color: OD.tint(species).opacity(0.22), radius: 18)
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(species.v1Name).font(.system(size: 29, weight: .semibold))
                            Text(species.name + " · " + species.element).font(.system(size: 12)).foregroundStyle(OD.tint(species))
                        }
                        Spacer(); Tag(text: stage.title, tint: OD.tint(species))
                    }
                    Text(species.note).font(.system(size: 13)).foregroundStyle(OD.muted).lineSpacing(4)
                    Picker("成长形态", selection: $stage) {
                        ForEach(PetGrowthStage.allCases) { Text($0.title).tag($0) }
                    }.pickerStyle(.segmented)
                    Picker("心情", selection: $mood) {
                        ForEach([PetMood.calm, .happy, .sleepy], id: \.self) { Text($0.title).tag($0) }
                    }.pickerStyle(.segmented)
                    Text("幼体 Lv.1 · 成长体 Lv.5 · 觉醒体 Lv.20\n这里可预览形态；你的伙伴按自身等级成长，稀有度独立保存。")
                        .font(.system(size: 11)).foregroundStyle(OD.muted).lineSpacing(5)
                }.padding(22)
            }.background { CosmicBackground() }.foregroundStyle(OD.text)
                .navigationTitle("核心伙伴系列")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }.preferredColorScheme(.dark)
    }
}
