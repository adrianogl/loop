enum MoreSection: String, CaseIterable, Identifiable {
    case training, watch, connections, app

    var id: String { rawValue }

    var title: String {
        switch self {
        case .training: MoreText.trainingSection
        case .watch: MoreText.watchSection
        case .connections: MoreText.connectionsSection
        case .app: MoreText.appSection
        }
    }

    var items: [MoreItem] {
        MoreItem.allCases.filter { $0.section == self && $0 != .account }
    }
}
