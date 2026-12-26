import Foundation
import GarminAPI

struct DetailedNarrativeClient {
    let baseURL: URL
    let token: String
    let transport: any HTTPTransport

    private typealias C = DetailedNarrativeConstants

    func generate(_ body: DetailedNarrativeRequest) async -> DetailedNarrativeOutcome {
        guard let data = try? JSONEncoder().encode(body) else { return .failed }
        var request = URLRequest(url: baseURL.appending(path: C.path), timeoutInterval: C.timeout)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = data
        do {
            let (reply, response) = try await transport.send(request)
            return outcome(status: response.statusCode, body: reply)
        } catch let error as URLError where Self.neverSent.contains(error.code) {
            return .offline
        } catch {
            return .lost
        }
    }

    private func outcome(status: Int, body: Data) -> DetailedNarrativeOutcome {
        switch status {
        case 200:
            return (try? JSONDecoder().decode(DetailedNarrativeReply.self, from: body)).map { .written($0) } ?? .failed
        case 409:
            return Self.error(body) == C.alreadyGeneratedError ? .alreadyGenerated : .inProgress
        case 429:
            return switch Self.error(body) {
            case C.monthlyLimitError: .monthlyLimit
            case C.backfillLimitError: .backfillLimit
            default: .dailyLimit
            }
        case 400, 413, 502:
            return .failed
        case 504:
            return .lost
        default:
            return .unavailable
        }
    }

    private static func error(_ body: Data) -> String? {
        (try? JSONDecoder().decode(DetailedNarrativeFailure.self, from: body))?.error
    }

    private static let neverSent: Set<URLError.Code> = [
        .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .dataNotAllowed, .internationalRoamingOff, .callIsActive,
        .secureConnectionFailed,
    ]
}
