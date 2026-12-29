import Foundation
import GarminAPI
import Insights
import Testing
import LoopCore
@testable import loop

@Suite struct TrainerSendTests {
    private let day = Day(iso: "2026-11-18")!

    private func threshold() -> TrainerWorkout {
        TrainerWorkout(day: day, kind: .threshold, title: "Limiar 8 × 1 km", totalMeters: 11_000, steps: [
            TrainerStep(kind: .warmup, meters: 3_000),
            TrainerStep(kind: .work, repeats: 8, meters: 1_000, restSeconds: 120, paceLow: 240, paceHigh: 248),
        ], rationale: "")
    }

    @Test func runStepsKeepWarmupRepeatsAndStandingRest() {
        let steps = TrainerSendBuilder.runSteps(threshold())
        #expect(steps == [
            .warmup(meters: 3_000),
            .repeated(times: 8, steps: [.interval(meters: 1_000, fastest: 240, slowest: 248), .rest(seconds: 120)]),
        ])
    }

    @Test func everyStepGoesByPaceWithHeartRateAsSecondTarget() {
        let workout = TrainerWorkout(day: day, kind: .threshold, title: "Limiar 12 km", totalMeters: 12_000, steps: [
            TrainerStep(kind: .warmup, meters: 4_000, paceLow: 318, paceHigh: 332),
            TrainerStep(kind: .work, repeats: 4, meters: 2_000, restSeconds: 120, paceLow: 243, paceHigh: 249),
        ], rationale: "")
        let short = threshold()

        let steps = TrainerSendBuilder.runSteps(workout, thresholdHeartRate: 172)
        let shortSteps = TrainerSendBuilder.runSteps(short, thresholdHeartRate: 172)

        #expect(steps.first == .warmup(meters: 4_000, fastest: 318, slowest: 332, heartRate: 146...154))
        #expect(steps.last == .repeated(times: 4, steps: [.interval(meters: 2_000, fastest: 243, slowest: 249, heartRate: 163...174), .rest(seconds: 120)]))
        #expect(shortSteps.last == .repeated(times: 8, steps: [.interval(meters: 1_000, fastest: 240, slowest: 248, heartRate: 163...174), .rest(seconds: 120)]))
        #expect(ZoneText.label(4, band: TrainerZones.bands(thresholdHeartRate: 172, paces: nil)[3]) == "Z4 · 163–174")
    }

    @Test func vo2UsesMaxHeartRateAsCeilingAndCooldownGoesEasy() {
        let workout = TrainerWorkout(day: day, kind: .vo2max, title: "VO2 10 km", totalMeters: 10_000, steps: [
            TrainerStep(kind: .work, repeats: 5, meters: 1_000, restSeconds: 150, paceLow: 224, paceHigh: 228),
            TrainerStep(kind: .cooldown, meters: 1_000, paceLow: 318, paceHigh: 332),
        ], rationale: "")

        let withMax = TrainerSendBuilder.runSteps(workout, thresholdHeartRate: 172, maxHeartRate: 190)
        let withoutMax = TrainerSendBuilder.runSteps(workout, thresholdHeartRate: 172)

        #expect(withMax.first == .repeated(times: 5, steps: [.interval(meters: 1_000, fastest: 224, slowest: 228, heartRate: 175...190), .rest(seconds: 150)]))
        #expect(withoutMax.first == .repeated(times: 5, steps: [.interval(meters: 1_000, fastest: 224, slowest: 228), .rest(seconds: 150)]))
        #expect(withMax.last == .cooldown(meters: 1_000, fastest: 318, slowest: 332, heartRate: 146...154))
    }

    @Test func eachBlockGoesAsOneSeriesWithItsRest() {
        let workout = TrainerWorkout(day: day, kind: .vo2max, title: "VO2", totalMeters: 10_000, steps: [
            TrainerStep(kind: .warmup, meters: 3_000),
            TrainerStep(kind: .work, repeats: 2, meters: 1_000, paceLow: 230, paceHigh: 236),
            TrainerStep(kind: .recovery, meters: 0, restSeconds: 150),
            TrainerStep(kind: .recovery, meters: 0, restSeconds: 150),
            TrainerStep(kind: .work, repeats: 3, meters: 1_000, paceLow: 230, paceHigh: 236),
            TrainerStep(kind: .recovery, repeats: 2, meters: 0, restSeconds: 150),
            TrainerStep(kind: .work, repeats: 6, meters: 100, paceLow: 200, paceHigh: 206),
            TrainerStep(kind: .recovery, repeats: 5, meters: 100),
            TrainerStep(kind: .cooldown, meters: 1_000),
        ], rationale: "")
        let rep = PlannedRunStep.interval(meters: 1_000, fastest: 230, slowest: 236)
        let stride = PlannedRunStep.interval(meters: 100, fastest: 200, slowest: 206)
        #expect(TrainerSendBuilder.runSteps(workout) == [
            .warmup(meters: 3_000),
            .repeated(times: 2, steps: [rep, .rest(seconds: 150)]),
            .repeated(times: 3, steps: [rep, .rest(seconds: 150)]),
            .repeated(times: 6, steps: [stride, .recovery(meters: 100)]),
            .cooldown(meters: 1_000),
        ])
        #expect(!TrainerSendBuilder.runSteps(workout).description.contains("recovery(meters: 0.0)"))
    }

    @Test func stridesGoAsOneSeriesWithTheWalkBackWithoutHeartRate() {
        let workout = TrainerWorkout(day: day, kind: .vo2max, title: "VO2 11 km", totalMeters: 11_000, steps: [
            TrainerStep(kind: .warmup, meters: 3_000),
            TrainerStep(kind: .work, repeats: 4, meters: 100, paceLow: 212, paceHigh: 218, method: .strides),
            TrainerStep(kind: .recovery, repeats: 4, meters: 100, method: .strides),
            TrainerStep(kind: .work, repeats: 5, meters: 1_000, restSeconds: 150, paceLow: 224, paceHigh: 228),
        ], rationale: "")

        let steps = TrainerSendBuilder.runSteps(workout, thresholdHeartRate: 172, maxHeartRate: 190)

        #expect(steps[1] == .repeated(times: 4, steps: [.interval(meters: 100, fastest: 212, slowest: 218), .recovery(meters: 100)]))
        #expect(steps[2] == .repeated(times: 5, steps: [.interval(meters: 1_000, fastest: 224, slowest: 228, heartRate: 175...190), .rest(seconds: 150)]))
    }

    @Test func stridesAtTheEndOfTheEasyRunGoWithoutHeartRate() {
        let workout = TrainerWorkout(day: day, kind: .easy, title: "Rodagem 9 km", totalMeters: 9_000, steps: [
            TrainerStep(kind: .steady, meters: 8_400, paceLow: 295, paceHigh: 310),
            TrainerStep(kind: .work, repeats: 6, meters: 100, paceLow: 212, paceHigh: 218, method: .strides),
            TrainerStep(kind: .recovery, repeats: 5, meters: 0, restSeconds: 60, method: .strides),
        ], rationale: "", variant: .strides)

        let steps = TrainerSendBuilder.runSteps(workout, thresholdHeartRate: 172, maxHeartRate: 190)

        #expect(steps.last == .repeated(times: 6, steps: [.interval(meters: 100, fastest: 212, slowest: 218), .rest(seconds: 60)]))
    }

    @Test func garminNameIsTheWorkoutTitleWithoutPrefix() throws {
        let item = try #require(TrainerSendBuilder.runItem(threshold()))
        let body = try #require(try JSONSerialization.jsonObject(with: item.payload) as? [String: Any])
        #expect(body["workoutName"] as? String == "Limiar 8 × 1 km")
    }

    @Test func easyRunWithoutStepsIsOneInterval() {
        let easy = TrainerWorkout(day: day, kind: .easy, title: "Rodagem 10 km", totalMeters: 10_000, steps: [], paceLow: 295, paceHigh: 310, rationale: "")
        #expect(TrainerSendBuilder.runSteps(easy) == [.interval(meters: 10_000, fastest: 295, slowest: 310)])
    }

    @Test func strengthExercisesCarryGarminKeysAndSides() {
        let exercise = GeneratedExercise(exerciseId: "bulgaro-halteres", name: "Agachamento búlgaro", category: "LUNGE", exerciseName: "DUMBBELL_BULGARIAN_SPLIT_SQUAT", sets: 3, reps: 8, seconds: nil, restSeconds: 60, weight: 12, perSide: true)
        let mapped = TrainerSendBuilder.strengthExercises([exercise])
        #expect(mapped == [PlannedStrengthExercise(description: "Agachamento búlgaro - cada lado", category: "LUNGE", exerciseName: "DUMBBELL_BULGARIAN_SPLIT_SQUAT", sets: 3, reps: 8, seconds: nil, restSeconds: 60, weight: 12)])
    }

    @Test func deletingThePlanTakesFutureRunsAndTrainerStrengthOnly() {
        let records = [
            "run|2026-11-17": TrainerSentRecord(workoutId: 1, signature: "a", day: "2026-11-17", kind: .run),
            "run|2026-11-19": TrainerSentRecord(workoutId: 2, signature: "a", day: "2026-11-19", kind: .run),
            "strength|2026-11-20|x": TrainerSentRecord(workoutId: 3, signature: "a", day: "2026-11-20", kind: .strength),
            "mfit|2026-11-21|9": TrainerSentRecord(workoutId: 4, signature: "a", day: "2026-11-21", kind: .strength),
        ]
        let taken = TrainerSendBuilder.planRecords(records, from: day)
        #expect(taken.map(\.record.workoutId) == [2, 3])
    }

    @Test func labelsThePublishedWeek() {
        let monday = Day(iso: "2026-11-30")!
        #expect(TrainerSendText.windowLabel(first: monday, last: monday.adding(days: 5)) == "Semana no relógio: seg 30/11 a sáb 05/12")
        #expect(TrainerSendText.mfitCaption(count: 2) == "Na semana publicada: 2 treinos")
    }

    @Test func statusComparesSignatures() {
        let item = TrainerSendItem(key: "run|2026-11-18", day: day, kind: .run, title: "Limiar", payload: Data("a".utf8))
        #expect(TrainerSendBuilder.status(item, records: [:]) == .new)
        #expect(TrainerSendBuilder.status(item, records: [item.key: TrainerSentRecord(workoutId: 1, signature: item.signature, day: day.iso, kind: .run)]) == .current)
        #expect(TrainerSendBuilder.status(item, records: [item.key: TrainerSentRecord(workoutId: 1, signature: "x", day: day.iso, kind: .run)]) == .changed)
    }

    @Test func staleOnlyListsRecordsTheAppCreatedInTheWindow() {
        let records: [String: TrainerSentRecord] = [
            "run|2026-11-18": TrainerSentRecord(workoutId: 1, signature: "a", day: "2026-11-18", kind: .run),
            "strength|2026-11-19|x": TrainerSentRecord(workoutId: 2, signature: "b", day: "2026-11-19", kind: .strength),
            "run|2026-12-30": TrainerSentRecord(workoutId: 3, signature: "c", day: "2026-12-30", kind: .run),
        ]
        let stale = TrainerSendBuilder.stale(records: records, current: ["run|2026-11-18"], kinds: [.run, .strength], from: day, through: day.adding(days: 6))
        #expect(stale.map(\.workoutId) == [2])
    }

    @Test func storeKeepsRecordsAndSettings() {
        let store = TrainerSendStore(defaults: UserDefaults(suiteName: "send-\(UUID())")!)
        store.record(TrainerSentRecord(workoutId: 9, signature: "s", day: "2026-11-18", kind: .strength), key: "k")
        var settings = store.settings()
        settings.auto = .strength
        store.save(settings)
        #expect(store.records()["k"]?.workoutId == 9)
        #expect(store.settings().auto == .strength)
        #expect(store.settings().runFromTrainer == false)
        store.remove(key: "k")
        #expect(store.records().isEmpty)
    }
}

