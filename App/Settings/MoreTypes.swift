enum MorePage: String, Hashable, Codable {
    case garminZones, garminKey, watchToken, invites, license
}

enum MoreConnectionState: Equatable {
    case connected
    case attention
    case off
}

struct MoreBadge: Equatable {
    let tone: DSStateTone
    let text: String
}
