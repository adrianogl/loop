import FITReader
import Foundation
import GarminAPI
import Insights
import Storage
import Testing
import LoopCore
import WorkoutAnalysis
@testable import loop

@Suite struct PlannedBriefingTests {
    private static let today = Day(iso: "2026-11-13")!

    private static let long = PlannedWorkout(
        id: 1, day: "2026-11-14", title: "Corrida Longo sáb 14/11", estimatedSeconds: 5_400, estimatedMeters: 20_000,
        steps: [PlannedStep(kind: .other, meters: 20_000, target: .pace(fastest: 264, slowest: 280))]
    )

    private static let intervals = PlannedWorkout(
        id: 2, day: "2026-11-17", title: "Intervalado ter 17/11", estimatedSeconds: 3_300, estimatedMeters: 12_000,
        steps: [
            PlannedStep(kind: .warmup, seconds: 900),
            PlannedStep(kind: .other, repeats: 9, children: [
                PlannedStep(kind: .active, meters: 1_000, target: .pace(fastest: 211, slowest: 224)),
                PlannedStep(kind: .recovery, seconds: 120),
            ]),
            PlannedStep(kind: .cooldown, seconds: 600),
        ]
    )

    private static let similar = [
        SimilarRun(day: Day(iso: "2026-11-08")!, kilometers: 18, paceSecondsPerKm: 278, averageHeartRate: 162, maxHeartRate: 176, aerobicEffect: 3.8, load: 205, fadeSecondsPerKm: 9),
        SimilarRun(day: Day(iso: "2026-11-01")!, kilometers: 16, paceSecondsPerKm: 281, averageHeartRate: 158, maxHeartRate: 172, aerobicEffect: 3.5, load: 190, fadeSecondsPerKm: 3),
    ]

    private static func input(
        _ plan: PlannedWorkout,
        similar: [SimilarRun] = PlannedBriefingTests.similar,
        readiness: Int? = 74,
        completed: CompletedCheck? = nil,
        goals: [GoalSnapshot] = [],
        daysSinceHard: Int = 4,
        raceDays: Int = 45
    ) -> BriefingInput {
        BriefingInput(
            plan: plan, today: today, similar: similar, readiness: readiness,
            weekDoneKm: 31, weekPlannedKm: 51, weekGoalKm: 45, daysSinceHard: daysSinceHard,
            race: PlannedRaceContext(name: "Meia", days: raceDays, longestKilometers: 18, longTargetKilometers: 19),
            course: nil, completed: completed, goals: goals
        )
    }

    private static func longGoal(runs: [LongRunCheck]) -> GoalSnapshot {
        GoalSnapshot(
            id: UUID(), kind: .continuousLong, distanceKm: 18, targetSeconds: nil, deadline: nil, paceSecondsPerKm: 300,
            progress: .continuousLong(LongGoalProgress(runs: runs, metCount: 0, bestContinuousKm: nil, achievedOn: nil))
        )
    }

    private static func timeGoal(distanceKm: Double, seconds: Double) -> GoalSnapshot {
        GoalSnapshot(
            id: UUID(), kind: .time, distanceKm: distanceKm, targetSeconds: seconds, deadline: nil, paceSecondsPerKm: nil,
            progress: .time(TimeGoalProgress(todaySeconds: nil, gapSeconds: nil, achievedOn: nil))
        )
    }

    private static func check(_ iso: String, pauses: [RunPause]?) -> LongRunCheck {
        LongRunCheck(activityId: 1, day: Day(iso: iso)!, distanceKm: 18, longestContinuousKm: nil, pauses: pauses, paceSecondsPerKm: 290, met: nil)
    }

    @Test func stridesShowAsOneStepAndDoNotBecomeTheReps() {
        var plan = Self.intervals
        plan.steps.insert(PlannedStep(kind: .other, repeats: 4, children: [
            PlannedStep(kind: .active, meters: 100, target: .pace(fastest: 200, slowest: 206)),
            PlannedStep(kind: .recovery, meters: 100),
        ]), at: 1)
        let briefing = PlannedBriefingBuilder.briefing(Self.input(plan))

        #expect(briefing.phases[1].when == "Strides 4 × 100 m")
        #expect(briefing.phases[1].title == "volta andando até o início · 3:20–3:26/km")
        #expect(briefing.phases[1].detail == TodayConstants.stridesNote)
        #expect(briefing.reps == PlannedBriefingBuilder.briefing(Self.input(Self.intervals)).reps)
        #expect(PlannedBriefingBuilder.paceTarget(plan)?.fast == 211)
    }

