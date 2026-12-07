import Foundation

enum InstallEvent: Equatable {
    case updated(version: String, highlights: [AppHighlight])
    case renewed(expiry: Date)
}

struct InstalledCard: Codable, Equatable {
    let version: String
    let highlights: [AppHighlight]
    let day: String
}
