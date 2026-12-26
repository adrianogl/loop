import Foundation
import GarminAPI

struct GeminiClient: Sendable {
    let key: String
    let transport: any HTTPTransport

    private typealias C = GeminiConstants

    static func body(_ prompt: GeminiPrompt) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try? encoder.encode(Body(
            model: C.model, system_instruction: prompt.instructions, input: prompt.input, store: false,
            generation_config: Body.Configuration(thinking_level: prompt.thinking.rawValue, max_output_tokens: prompt.maxOutputTokens),
            response_format: Body.Format(type: "text", mime_type: "application/json", schema: prompt.schema)
        ))
    }

    func send(_ body: Data, timeout: TimeInterval) async -> GeminiReply {
        var request = request(C.interactionsURL, timeout: timeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = body
        do {
            let (data, response) = try await transport.send(request)
            guard response.statusCode < 400 else {
                return GeminiReply(result: Self.failure(status: response.statusCode, body: data), charge: .none)
            }
            return Self.reply(data)
        } catch let error as URLError where C.neverSent.contains(error.code) {
            return GeminiReply(result: .offline, charge: .none)
        } catch {
            return GeminiReply(result: .lost, charge: .worstCase)
        }
    }

    func check() async -> GeminiKeyCheck {
        guard let (data, response) = try? await transport.send(request(C.modelURL, timeout: C.checkTimeout)) else { return .offline }
        guard response.statusCode != 200 else { return .valid }
        return switch Self.failure(status: response.statusCode, body: data) {
        case .rejectedKey: .rejected
        case .noCredit: .noCredit
        case .busy: .busy
        default: .unavailable
        }
    }

    private func request(_ url: URL, timeout: TimeInterval) -> URLRequest {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        request.setValue(key, forHTTPHeaderField: C.keyHeader)
        request.setValue(C.revision, forHTTPHeaderField: C.revisionHeader)
        return request
    }

    private static func reply(_ data: Data) -> GeminiReply {
        guard let interaction = try? JSONDecoder().decode(GeminiInteraction.self, from: data) else {
            return GeminiReply(result: .invalid, charge: .worstCase)
        }
        let charge = GeminiCost.charge(interaction.usage)
        guard interaction.status == "completed" else {
            return GeminiReply(result: interaction.status == "incomplete" ? .incomplete : .invalid, charge: charge)
        }
        let text = (interaction.steps ?? []).filter { $0.type == "model_output" }.flatMap { $0.content ?? [] }
            .filter { $0.type == "text" }.compactMap(\.text).joined()
        return GeminiReply(result: text.isEmpty ? .invalid : .text(text), charge: charge)
    }

    private static func failure(status: Int, body: Data) -> GeminiCallResult {
        let message = String(decoding: body, as: UTF8.self)
        switch status {
        case 401, 403: return .rejectedKey
        case 400 where C.invalidKeyMarkers.contains(where: message.contains): return .rejectedKey
        case 402: return .noCredit
        case 429: return .busy
        case 400, 413, 422: return .refused
        default: return .unavailable
        }
    }

    private struct Body: Encodable {
        struct Configuration: Encodable {
            let thinking_level: String
            let max_output_tokens: Int
        }

        struct Format: Encodable {
            let type: String
            let mime_type: String
            let schema: GeminiSchema
        }

        let model: String
        let system_instruction: String
        let input: String
        let store: Bool
        let generation_config: Configuration
        let response_format: Format
    }
}
