import Foundation

enum PlanChangeEmailConstants {
    static let path = "api/v1/plan-change-email"
    static let pendingKey = "planChangeEmailPending"
    static let pendingLimit = 20
    static let maxAge: TimeInterval = 7 * 24 * 3600
    static let changesLimit = 30
    static let reasonLimit = 120
    static let labelLimit = 60
    static let titleLimit = 80
    static let summaryLimit = 160
    static let paceLimit = 30
    static let metersPerKilometer = 1_000.0
    static let kilometerScale = 10.0
}
