import Foundation
import LoopCore
import Testing
@testable import Insights

@Suite struct TrainerHistoryMergeTests {
    private func run(_ id: Int64, _ day: Day, meters: Double = 10_000) -> TrainerRun {
        TrainerRun(activityId: id, day: day, meters: meters, seconds: 3_300, kind: .easy)
    }

    @Test func theLongerHistoryOnlyFillsWhatTheRecentOneDoesNotHave() {
        let recent = TrainerHistory(runs: [run(2, monday, meters: 12_000)], sleepSeconds: [monday: 27_000], syncedOn: monday)
        let longer = TrainerHistory(runs: [run(1, monday.adding(days: -200)), run(2, monday)], sleepSeconds: [monday: 1, monday.adding(days: -200): 25_000])
        let merged = recent.completed(with: longer)
        #expect(merged.runs.map(\.activityId) == [1, 2])
        #expect(merged.runs.last?.meters == 12_000)
        #expect(merged.sleepSeconds == [monday: 27_000, monday.adding(days: -200): 25_000])
        #expect(merged.syncedOn == monday)
    }

    @Test func pendingChangesAreLostOnlyWhenARequestedVersionIsMissing() {
        let plan = makePlan()
        var requested = plan
        requested.versions.append(TrainerVersion(number: 2, createdAt: now, trigger: .lightWeek(monday), summary: "Semana leve", changes: []))
        var closed = plan
        closed.versions.append(TrainerVersion(number: 2, createdAt: now, trigger: .weekEnded(1), summary: "Semana fechada", changes: []))
        #expect(requested.losesPendingChanges(to: closed))
        #expect(!closed.losesPendingChanges(to: requested))
        #expect(!requested.losesPendingChanges(to: requested))
        var other = plan
        other.versions[0].createdAt = now.addingTimeInterval(60)
        #expect(!requested.losesPendingChanges(to: other))
    }
}
