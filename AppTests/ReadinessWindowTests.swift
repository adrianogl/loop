import Foundation
import HealthImport
import LoopCore
import Storage
import Testing
@testable import loop

@MainActor
@Suite struct ReadinessWindowTests {
    private typealias F = DetailedNarrativeFixtures

    private func runs(_ otherId: Int64, daysAgo: Int) -> [ActivityRecord] {
        [F.record(F.easy, name: "Rodagem"), F.record(F.easy, name: "Outra", id: otherId, daysAgo: daysAgo)]
    }

    private func sharesReadiness(_ otherId: Int64, daysAgo: Int) throws -> Bool {
        let runs = runs(otherId, daysAgo: daysAgo)
        let day = try #require(runs[0].localDay.flatMap(Day.init(iso:)))
        return try #require(NarrativeSharing.history(container: try F.container(runs), watch: .garmin)).sharesReadiness(from: day, to: day)
    }

    private func facts(_ otherId: Int64, daysAgo: Int) throws -> String {
        DetailedNarrativeFacts.request(try #require(try F.source(runs(otherId, daysAgo: daysAgo)))).facts.joined(separator: "\n")
    }

    @Test func localRunInsideTheLoadWindowKeepsTheReadinessOnTheDevice() throws {
        for id in [StravaActivityId.make(1_000), HealthMapping.activityId(UUID())] {
            #expect(try !sharesReadiness(id, daysAgo: 1))
            #expect(try !sharesReadiness(id, daysAgo: 28))
            #expect(try sharesReadiness(id, daysAgo: 29))
        }
        #expect(try sharesReadiness(F.garminId + 1, daysAgo: 3))
    }

    @Test func workoutAnalysisFollowsTheSameWindow() throws {
        let strava = StravaActivityId.make(1_000)

        #expect(try !facts(strava, daysAgo: 28).contains("Prontidão"))
        #expect(try facts(strava, daysAgo: 29).contains("Prontidão"))
        #expect(try !facts(strava, daysAgo: 29).contains("Nota do app"))
        #expect(try facts(F.garminId + 1, daysAgo: 3).contains("Nota do app"))
    }
}
