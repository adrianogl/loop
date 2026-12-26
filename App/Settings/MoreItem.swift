import SwiftUI

enum MoreItem: String, CaseIterable, Identifiable, Hashable, Codable {
    case watch, notice, week, appearance, narrative, garmin, strava, mfit, claude, account, about

    var id: String { rawValue }

    var section: MoreSection {
        switch self {
        case .garmin, .strava, .mfit, .claude: .connections
        case .watch, .notice, .week, .appearance, .narrative: .settings
        case .account, .about: .account
        }
    }

    var title: String {
        switch self {
        case .watch: WatchKindConstants.settingsTitle
        case .garmin: MoreText.garmin
        case .strava: MoreText.strava
        case .mfit: MoreText.mfit
        case .claude: MoreText.claude
        case .account: MoreText.accountAndDevices
        case .notice: MoreText.notice
        case .appearance: MoreText.appearance
        case .week: MoreText.weekStart
        case .narrative: MoreText.narrative
        case .about: MoreText.aboutApp
        }
    }
}
