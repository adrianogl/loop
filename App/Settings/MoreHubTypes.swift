enum MoreHubRoute: String, CaseIterable, Identifiable, Hashable, Codable {
    case profile, courses

    var id: String { rawValue }

    var section: AppSection {
        switch self {
        case .profile: .more
        case .courses: .courses
        }
    }

    var symbol: String {
        switch self {
        case .profile: MoreHubConstants.profileSymbol
        case .courses: section.systemImage
        }
    }

    init?(section: AppSection) {
        guard let route = Self.allCases.first(where: { $0.section == section }) else { return nil }
        self = route
    }
}