    @Test func longGoalPointsToLastPauseOfLatestRun() {
        let goal = Self.longGoal(runs: [
            Self.check("2026-11-01", pauses: [RunPause(startMeters: 4_000, seconds: 20)]),
            Self.check("2026-11-08", pauses: [RunPause(startMeters: 6_000, seconds: 10), RunPause(startMeters: 12_300, seconds: 35)]),
        ])
        let item = PlannedBriefingBuilder.briefing(Self.input(Self.long, goals: [goal])).attention.first { $0.title == "Meta sem pausas" }

        #expect(item?.detail == "No longão de 8 de nov. você parou no km 12,3 por 35 s. Tome água ou gel antes desse km para não parar.")
        #expect(item?.tone == .warn)
    }

    @Test func longGoalSaysWhenLastRunHadNoPauses() {
        let goal = Self.longGoal(runs: [Self.check("2026-11-08", pauses: [])])
        let item = PlannedBriefingBuilder.briefing(Self.input(Self.long, goals: [goal])).attention.first { $0.title == "Meta sem pausas" }

        #expect(item?.detail == "O último longão (8 de nov.) foi sem pausas. Repita o ritmo e a hidratação.")
        #expect(item?.tone == .good)
    }

    @Test func longGoalWithoutHistoryStatesTarget() {
        let goal = Self.longGoal(runs: [Self.check("2026-11-08", pauses: nil)])
        let item = PlannedBriefingBuilder.briefing(Self.input(Self.long, goals: [goal])).attention.first { $0.title == "Meta sem pausas" }

        #expect(item?.detail == "A meta é 18 km sem pausas a 5:00/km. Ainda não há longão com dado de pausas.")
    }

    @Test func longGoalIsIgnoredOutsideLongRuns() {
        let goal = Self.longGoal(runs: [])
        let briefing = PlannedBriefingBuilder.briefing(Self.input(Self.intervals, goals: [goal]))

        #expect(!briefing.attention.contains { $0.title == "Meta sem pausas" })
    }

    @Test func timeGoalShowsPaceNextToTarget() {
        let goal = Self.timeGoal(distanceKm: 5, seconds: 1_050)
        let briefing = PlannedBriefingBuilder.briefing(Self.input(Self.intervals, goals: [goal]))

        #expect(briefing.stats.contains(BriefingStat(value: "3:30", label: "pace da meta de 5 km")))
        #expect(briefing.tags.contains(BriefingTag(text: "Alvo 8 s/km mais lento que a meta", tone: .info)))
    }

    @Test func timeGoalOnlyForFiveAndTenKilometers() {
        let goal = Self.timeGoal(distanceKm: 21.1, seconds: 6_000)
        let briefing = PlannedBriefingBuilder.briefing(Self.input(Self.intervals, goals: [goal]))

        #expect(!briefing.stats.contains { $0.label.hasPrefix("pace da meta") })
    }

    @Test func easyRunWithStridesStaysAnEasyRun() {
        let plan = PlannedWorkout(
            id: 3, day: "2026-12-21", title: "Rodagem 11 km", estimatedSeconds: 3_540, estimatedMeters: 11_000,
            steps: [
                PlannedStep(kind: .other, meters: 10_400, target: .pace(fastest: 290, slowest: 304)),
                PlannedStep(kind: .other, repeats: 6, children: [
                    PlannedStep(kind: .active, meters: 100, target: .pace(fastest: 220, slowest: 226)),
                    PlannedStep(kind: .rest, seconds: 60),
                ]),
            ]
        )
        let briefing = PlannedBriefingBuilder.briefing(Self.input(plan))

        #expect(briefing.kind == .easy)
        #expect(briefing.reps.isEmpty)
        #expect(briefing.summary.hasPrefix(PlannedBriefingConstants.summaryEasy))
        #expect(briefing.summary.contains("6 × 100 m no fim são acelerações"))
        #expect(PlannedBriefingBuilder.paceTarget(plan)?.fast == 290)
    }

