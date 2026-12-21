import Foundation
import Storage
import Testing
@testable import loop

@Suite struct RaceRecordSignatureTests {
    private static let start = Date(timeIntervalSince1970: 1_790_000_000)

    @Test func changesWhenAGoalIsEdited() {
        let race = RaceRecord(name: "Prova", day: "2027-03-01", distance: 10_000, updatedAt: Self.start)
        let goal = GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400, updatedAt: Self.start)
        let before = RaceRecordSignature.dates(races: [race], goals: [goal])
        goal.targetSeconds = 2_340
        goal.updatedAt = Self.start.addingTimeInterval(60)
        #expect(RaceRecordSignature.dates(races: [race], goals: [goal]) != before)
    }

    @Test func changesWhenARaceIsAddedOrRemoved() {
        let first = RaceRecord(name: "A", day: "2027-03-01", distance: 10_000, updatedAt: Self.start)
        let second = RaceRecord(name: "B", day: "2027-05-01", distance: 21_097.5, updatedAt: Self.start.addingTimeInterval(10))
        let one = RaceRecordSignature.dates(races: [first], goals: [])
        let two = RaceRecordSignature.dates(races: [first, second], goals: [])
        #expect(one != two)
        #expect(RaceRecordSignature.dates(races: [second, first], goals: []) == two)
    }
}
