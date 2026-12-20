import SwiftUI

enum DSTrackOvalState: Equatable {
    case waiting
    case empty
    case preview(Int)
    case score(Int)
}

struct DSTrackOvalScale: Equatable {
    let moderate: Int
    let hard: Int

    static let readiness = DSTrackOvalScale(moderate: TodayConstants.moderateThreshold, hard: TodayConstants.hardThreshold)
    static let workout = DSTrackOvalScale(moderate: ScoreConstants.moderateThreshold, hard: ScoreConstants.strongThreshold)
}
