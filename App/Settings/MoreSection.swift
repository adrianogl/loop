enum MoreSection: String, CaseIterable, Identifiable {
    case watch, connections, app

    var id: String { rawValue }

    var title: String {
        switch self {
        case .watch: MoreText.watchSection
        case .connections: MoreText.connectionsSection
        case .app: MoreText.appSection
        }
    }

    var items: [MoreItem] {
        MoreItem.allCases.filter { $0.section == self }
    }
}
