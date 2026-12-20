import Foundation
import LoopCore

extension TrainerEngine {
    public static func isWeekClosed(_ days: [(kind: TrainerDayKind, status: TrainerDayStatus)]) -> Bool {
        days.allSatisfy { day in
            switch day.kind {
            case .off, .optionalEasy: true
            case .easy, .threshold, .vo2max, .long, .race: day.status != .planned && day.status != .today
            }
        }
    }

    public static func focusWeek(starts: [Day], current: Day) -> Day? {
        let sorted = starts.sorted()
        return sorted.first { $0 >= current } ?? sorted.last
    }
}
