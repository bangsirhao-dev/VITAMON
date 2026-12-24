import Foundation

enum AppLinks {
    static var privacyPolicy: URL? { url(for: "OffDutyPrivacyPolicyURL") }
    static var support: URL? { url(for: "OffDutySupportURL") }
    private static func url(for key: String) -> URL? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              let components = URLComponents(string: value), components.scheme == "https",
              let host = components.host, host.contains("."),
              !host.hasSuffix(".invalid"), !host.hasSuffix(".example"),
              host != "example.com", components.user == nil, components.password == nil else { return nil }
        return components.url
    }
}
