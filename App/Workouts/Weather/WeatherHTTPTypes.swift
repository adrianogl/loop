import Foundation

struct WeatherHTTPResponse: Sendable {
    let data: Data
    let status: Int
}

struct WeatherHTTPUncacheable: Error {
    let response: WeatherHTTPResponse
}
