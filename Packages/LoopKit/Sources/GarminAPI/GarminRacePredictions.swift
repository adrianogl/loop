import Foundation
import LoopCore

public enum GarminRacePredictions {
    private typealias C = GarminRacePredictionsConstants

    public static func daily(client: GarminAccountClient, from: Day, to: Day) async throws -> [RacePredictionDTO] {
        guard from <= to else { return [] }
        let name = try await displayName(client: client)
        var result: [RacePredictionDTO] = []
        for window in windows(from: from, to: to, maxDays: C.maxDaysPerRequest) {
            result += try parse(try await client.get(dailyPath(displayName: name, from: window.lowerBound, to: window.upperBound)))
        }
        return result
    }

    static func displayName(client: GarminAccountClient) async throws -> String {
        let data = try await client.cachedGet(C.socialProfilePath, ttl: C.displayNameTTL)
        guard let name = try JSONDecoder().decode(SocialProfileDTO.self, from: data).displayName, !name.isEmpty else {
            throw GarminAPIError.decoding(path: C.socialProfilePath)
        }
        return name
    }

    static func dailyPath(displayName: String, from: Day, to: Day) -> String {
        "\(C.dailyPathPrefix)\(encoded(displayName))?\(C.fromQuery)=\(from.iso)&\(C.toQuery)=\(to.iso)"
    }

    static func parse(_ data: Data) throws -> [RacePredictionDTO] {
        guard !data.isEmpty else { return [] }
        let decoder = JSONDecoder()
        if let list = try? decoder.decode([LossyElement<RacePredictionDTO>].self, from: data) {
            return list.compactMap(\.value)
        }
        return [try decoder.decode(RacePredictionDTO.self, from: data)]
    }

    private static func encoded(_ name: String) -> String {
        name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? name
    }
}