@Suite struct TrainerSendDifferenceTests {
    private let day = Day(iso: "2026-11-18")!

    private func item(_ payload: String, content: String = "c", rank: Int = 0, lastRun: Double? = nil, device: String = "a") -> TrainerSendItem {
        var item = TrainerSendItem(key: "k", day: day, kind: .strength, title: "Força", payload: Data(payload.utf8))
        let basis = TrainerSendBasis(rank: rank, lastRun: lastRun.map { Date(timeIntervalSince1970: $0) })
        item.source = TrainerSendSource(content: content, basis: basis, device: device)
        return item
    }

    private func difference(_ item: TrainerSendItem, sent: TrainerSendItem) -> TrainerSendDifference {
        TrainerSendBuilder.difference(item, record: TrainerSentRecord(
            workoutId: 1, signature: sent.signature, day: day.iso, kind: .strength, source: sent.source
        ))
    }

    @Test func onlyNewerDataReplacesWhatAnotherDeviceSent() {
        let sent = item("x", lastRun: 100)

        #expect(difference(item("y", lastRun: 50, device: "b"), sent: sent) == .none)
        #expect(difference(item("y", lastRun: nil, device: "b"), sent: sent) == .none)
        #expect(difference(item("y", lastRun: 100, device: "b"), sent: sent) == .none)
        #expect(difference(item("y", lastRun: 100), sent: sent) == .localData)
        #expect(difference(item("y", lastRun: 200, device: "b"), sent: sent) == .localData)
    }

