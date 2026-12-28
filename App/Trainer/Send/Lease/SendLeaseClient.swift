import Foundation
import GarminAPI
import UIKit

struct SendLeaseClient {
    let baseURL: URL
    let token: String
    let transport: any HTTPTransport
    let holder: String

    private typealias C = GarminSendConstants

    @MainActor static func deviceHolder(defaults: UserDefaults) -> String {
        if let device = UIDevice.current.identifierForVendor { return device.uuidString }
        if let stored = defaults.string(forKey: C.holderKey) { return stored }
        let created = UUID().uuidString
        defaults.set(created, forKey: C.holderKey)
        return created
    }

    func acquire(renew: Bool = false) async -> SendLeaseReply {
        var request = request("POST", url: baseURL.appending(path: C.path))
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONEncoder().encode(SendLeaseBody(name: C.leaseName, holder: holder, ttlSeconds: C.ttlSeconds, renew: renew))
        guard let (data, response) = try? await transport.send(request) else { return .failed }
        if response.statusCode == C.missingStatus { return .unsupported }
        guard response.statusCode == C.okStatus, let grant = try? JSONDecoder().decode(SendLeaseGrant.self, from: data) else { return .failed }
        return grant.granted ? .granted(takenOver: grant.takenOver) : .denied
    }

    func release() async {
        let url = baseURL.appending(path: C.path).appending(queryItems: [
            URLQueryItem(name: C.nameQuery, value: C.leaseName), URLQueryItem(name: C.holderQuery, value: holder),
        ])
        _ = try? await transport.send(request("DELETE", url: url))
    }

    private func request(_ method: String, url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }
}
