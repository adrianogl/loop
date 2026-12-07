import Foundation
import TrainingCore

extension TrainerEngine {
    public static func isWeekClosed(_ days: [(kind: TrainerDayKind, status: TrainerDayStatus)]) -> Bool {
        days.allSatisfy { day in
            switch day.kind {
            case .off, .optionalEasy: true
            case .easy, .threshold, .vo2max, .long, .race: day.status != .planned && day.status != .today
            }
        }
    }

    public static func focusWeek(starts: [Day], current: Day, closed: Set<Day>) -> Day? {
        let sorted = starts.sorted()
        guard let first = sorted.first(where: { $0 >= current }) else { return sorted.last }
        guard first == current, closed.contains(current) else { return first }
        return sorted.first { $0 > current } ?? current
    }
}