    @Test func strengthWithReadinessIsNotReplacedByOneWithout() {
        let sent = item("x", rank: TrainerSendConstants.readinessRank)

        #expect(difference(item("y", device: "b"), sent: sent) == .none)
        #expect(difference(item("y"), sent: sent) == .none)
        #expect(difference(sent, sent: item("y", device: "b")) == .localData)
    }

    @Test func planChangeIgnoresTheAgeOfTheData() {
        #expect(difference(item("y", content: "d", lastRun: 50, device: "b"), sent: item("x", lastRun: 100)) == .content)
    }

    @Test func recordWithoutSourceIsUnknown() {
        let record = TrainerSentRecord(workoutId: 1, signature: "antiga", day: day.iso, kind: .strength)

        #expect(TrainerSendBuilder.difference(item("y"), record: record) == .unknown)
        #expect(TrainerSendBuilder.status(item("y"), records: ["k": record]) == .changed)
    }
}

@MainActor @Suite struct TrainerSenderTests {
    private struct Failure: Error {}
    private let day = Day(iso: "2026-11-18")!

    private func item(_ text: String) -> TrainerSendItem {
        TrainerSendItem(key: "strength|2026-11-18|a", day: day, kind: .strength, title: "Mobilidade", payload: Data(text.utf8))
    }

