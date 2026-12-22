enum MoreSection: String, CaseIterable, Identifiable {
    case connections, settings, account

    var id: String { rawValue }

    var title: String {
        switch self {
        case .connections: MoreText.connectionsSection
        case .settings: MoreText.settingsSection
        case .account: MoreText.account
        }
    }

    var items: [MoreItem] {
        MoreItem.allCases.filter { $0.section == self }
    }
}
