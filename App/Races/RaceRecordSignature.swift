import Foundation
import Storage

enum RaceRecordSignature {
    static func dates(races: [RaceRecord], goals: [GoalRecord]) -> [Date] {
        (races.map(\.updatedAt) + goals.map(\.updatedAt)).sorted()
    }
}
