import SwiftUI

enum MoreItem: String, CaseIterable, Identifiable, Hashable, Codable {
    case run, strength, courses, history, watch, garmin, strava, mfit, claude, account, notice, appearance, week, about

    var id: String { rawValue }

    var section: MoreSection {
        switch self {
        case .run, .strength, .courses, .history: .training
        case .watch: .watch
        case .garmin, .strava, .mfit, .claude: .connections
        case .account, .notice, .appearance, .week, .about: .app
        }
    }

    var title: String {
        switch self {
        case .run: MoreText.run
        case .strength: MoreText.strength
        case .courses: CourseText.title
        case .history: MoreText.history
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
