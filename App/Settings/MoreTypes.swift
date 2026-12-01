enum MorePage: String, Hashable, Codable {
    case garminZones, garminKey, watchToken, invites
}

enum MoreConnectionState: Equatable {
    case connected
    case attention
    case off
}
