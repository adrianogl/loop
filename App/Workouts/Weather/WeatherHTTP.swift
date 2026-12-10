import Foundation
import TrainingCore

enum WeatherHTTP {
    private typealias C = WeatherHTTPConstants

    private static let cache = AsyncCache<URL, WeatherHTTPResponse>()

    static func response(from url: URL, session: URLSession) async throws -> WeatherHTTPResponse {
        do {
            return try await cache.value(for: url, ttl: C.cacheSeconds) {
                let (data, response) = try await session.data(from: url)
                let fetched = WeatherHTTPResponse(data: data, status: (response as? HTTPURLResponse)?.statusCode ?? 0)
                guard fetched.status == C.okStatus else { throw WeatherHTTPUncacheable(response: fetched) }
                return fetched
            }
        } catch let failure as WeatherHTTPUncacheable {
            return failure.response
        }
    }
}