    @Test func keepsTheRecordWhenRemovingAStaleWorkoutFails() async {
        let store = TrainerSendStore(defaults: UserDefaults(suiteName: "sender-\(UUID())")!)
        let record = TrainerSentRecord(workoutId: 10, signature: "x", day: "2026-11-19", kind: .strength)
        store.record(record, key: "old")
        let result = await TrainerSender.send([], stale: [(key: "old", record: record)], store: store, create: { _ in 1 }, remove: { _ in throw Failure() })
        #expect(result.failed == 1 && result.sent == 0 && result.removed == 0)
        #expect(result.firstError?.hasPrefix("erro no envio") == true)
        #expect(store.records()["old"] == record)
    }

    @Test func explainsGarminFailures() {
        #expect(TrainerSendText.errorReason(GarminAccountError.sessionExpired) == "a sessão do Garmin venceu, conecte de novo em Mais › Garmin")
        #expect(TrainerSendText.errorReason(GarminAccountError.rateLimited) == "o Garmin limitou os envios, tente de novo em alguns minutos")
        #expect(TrainerSendText.errorReason(GarminAccountError.unexpectedResponse(status: 400)) == "o Garmin recusou (código 400)")
    }

    @Test func keepsTheOldVersionWhenCreatingFails() async {
        let store = TrainerSendStore(defaults: UserDefaults(suiteName: "sender-\(UUID())")!)
        let changed = item("novo")
        let previous = TrainerSentRecord(workoutId: 10, signature: "antigo", day: day.iso, kind: .strength)
        store.record(previous, key: changed.key)
        var removed: [Int64] = []
        let result = await TrainerSender.send([changed], stale: [], store: store, create: { _ in throw Failure() }, remove: { removed.append($0) })
        #expect(removed.isEmpty)
        #expect(result.failed == 1 && result.sent == 0)
        #expect(store.records()[changed.key] == previous)
    }

