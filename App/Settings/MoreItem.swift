import SwiftUI

enum MoreItem: String, CaseIterable, Identifiable, Hashable, Codable {
    case watch, garmin, strava, mfit, claude, account, notice, appearance, week, about

    var id: String { rawValue }

    var section: MoreSection {
        switch self {
        case .watch: .watch
        case .garmin, .strava, .mfit, .claude: .connections
        case .account, .notice, .appearance, .week, .about: .app
        }
    }

    var title: String {
        switch self {
        case .watch: WatchKindConstants.settingsTitle
        case .garmin: MoreText.garmin
        case .strava: MoreText.strava
        case .mfit: MoreText.mfit
        case .claude: MoreText.claude
        case .account: MoreText.account
        case .notice: MoreText.notice
        case .appearance: MoreText.appearance
        case .week: MoreText.week
        case .about: MoreText.about
        }
    }
}
