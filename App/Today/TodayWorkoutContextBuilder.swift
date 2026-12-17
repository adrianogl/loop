import Foundation

enum TodayWorkoutContextBuilder {
    static func make(score: Int?) -> TodayWorkoutContext? {
        score.map { TodayWorkoutContext(readiness: String($0)) }
    }
}
