import Foundation
import GarminAPI

struct WeeklyEmailClient {
    let baseURL: URL
    let token: String
    let transport: any HTTPTransport

    func send(_ body: Data) async -> (status: Int?, body: Data?) {
        var request = URLRequest(url: baseURL.appending(path: WeeklyPublishConstants.emailPath))
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        guard let (data, response) = try? await transport.send(request) else { return (nil, nil) }
        return (response.statusCode, data)
    }
}