    @Test func classifiesPlans() {
        #expect(PlannedBriefingBuilder.kind(Self.long) == .long)
        #expect(PlannedBriefingBuilder.kind(Self.intervals) == .intervals)
        #expect(PlannedBriefingBuilder.similarityKey("Corrida Longo sáb 14/11") == "corrida longo")
        #expect(PlannedBriefingBuilder.similarityKey("Corrida Longo sáb 07/11") == PlannedBriefingBuilder.similarityKey("Corrida Longo sáb 14/11"))
    }

    @Test func longRunBriefingUsesTargetHistoryAndRace() {
        let briefing = PlannedBriefingBuilder.briefing(Self.input(Self.long))

        #expect(briefing.stats.map(\.value) == ["20 km", "4:24–4:40", "1h28–1h34", "~198"])
        #expect(briefing.summary.contains("o mais longo do bloco"))
        #expect(briefing.summary.contains("Pela sua prontidão de hoje (74)"))
        #expect(briefing.phases.map(\.when) == ["km 0–2", "km 2–16", "km 16–20"])
        #expect(briefing.phases[1].detail.contains("Mire 4:32/km"))
        #expect(briefing.phases[1].detail.contains("162 bpm"))
        #expect(briefing.expectations.first?.value == "158–162")
        #expect(briefing.progression?.hasPrefix("Comece perto de 4:50/km e chegue em 4:40/km") == true)
        #expect(briefing.progression?.hasSuffix("A FC média deve ficar entre 158 e 162.") == true)
        #expect(PlannedBriefingBuilder.briefing(Self.input(Self.intervals, similar: [])).progression == "Comece em 3:41, faça o meio em 3:38 e termine em 3:34.")
        #expect(briefing.attention.map(\.title).contains("Queda de ritmo no fim"))
        #expect(briefing.planB.first?.detail == "Faça 14 km em Z2, a 5:10/km.")
        #expect(briefing.raceNote?.contains("fica cumprido") == true)
        #expect(!briefing.carry.contains { $0.contains("gel") })
        #expect(briefing.watchTip == "FC até 162 · Mire 4:32/km")
        var fueled = Self.input(Self.long)
        fueled.gel = GelPlanner.plan(GelPlanInput(meters: 20_000, seconds: 20 * 272, isLong: true))
        #expect(PlannedBriefingBuilder.briefing(fueled).watchTip == "FC até 162 · gel no km 7")
    }

    @Test func paceDropShowsOnlyInTheAttentionSection() {
        let dropped = PlannedBriefingBuilder.briefing(Self.input(Self.long))
        #expect(dropped.attention.contains { $0.title == PlannedBriefingConstants.attentionFadeTitle })
        #expect(dropped.previousNote == nil)

        let steady = PlannedBriefingBuilder.briefing(Self.input(Self.long, similar: [Self.similar[1]]))
        #expect(!steady.attention.contains { $0.title == PlannedBriefingConstants.attentionFadeTitle })
        #expect(steady.previousNote == PlannedBriefingConstants.previousNoteSteady)
    }

    @Test func intervalsGetTargetPerRepGroup() {
        let briefing = PlannedBriefingBuilder.briefing(Self.input(Self.intervals))

        #expect(briefing.reps.map(\.label) == ["1º e 2º", "3º a 6º", "7º a 9º"])
        #expect(briefing.reps.map(\.pace) == ["3:41", "3:38", "3:34"])
        #expect(briefing.reps.first?.heartRate == "até 166")
        #expect(briefing.progression == "Comece em 3:41, faça o meio em 3:38 e termine em 3:34. A FC deve subir de 166 para 170 no meio e chegar perto de 174.")
        #expect(briefing.summary.hasPrefix("Intervalado de 9 × 1000 m."))
        #expect(briefing.planB.first?.detail == "Faça 6 tiros em vez de 9, no mesmo alvo.")
    }

