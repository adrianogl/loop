import Foundation

enum NoticeKind: String, CaseIterable, Sendable {
    case morning
    case missingNight
    case longHeat
    case workoutFinish
    case watchPending
    case strengthLive
    case planSignals
    case planChanges
    case weekOnWatch
    case claudeWorkouts
    case mfitChange
    case strengthPlanEnd
    case strengthRecord
    case planBadges
    case races
    case connection
    case stravaRuns
    case appVersion
    case loopApp
    case installExpiry
}

enum NoticeGroup: CaseIterable, Sendable {
    case workoutDay
    case plan
    case account
}

struct NightSilence: Equatable, Sendable {
    var enabled: Bool
    var start: Int
    var end: Int
}