    @Test func createsTheNewVersionBeforeRemovingTheOld() async {
        let store = TrainerSendStore(defaults: UserDefaults(suiteName: "sender-\(UUID())")!)
        let changed = item("novo")
        store.record(TrainerSentRecord(workoutId: 10, signature: "antigo", day: day.iso, kind: .strength), key: changed.key)
        var calls: [String] = []
        let result = await TrainerSender.send(
            [changed], stale: [], store: store, create: { _ in calls.append("create"); return 20 }, remove: { calls.append("remove \($0)") }
        )
        #expect(calls == ["create", "remove 10"])
        #expect(result == TrainerSendResult(sent: 1, removed: 0, failed: 0))
        #expect(store.records()[changed.key]?.workoutId == 20)
        #expect(store.orphans().isEmpty)
    }

    @Test func oldVersionThatFailsToBeRemovedBecomesOrphan() async {
        let store = TrainerSendStore(defaults: UserDefaults(suiteName: "sender-\(UUID())")!)
        let changed = item("novo")
        store.record(TrainerSentRecord(workoutId: 10, signature: "antigo", day: day.iso, kind: .strength), key: changed.key)
        let result = await TrainerSender.send([changed], stale: [], store: store, create: { _ in 20 }, remove: { _ in throw Failure() })
        #expect(result == TrainerSendResult(sent: 1, removed: 0, failed: 0))
        #expect(store.records()[changed.key]?.workoutId == 20)
        #expect(store.orphans() == [10])
    }
}

@Suite struct TrainerSendCourseTests {
    private let day = Day(iso: "2026-12-05")!

    private var course: SavedCourse {
        let points = (0...100).map { index -> CoursePoint in
            let fraction = Double(index) / 100
            let altitude = fraction < 0.5 ? 10 + fraction * 300 : 10 + (1 - fraction) * 300
            return CoursePoint(lat: -23 + fraction * 10_000 / 111_000, lon: -46, alt: altitude)
        }
        return SavedCourse(id: "orla", name: "Orla", garminCourseId: 1, origin: .garmin, kind: .loop, meters: 10_000, gain: 150, points: points)
    }

    private var long: TrainerWorkout {
        TrainerWorkout(
            day: day, kind: .long, title: "Longão 20 km", totalMeters: 20_000,
            steps: [TrainerStep(kind: .steady, meters: 20_000, paceLow: 290, paceHigh: 304)], rationale: ""
        )
    }

    private var resolved: ResolvedCourse { ResolvedCourse(course: course, source: .type(.long), route: CourseResolver.route(course, meters: 20_000)) }

    @Test func coursedLongGoesAsStepsPerSegmentWithHeartRate() {
        let item = TrainerSendBuilder.runItem(long, thresholdHeartRate: 172, course: resolved)
        let intervals = item?.runSteps.compactMap { step -> (Double, Double?, ClosedRange<Int>?)? in
            if case let .interval(meters, fastest, _, heartRate) = step { return (meters, fastest, heartRate) }
            return nil
        } ?? []

        #expect(intervals.count > 2)
        #expect(abs(intervals.reduce(0) { $0 + $1.0 } - 20_000) < 1)
        #expect(intervals.contains { ($0.1 ?? 0) > 290 })
        #expect(intervals.allSatisfy { $0.2 != nil })
        #expect(item?.courseId == "orla")
        #expect(item?.courseTargets?.targets.count == intervals.count)
        #expect(abs((item?.courseTargets?.targets.last?.endMeters ?? 0) - 20_000) < 1)
        #expect(TrainerSendBuilder.runItem(long)?.courseTargets == nil)
    }

