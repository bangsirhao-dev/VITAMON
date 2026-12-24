import Foundation
#if os(watchOS)
import WidgetKit
#endif

enum PetComplicationStore {
    static let groupID = "group.com.offduty.companion.watch"
    static let widgetKind = "OffDutyPet"
    private static var fileURL: URL? {
        #if os(watchOS)
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)?.appendingPathComponent("pet-projection.json")
        #else
        return nil
        #endif
    }
    static func load() -> PhonePetSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url), let value = try? JSONDecoder().decode(PhonePetSnapshot.self, from: data), value.schemaVersion == 1 else { return nil }
        return value
    }
    @discardableResult
    static func save(_ snapshot: PhonePetSnapshot) -> Bool {
        guard let url = fileURL else { return false }
        if load() == snapshot { return true }
        do {
            let data = try JSONEncoder().encode(snapshot)
            #if os(watchOS)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var protected = url
            var values = URLResourceValues(); values.isExcludedFromBackup = true
            try protected.setResourceValues(values)
            WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
            #else
            try data.write(to: url, options: .atomic)
            #endif
            return true
        } catch { return false }
    }
}
