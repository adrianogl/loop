import Foundation
import LoopCore
import Testing
@testable import Insights

@Suite struct HistoryBadgesTests {
    private static let first = Day(iso: "2030-01-07")!

    private static func run(_ id: Int, week: Int = 0, day: Int = 0, km: Double = 10, ascent: Double = 0) -> HistoryBadgeActivity {
        let date = first.adding(days: week * 7 + day)
        return HistoryBadgeActivity(
            id: Int64(id), start: Date(timeIntervalSince1970: Double(first.days(until: date)) * 86_400 + Double(id)), day: date, isRun: true,
            meters: km * 1_000, ascent: ascent
        )
    }

    private static func strength(_ id: Int, minutes: Double) -> HistoryBadgeActivity {
        HistoryBadgeActivity(
            id: Int64(id), start: Date(timeIntervalSince1970: Double(id)), day: first, isRun: false, seconds: minutes * 60
        )
    }

    private static func badge(_ activities: [HistoryBadgeActivity], _ id: String, today: Day = first.adding(days: 1_000), stored: [PlanBadgeEarned] = []) throws -> PlanBadge {
        try #require(HistoryBadges.board(activities: activities, stored: stored, today: today).board.badges.first { $0.id == id })
    }

    @Test func totalsPointToTheRunThatReachedThem() throws {
        let runs = (0..<101).map { Self.run($0, day: $0, ascent: 100) }
        #expect(try Self.badge(runs.shuffled(), "totalDistance-1000").earned?.activityId == 99)
        #expect(try Self.badge(runs, "runCount-100").earned?.activityId == 99)
        #expect(try Self.badge(runs, "totalAscent-10000").earned?.activityId == 99)
        let next = try Self.badge(runs, "totalDistance-2500")
        #expect(next.earned == nil && next.isOpen)
        #expect(next.progress == PlanBadgeProgress(done: 1_010, total: 2_500, nextDay: nil))
    }

    @Test func longRunsAcceptTwoPercentLess() throws {
        let runs = [Self.run(1, day: 0, km: 14.6), Self.run(2, day: 1, km: 14.7), Self.run(3, day: 2, km: 20.7)]
        #expect(try Self.badge(runs, "longRun-first-15").earned?.activityId == 2)
        #expect(try Self.badge(runs, "longRun-first-21").earned?.activityId == 3)
        #expect(try Self.badge(runs, "longRun-count-10").progress?.done == 1)
        #expect(try Self.badge(runs, "longRun-first-42").earned == nil)
    }

    @Test func aWeekWithoutRunningRestartsTheCount() throws {
        let runs = (0..<12).map { Self.run($0, week: $0) } + (13..<16).map { Self.run($0, week: $0) }
        let today = Self.first.adding(days: 16 * 7)
        let board = HistoryBadges.board(activities: runs, stored: [], today: today)
        #expect(board.totals.weeks == 3)
        #expect(board.totals.weeksRecord == 12)
        #expect(try Self.badge(runs, "runWeeks-12", today: today).earned?.activityId == 11)
        #expect(try Self.badge(runs, "runWeeks-26", today: today).progress?.done == 3)
        #expect(HistoryBadges.board(activities: runs, stored: [], today: today.adding(days: 7)).totals.weeks == 0)
    }

    @Test func shortStrengthSessionsDoNotCount() {
        let sessions = (0..<50).map { Self.strength($0, minutes: 30) } + [Self.strength(90, minutes: 5)]
        let board = HistoryBadges.board(activities: sessions, stored: [], today: Self.first)
        #expect(board.totals.strength == 50)
        #expect(board.badges(.strengthCount).first?.earned?.activityId == 49)
        #expect(board.totals.runs == 0)
    }

    @Test func emptyHistoryKeepsEveryBadgeOpen() {
        let board = HistoryBadges.board(activities: [], stored: [], today: Self.first)
        #expect(board.board.earnedCount == 0)
        #expect(board.board.open.count == board.board.badges.count)
        #expect(board.board.badges.count == HistoryBadgeBoard.kinds.reduce(0) { $0 + board.badges($1).count })
        #expect(Set(board.board.badges.map(\.id)).count == board.board.badges.count)
    }

    @Test func storedBadgesSurviveAndAreNotNewAgain() throws {
        let runs = (0..<100).map { Self.run($0, day: $0) }
        let earned = PlanBadges.newlyEarned(HistoryBadges.board(activities: runs, stored: [], today: Self.first.adding(days: 200)).board, stored: [])
        let later = HistoryBadges.board(activities: [], stored: earned, today: Self.first.adding(days: 200))
        #expect(!earned.isEmpty)
        #expect(later.board.earnedCount == earned.count)
        #expect(PlanBadges.newlyEarned(later.board, stored: earned).isEmpty)
    }
}
