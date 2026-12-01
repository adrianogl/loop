import Foundation
import Insights
import Storage
import Testing
import TrainingCore
@testable import trAIning

@Suite struct IncludedHeatTests {
    private let day = Day(iso: "2026-11-24")!

    private func workout() -> TrainerWorkout {
        TrainerWorkout(day: day, kind: .threshold, title: "Limiar 11 km", totalMeters: 11_000, steps: [
            TrainerStep(kind: .warmup, meters: 3_000, paceLow: 318, paceHigh: 332),
            TrainerStep(kind: .work, repeats: 4, meters: 2_000, restSeconds: 120, paceLow: 243, paceHigh: 249),
        ], paceLow: 243, paceHigh: 249, rationale: "")
    }

    @Test func recordFromAnOlderVersionStillDecodes() throws {
        let json = #"{"workoutId":5,"signature":"abc","day":"2026-11-24","kind":"run","heatShare":0.03,"title":"Limiar 11 km","dayAdjust":{"day":"2026-11-24","hour":7,"origin":"usual","score":64,"temperature":27,"dewPoint":22,"hotSessions":0,"heavyLegs":false,"computedAt":0}}"#
        let record = try JSONDecoder().decode(TrainerSentRecord.self, from: Data(json.utf8))
        #expect(record.heatShare == 0.03 && record.title == "Limiar 11 km")
        let plain = try JSONDecoder().decode(TrainerSentRecord.self, from: Data(#"{"workoutId":5,"signature":"abc","day":"2026-11-20","kind":"run"}"#.utf8))
        #expect(plain.heatShare == nil)
    }

    @Test func runGoesAsPrescribed() throws {
        let item = try #require(TrainerSendBuilder.runItem(workout()))
        #expect(item.runSteps.last == .repeated(times: 4, steps: [.interval(meters: 2_000, fastest: 243, slowest: 249), .rest(seconds: 120)]))
    }

    @MainActor @Test func sentRunCarriesNoHeat() async throws {
        let defaults = try #require(UserDefaults(suiteName: "sender-heat-\(UUID())"))
        let store = TrainerSendStore(defaults: defaults)
        IncludedHeatStore(defaults: defaults).absorb([
            "run|" + day.iso: TrainerSentRecord(workoutId: 5, signature: "s", day: day.iso, kind: .run, heatShare: 0.03, title: "Limiar 11 km"),
        ])
        let item = try #require(TrainerSendBuilder.runItem(workout()))
        _ = await TrainerSender.send([item], stale: [], store: store, create: { _ in 42 }, remove: { _ in })
        #expect(store.records()[item.key]?.heatShare == 0)
        #expect(IncludedHeatStore(defaults: defaults).all()[day] == IncludedHeat(share: 0, title: "Limiar 11 km"))
    }

    @Test func includedHeatSurvivesTheLedgerLosingTheRecord() throws {
        let store = IncludedHeatStore(defaults: try #require(UserDefaults(suiteName: "heat-\(UUID())")))
        let record = TrainerSentRecord(workoutId: 5, signature: "s", day: day.iso, kind: .run, heatShare: 0.03, title: "Limiar 11 km")
        store.absorb(["run|" + day.iso: record])
        store.absorb([:])
        #expect(store.all()[day] == IncludedHeat(share: 0.03, title: "Limiar 11 km"))
        var cooler = record
        cooler.heatShare = 0
        store.absorb(["run|" + day.iso: cooler])
        #expect(store.all()[day]?.share == 0)
        store.absorb(["strength|" + day.iso + "|a": record])
        #expect(store.all()[day]?.share == 0)
    }

    @Test func includedHeatOnlyGoesToTheRunOfTheSentWorkout() {
        let sentRun = WorkoutDetailFixtures.run(id: 1, meters: 11_000, workoutName: "Limiar 11 km")
        let heat = [WorkoutAnalysisContext.day(sentRun): IncludedHeat(share: 0.03, title: "Limiar 11 km")]
        let second = WorkoutDetailFixtures.run(id: 2, daysAgo: -0.01, meters: 5_000, workoutName: "Rodagem 5 km")
        let free = WorkoutDetailFixtures.run(id: 3, daysAgo: -0.02, meters: 5_000)
        let repeated = WorkoutDetailFixtures.run(id: 4, daysAgo: -0.03, meters: 11_000, workoutName: "Limiar 11 km")
        let otherDay = WorkoutDetailFixtures.run(id: 5, daysAgo: 1, meters: 11_000, workoutName: "Limiar 11 km")
        let map = IncludedHeatStore.byActivity([second, free, repeated, sentRun, otherDay], heat: heat)
        #expect(map == [1: 0.03])
        #expect(IncludedHeatStore.byActivity([second, free], heat: heat).isEmpty)
    }
}