    @Test func signatureChangesWithTheCourse() {
        let plain = TrainerSendBuilder.runItem(long)
        let coursed = TrainerSendBuilder.runItem(long, course: resolved)
        var renamed = coursed
        renamed?.courseId = "outro"

        #expect(plain?.courseId == nil)
        #expect(plain?.signature != coursed?.signature)
        #expect(coursed?.signature != renamed?.signature)
    }

    @Test func cutCourseIsSentOnce() throws {
        let workout = TrainerWorkout(
            day: day, kind: .long, title: "Longão 8 km", totalMeters: 8_000,
            steps: [TrainerStep(kind: .steady, meters: 8_000, paceLow: 290, paceHigh: 304)], rationale: ""
        )
        let whole = CourseRouteFixtures.course(meters: 18_210)
        var uncut = CourseRouteFixtures.course(meters: 8_000)
        uncut.id = whole.id
        let old = try #require(TrainerSendBuilder.runItem(workout, course: ResolvedCourse(
            course: uncut, source: .type(.long), route: CourseResolver.route(uncut, meters: 8_000)
        )))
        let new = try #require(TrainerSendBuilder.runItem(workout, course: ResolvedCourse(
            course: whole, source: .type(.long), route: CourseResolver.route(whole, meters: 8_000)
        )))
        let store = TrainerSendStore(defaults: try #require(UserDefaults(suiteName: "corte-\(UUID())")))

        store.record(TrainerSentRecord(workoutId: 1, signature: old.signature, day: day.iso, kind: .run), key: new.key)
        #expect(old.courseTargets?.targets.allSatisfy { $0.leg == nil } == true)
        #expect(new.courseTargets?.targets.contains { $0.leg == .back } == true)
        #expect(TrainerSendBuilder.status(new, records: store.records()) == .changed)

        store.record(TrainerSentRecord(workoutId: 2, signature: new.signature, day: day.iso, kind: .run), key: new.key)
        #expect(TrainerSendBuilder.status(new, records: store.records()) == .current)
    }

    @Test func raceIgnoresTheCourse() {
        var race = long
        race.kind = .race

        let item = TrainerSendBuilder.runItem(race, course: resolved)

        #expect(item == nil || item?.courseId == nil)
    }

    @Test func weeklyEmailStillReadsThePlanSteps() {
        let runs = WeeklyEmailNextBuilder.runs([long], from: day.weekStart, thresholdHeartRate: 172, maxHeartRate: nil)

        #expect(runs.count == 1)
        #expect(!runs[0].steps.isEmpty)
    }

    @Test(arguments: [2, 3])
    func longWithBlocksSendsTheSameDistanceThePlanShows(repeats: Int) {
        let work = Double(repeats) * 3_000 + Double(repeats - 1) * 1_000
        let workout = TrainerWorkout(day: day, kind: .long, title: "Longão 20 km", totalMeters: 20_000, steps: [
            TrainerStep(kind: .steady, meters: 20_000 - work),
            TrainerStep(kind: .work, repeats: repeats, meters: 3_000),
            TrainerStep(kind: .recovery, repeats: repeats - 1, meters: 1_000),
        ], rationale: "", variant: .marathonBlocksLong)

        let steps = TrainerSendBuilder.runSteps(workout)

        #expect(Self.meters(steps) == workout.totalMeters)
        #expect(steps.last == .interval(meters: 3_000, fastest: nil, slowest: nil))
    }

    private static func meters(_ steps: [PlannedRunStep]) -> Double {
        steps.reduce(0) { total, step in
            switch step {
            case .warmup(let meters, _, _, _), .cooldown(let meters, _, _, _), .interval(let meters, _, _, _): total + meters
            case .recovery(let meters, _, _): total + meters
            case .rest: total
            case .repeated(let times, let steps): total + Double(times) * Self.meters(steps)
            }
        }
    }
}
