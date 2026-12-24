import Foundation
import Combine

struct ArtItem: Codable, Identifiable {
    let id: String
    let owner: String
    let species: Species
    let rarity: PetRarity
    let acquired: Double
    let locked: String?
    let origin: String
    var pet: PrivatePet { .init(id: id, species: species, rarity: rarity, acquiredAt: Date(timeIntervalSince1970: acquired), origin: origin) }
}
struct ArtOffer: Codable, Identifiable {
    let id: String
    let sender: String
    let receiver: String
    let offered: String
    let wanted: String
    let expires: Double
    let status: String
}
struct ArtSnapshot: Codable {
    let account: String
    let sandbox: Bool
    let dust: Int
    let items: [ArtItem]
    let peers: [ArtItem]
    let offers: [ArtOffer]
    let interaction_days: Int
    let egg_claimed: Bool
    let misses: Int
}

/// Development-only artwork transport. No health/private-companion DTO is accepted by this client.
/// Production identity and server configuration must be supplied before enabling real exchange.
@MainActor
final class ArtClient: ObservableObject {
    @Published private(set) var snapshot: ArtSnapshot?
    @Published private(set) var isLoading = false
    @Published var error: String?
    private var token: String?
    private var friendToken: String?
    private let base = URL(string: "http://127.0.0.1:8765")!
    struct Session: Decodable { let token: String; let sandbox: Bool }
    struct Response: Decodable { let snapshot: ArtSnapshot }
    struct Failure: Decodable { let error: String }

    func connectSandbox(isDemo: Bool) async {
        #if os(macOS)
        guard isDemo else { return }
        await perform {
            let session: Session = try await self.call("sandbox/session", body: ["alias": "you"], authenticated: false)
            let friend: Session = try await self.call("sandbox/session", body: ["alias": "friend"], authenticated: false)
            guard session.sandbox && friend.sandbox else { throw URLError(.badServerResponse) }
            self.token = session.token; self.friendToken = friend.token
            let response: Response = try await self.call("v1/snapshot")
            self.snapshot = response.snapshot
        }
        #endif
    }
    func refresh() async {
        guard token != nil else { return }
        await perform { let result: Response = try await self.call("v1/snapshot"); self.snapshot = result.snapshot }
    }
    func mutate(_ route: String, body: [String: Any], asFriend: Bool = false) async {
        guard token != nil else { return }
        await perform {
            let response: Response = try await self.call("v1/" + route, body: body, overrideToken: asFriend ? self.friendToken : nil)
            if asFriend {
                let own: Response = try await self.call("v1/snapshot"); self.snapshot = own.snapshot
            } else { self.snapshot = response.snapshot }
        }
    }
    private func perform(_ operation: () async throws -> Void) async {
        guard !isLoading else { return }
        isLoading = true; error = nil
        defer { isLoading = false }
        do { try await operation() }
        catch { self.error = error.localizedDescription }
    }
    private func call<T: Decodable>(_ route: String, body: [String: Any]? = nil, authenticated: Bool = true, overrideToken: String? = nil) async throws -> T {
        var request = URLRequest(url: base.appendingPathComponent(route))
        request.timeoutInterval = 8
        if let body {
            request.httpMethod = "POST"
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(UUID().uuidString, forHTTPHeaderField: "Idempotency-Key")
        }
        if authenticated { request.setValue("Bearer " + (overrideToken ?? token ?? ""), forHTTPHeaderField: "Authorization") }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let message = (try? JSONDecoder().decode(Failure.self, from: data).error) ?? "本机艺术服务未连接。"
            throw NSError(domain: "OffDuty.Art", code: (response as? HTTPURLResponse)?.statusCode ?? 0, userInfo: [NSLocalizedDescriptionKey: message])
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
