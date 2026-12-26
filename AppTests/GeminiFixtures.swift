import Foundation
import GarminAPI
import Synchronization
@testable import loop

enum GeminiFixtures {
    static let route = "POST /v1beta/interactions"
    static let check = "GET /v1beta/models/gemini-helium"
    static let key = "chave-de-teste"
    static let measuredMicros = 10_500

    static func reply(_ text: String, status: String = "completed", usage: Bool = true) -> FakeSyncServer.Reply {
        var body: [String: Any] = [
            "status": status, "steps": [["type": "thought"], ["type": "model_output", "content": [["type": "text", "text": text]]]],
        ]
        if usage { body["usage"] = ["total_input_tokens": 2_000, "total_output_tokens": 600, "total_thought_tokens": 400, "total_tokens": 3_000] }
        return .status(200, String(decoding: (try? JSONSerialization.data(withJSONObject: body)) ?? Data(), as: UTF8.self))
    }

    static func defaults() -> UserDefaults { UserDefaults(suiteName: "gemini-\(UUID().uuidString)")! }

    @MainActor static func model(
        _ transport: any HTTPTransport, defaults: UserDefaults = defaults(), key: String? = key, enabled: Bool = true, device: String = "a", now: @escaping () -> Date = { DetailedNarrativeFixtures.now }
    ) -> GeminiModel {
        DetailedNarrativePreference(defaults: defaults).set(enabled)
        return GeminiModel(keyStore: MemoryKeyStore(key), transport: transport, defaults: defaults, device: device, now: now)
    }

    @MainActor static func apple(_ defaults: UserDefaults = defaults(), reply: (@Sendable (String) -> String?)? = nil) -> AppleTextModel {
        AppleTextModel(defaults: defaults, writer: AppleTextWriter(isAvailable: { reply != nil }, respond: { _, prompt in reply?(prompt) }))
    }

    static let joined: @Sendable (String) -> String? = { text in
        guard let end = text.range(of: ". ") else { return text }
        let rest = text[end.upperBound...]
        let word = rest.prefix { !$0.isWhitespace }
        let start = word.dropFirst().allSatisfy(\.isLowercase) ? word.lowercased() : String(word)
        return text[..<end.lowerBound] + " e " + start + rest.dropFirst(word.count)
    }

    static let prompt = GeminiPrompt(instructions: "Escreva.", input: "{}", schema: .object([GeminiField(name: "text", schema: .text)]))

    static func exchange(_ defaults: [UserDefaults]) {
        for source in defaults {
            for (key, value) in source.dictionaryRepresentation() where key.hasPrefix(GeminiConstants.ledgerPrefix) {
                let owner = key == GeminiConstants.ledgerPrefix + "a" ? defaults[0] : defaults[1]
                if source == owner { defaults.forEach { $0.set(value, forKey: key) } }
            }
        }
    }
}

final class HookServer: HTTPTransport {
    private let hook: @MainActor @Sendable (URLRequest) async throws -> FakeSyncServer.Reply

    init(_ hook: @escaping @MainActor @Sendable (URLRequest) async throws -> FakeSyncServer.Reply) {
        self.hook = hook
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        switch try await hook(request) {
        case .offline: throw URLError(.notConnectedToInternet)
        case let .status(status, body): return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }
    }
}
