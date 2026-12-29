enum MoreHubRoute: String, CaseIterable, Identifiable, Hashable, Codable {
    case profile, courses

    var id: String { rawValue }

    var section: AppSection {
        switch self {
        case .profile: .more
        case .courses: .courses
        }
    }

    init?(section: AppSection) {
        guard let route = Self.allCases.first(where: { $0.section == section }) else { return nil }
        self = route
    }
}