    @Test func easyRunPlanBTalksAboutNoHardBlocks() {
        let briefing = PlannedRunFixtures.briefing(PlannedRunFixtures.easy)
        #expect(briefing.planB.first?.detail == "Encurte a corrida e vá mais leve, ou descanse.")
    }

    private static func intervalPlan(count: Int, step: PlannedStep) -> PlannedWorkout {
        PlannedWorkout(
            id: 3, day: "2026-11-17", title: "Intervalado", estimatedSeconds: 3_000, estimatedMeters: 8_000,
            steps: [
                PlannedStep(kind: .warmup, meters: 1_000),
                PlannedStep(kind: .other, repeats: count, children: [step, PlannedStep(kind: .rest, seconds: 120)]),
                PlannedStep(kind: .cooldown, meters: 1_000),
            ]
        )
    }

    @Test func similarRunIsComparableOnlyInThePlannedBlockFormat() {
        let done = WorkoutDetailFixtures.run(id: 1, meters: 5_900, workoutName: "Intervalado", structure: WorkoutDetailFixtures.intervalStructure())
        let free = WorkoutDetailFixtures.run(id: 2, meters: 8_000, workoutName: "Intervalado")
        let kilometers = Self.intervalPlan(count: 4, step: PlannedStep(kind: .active, meters: 1_000))
        let short = Self.intervalPlan(count: 12, step: PlannedStep(kind: .active, meters: 400))
        let timed = Self.intervalPlan(count: 4, step: PlannedStep(kind: .active, seconds: 250, target: .pace(fastest: 240, slowest: 260)))

        #expect(PlannedBriefingLoader.similar(kilometers, runs: [done, free]).map(\.isHeartRateComparable) == [true, false])
        #expect(PlannedBriefingLoader.similar(short, runs: [done]).map(\.isHeartRateComparable) == [false])
        #expect(PlannedBriefingLoader.similar(timed, runs: [done]).map(\.isHeartRateComparable) == [true])
    }

    @Test func freeRunStaysComparableWithAContinuousPlan() {
        let free = WorkoutDetailFixtures.run(id: 1, meters: 18_000, workoutName: "Corrida Longo")

        #expect(PlannedBriefingLoader.similar(Self.long, runs: [free]).map(\.isHeartRateComparable) == [true])
    }

    @Test func briefingHeartRateIgnoresRunsInAnotherFormat() {
        var runs = Self.similar
        runs[0].isHeartRateComparable = false
        let partial = PlannedBriefingBuilder.briefing(Self.input(Self.intervals, similar: runs))
        runs[1].isHeartRateComparable = false
        let none = PlannedBriefingBuilder.briefing(Self.input(Self.intervals, similar: runs))

        #expect(partial.expectations.first?.value == "155–161")
        #expect(partial.reps.first?.heartRate == "até 164")
        #expect(!none.expectations.contains { $0.label == PlannedBriefingConstants.expectHeart })
        #expect(none.reps.allSatisfy { $0.heartRate == nil })
        #expect(none.previous.count == 2)
    }

    @Test func lowReadinessLeadsWithWarning() {
        let briefing = PlannedBriefingBuilder.briefing(Self.input(Self.long, readiness: 42))

        #expect(briefing.attention.first?.title == "Prontidão baixa")
        #expect(briefing.tags.first?.tone == .bad)
    }

    @Test func comparisonChecksPlanAgainstDone() {
        let done = CompletedCheck(kilometers: 20.1, paceSecondsPerKm: 273, averageHeartRate: 163, fadeSecondsPerKm: 6.5)

        let briefing = PlannedBriefingBuilder.briefing(Self.input(Self.long, completed: done))

        #expect(briefing.comparison.map(\.ok) == [true, true, true, false])
        #expect(briefing.comparisonNote == "Parte do plano ficou fora do alvo.")
    }

