import Foundation
import TrainingCore

enum WeekGarminStatus: Equatable {
    case unknown
    case checking
    case adjusting
    case matching(Date)
    case differs(WeekStart)
    case failed(WeekStart?)
    case unreadable
    case notConnected

    var needsAttention: Bool {
        switch self {
        case .differs, .failed, .unreadable: true
        default: false
        }
    }
}