    @Test func comparisonNamesTheBlocksForBlockWorkouts() {
        let done = CompletedCheck(kilometers: 9.2, paceSecondsPerKm: 247, averageHeartRate: 168, fadeSecondsPerKm: 2, isBlocks: true)

        let labels = PlannedBriefingBuilder.briefing(Self.input(Self.intervals, completed: done)).comparison.map(\.label)

        #expect(labels.contains("Pace nos blocos"))
        #expect(labels.contains("Fim do último bloco"))
        #expect(!labels.contains("Fim do treino"))
    }

    @Test func courseFinderPrefersFewerLaps() {
        let courses = [
            GarminCourseSummary(id: 1, name: "Lagoa", meters: 9_900, elevationGain: 42),
            GarminCourseSummary(id: 2, name: "Avenida", meters: 5_000, elevationGain: 10),
            GarminCourseSummary(id: 3, name: "Serra", meters: 30_000, elevationGain: 600),
        ]

        let pick = PlannedCourseFinder.best(courses, plannedMeters: 20_000)

        #expect(pick?.course.name == "Lagoa")
        #expect(pick?.laps == 2)
        #expect(PlannedCourseFinder.best(courses, plannedMeters: 50_000) == nil)
    }

    @Test func fadeComparesLastFifthWithMiddleIgnoringStops() {
        var samples = (0...200).map { index -> FITSample in
            let meters = Double(index) * 50
            return FITSample(t: Double(index) * 15, speed: meters <= 8_000 ? 1_000.0 / 300 : 1_000.0 / 310, distance: meters)
        }
        samples += (0..<60).map { FITSample(t: 3_100 + Double($0) * 5, speed: 0.3, distance: 10_000 + Double($0)) }

        let fade = PlannedBriefingLoader.fade(samples)

        #expect(abs((fade ?? 0) - 10) < 0.5)
    }

    @Test func plannedChatContextCarriesStepsPreviousRunsAndWeek() {
        let input = Self.input(Self.intervals)
        let briefing = PlannedBriefingBuilder.briefing(input)

        let context = PlannedChatContextBuilder.context(title: Self.intervals.title, dateText: "terça, 17 de novembro", input: input, briefing: briefing)

        #expect(context.copy.factsHeader == WorkoutChatConstants.plannedCopy.factsHeader)
        #expect(context.facts.hasPrefix("Intervalado ter 17/11, terça, 17 de novembro."))
        #expect(context.blockLines.count == briefing.phases.count)
        #expect(context.similarLines.first == "8 de nov.: 18,0 km, pace 4:38/km, FC média 162 bpm, ritmo caiu 9 s/km no fim")
        #expect(context.dayLine == "prontidão de hoje 74; semana com 31,0 km feitos de 51,0 km planejados, meta de 45 km; 4 dias desde o último treino forte; prova Meia em 45 dias.")
        #expect(context.suggestions == WorkoutChatConstants.suggestionsPlannedIntervals)
    }

    @Test
    func raceDayHasNoLongRunNote() throws {
        let day = try #require(Day(iso: Self.long.day))

        #expect(PlannedBriefingBuilder.briefing(Self.input(Self.long, raceDays: Self.today.days(until: day))).raceNote == nil)
        #expect(PlannedBriefingBuilder.briefing(Self.input(Self.long)).raceNote != nil)
    }

    @Test
    func hardWorkoutOnTheDayBeforeIsNamed() {
        let briefing = PlannedBriefingBuilder.briefing(Self.input(Self.intervals, daysSinceHard: 1))

        #expect(briefing.attention.contains { $0.detail.hasPrefix("O último treino forte foi na véspera.") })
    }

    @Test
    func expectedNumbersComeFromSimilarRunsAndTheGoal() throws {
        let goal = Self.timeGoal(distanceKm: 10, seconds: 2_100)
        let expected = try #require(PlannedBriefingBuilder.briefing(Self.input(Self.intervals, goals: [goal])).expected)

        #expect(expected.rows.map(\.value) == ["3,5–3,8", "24–36 h", "198", "3:30"])
        #expect(expected.goalNote == "Este treino é 8 s/km mais lento que a meta.")
        #expect(PlannedBriefingBuilder.briefing(Self.input(Self.intervals, similar: [])).expected == nil)
    }
}
