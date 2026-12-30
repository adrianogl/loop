import Foundation
import GarminAPI
import Insights
import LoopCore
import Metrics
import Storage
import Testing
import WorkoutAnalysis
@testable import loop

@MainActor
@Suite struct ChatResponderTests {
    private typealias F = DetailedNarrativeFixtures
    private typealias G = GeminiFixtures

    private func context(_ sharing: ChatSharing) -> WorkoutChatContext {
        WorkoutChatContext(title: "Treino", facts: "Fato local.", blockLines: [], similarLines: [], dayLine: "HRV 50 ms", suggestions: [], sharing: sharing)
    }

    private func responder(_ server: FakeSyncServer, sharing: ChatSharing, records: [ActivityRecord] = [], id: Int64 = 1, hasApple: Bool = true, key: String? = G.key) throws -> ChatResponder {
        ChatResponder(
            context: context(sharing), activityId: id, gemini: G.model(server, key: key), container: try F.container(records), watch: .garmin,
            apple: { _, _ in ChatMessage(role: .assistant, text: "Da Apple.", source: .apple) }, isAppleAvailable: hasApple
        )
    }

    private let facts = ChatSharing.facts([SharedFact(text: "Pace médio: 5:00/km.")])

    @Test func geminiAnswersWithLowThinkingAndAShortOutput() async throws {
        let server = FakeSyncServer([G.route: [G.reply(#"{"answer":"Você correu a 5:00/km."}"#)]])
        let responder = try responder(server, sharing: facts)
        let shared = try #require(await responder.sharedFacts())
        let answer = await responder.answer("Como foi?", facts: shared, history: [])

        let body = try #require(server.bodies(G.route).first)
        #expect(answer.source == .gemini && answer.text == "Você correu a 5:00/km." && !answer.unverified)
        #expect(body.contains(#""thinking_level":"low""#) && body.contains(#""max_output_tokens":4096"#))
        #expect(!body.contains("HRV 50") && !body.contains("Fato local"))
        #expect(responder.gemini?.month[.conversation].count == 1)
    }

    @Test func inventedNumberIsFlagged() async throws {
        let responder = try responder(FakeSyncServer([G.route: [G.reply(#"{"answer":"Você correu a 4:11/km."}"#)]]), sharing: facts)

        #expect(await responder.answer("Como foi?", facts: ["Pace médio: 5:00/km."], history: []).unverified)
    }

    @Test(arguments: [FakeSyncServer.Reply.offline, .status(429, "{}"), .status(401, "{}"), .status(200, #"{"status":"incomplete"}"#)])
    func appleAnswersWhenGeminiFails(reply: FakeSyncServer.Reply) async throws {
        let responder = try responder(FakeSyncServer([G.route: [reply]]), sharing: facts)
        let answer = await responder.answer("Como foi?", facts: ["Pace médio: 5:00/km."], history: [])

        #expect(answer.source == .apple && answer.text == "Da Apple.")
    }

    @Test func withoutBothTheAnswerSaysSo() async throws {
        let responder = try responder(FakeSyncServer(), sharing: facts, hasApple: false, key: nil)

        #expect(responder.source(facts: nil) == nil)
        #expect(await responder.answer("Como foi?", facts: nil, history: []).source == nil)
    }

    @Test func onlyTurnsAnsweredByGeminiAreSentAgain() {
        let history = [
            ChatMessage(role: .user, text: "Dormi mal?"), ChatMessage(role: .assistant, text: "HRV de 40.", source: .apple),
            ChatMessage(role: .user, text: "E o ritmo?"), ChatMessage(role: .assistant, text: "Bom.", source: .gemini),
            ChatMessage(role: .user, text: "Antiga?"), ChatMessage(role: .assistant, text: "Sem origem."),
        ]

        #expect(GeminiChatPrompt.turns(history) == [ChatTurn(question: "E o ritmo?", answer: "Bom.")])
    }

    @Test func privateRunsKeepTheConversationOnTheDevice() async throws {
        let since = Day(iso: DetailedNarrativeFixtures.record(F.easy, name: "a").localDay ?? "")?.adding(days: -30)
        let sharing = ChatSharing.facts([SharedFact(text: "a", history: [.runs(since: try #require(since))])])
        func strava() -> ActivityRecord { F.record(F.easy, name: "Corrida", id: StravaActivityId.make(1_000), daysAgo: 3) }
        func garmin() -> ActivityRecord { F.record(F.easy, name: "Corrida") }

        #expect(try await responder(FakeSyncServer(), sharing: sharing, records: [garmin(), strava()]).sharedFacts() == nil)
        #expect(try await responder(FakeSyncServer(), sharing: sharing, records: [garmin()]).sharedFacts() == ["a"])
        #expect(try await responder(FakeSyncServer(), sharing: .workout, records: [strava()], id: strava().activityId).sharedFacts() == nil)
        let done = try await responder(FakeSyncServer(), sharing: .workout, records: [garmin()], id: garmin().activityId).sharedFacts()
        #expect(done?.contains("Distância total: 10,0 km.") == true)
    }

    @Test func sharedFactsLeaveOutNamesDatesAndTheNight() throws {
        let day = Day(iso: "2026-11-08")!
        let info = RaceInfo(id: UUID(), name: "Corrida Exemplo", day: day, distance: 10_000, goalSeconds: 2_400, priority: .a, city: "Cidade Exemplo", startTime: "6h")
        let checklist = [
            ChecklistItem(kind: .hrv, title: "HRV", detail: "50 ms", status: .ok), ChecklistItem(kind: .longRun, title: "Longão", detail: "14 km de 16 km", status: .ok),
        ]
        let context = RaceChatContextBuilder.next(
            info: info, today: day.adding(days: -9), outlook: RaceOutlookFacts(today: 2_460, sentence: "Corrida Exemplo está perto."), checklist: checklist,
            blockReading: "Semana de 2/11 com 40 km.", strategy: [KmPlan(index: 0, pace: 240, grade: 0, label: "", manual: false)], block: [], taper: nil, targetText: nil
        )
        guard case let .facts(facts) = context.sharing else { return #expect(Bool(false)) }
        let text = facts.map(\.text).joined(separator: "\n")

        for secret in ["Exemplo", "2/11", "novembro", "HRV", "50 ms"] { #expect(!text.contains(secret), "\(secret)") }
        #expect(text.contains("Longão: 14 km de 16 km.") && text.contains("km 1 4:00") && text.contains("Dias até a prova: 9."))
    }

    private static let today = Day.today(now: DetailedNarrativeFixtures.now)

    private func shared(_ context: WorkoutChatContext, strava: [Int] = [], stress: Int? = 30, watch: WatchKind? = .garmin, hasRuns: Bool = true) async throws -> [String]? {
        let runs = (hasRuns ? [F.record(F.easy, name: "Corrida", daysAgo: 1)] : []) + strava.map { F.record(F.easy, name: "Corrida", id: StravaActivityId.make(Int64(1_000 + $0)), daysAgo: $0) }
        let container = try F.container(runs)
        let daily = DailyRecord(day: Self.today.iso, readinessScore: 41)
        daily.stressAvg = stress
        container.mainContext.insert(daily)
        try container.mainContext.save()
        return await ChatResponder(context: context, activityId: 1, gemini: G.model(FakeSyncServer()), container: container, watch: watch).sharedFacts()
    }

    private func loopLongRun() throws -> WorkoutChatContext {
        let steps = [
            PlannedStep(kind: .other, meters: 6_000, target: .pace(fastest: 300, slowest: 320)),
            PlannedStep(kind: .other, repeats: 2, children: [
                PlannedStep(kind: .other, meters: 4_000, target: .pace(fastest: 270, slowest: 276)),
                PlannedStep(kind: .other, meters: 2_000, target: .pace(fastest: 300, slowest: 320)),
            ]),
        ]
        let plan = PlannedWorkout(id: 0, day: Self.today.iso, title: "Longão 18 km", estimatedSeconds: 5_400, estimatedMeters: 18_000, steps: steps)
        let gel = try #require(GelPlanner.plan(GelPlanInput(meters: 18_000, seconds: 5_400, isLong: true, gramsPerGel: 20)))
        let input = BriefingInput(
            plan: plan, today: Self.today, similar: [], weekDoneKm: 0, weekPlannedKm: 0, weekGoalKm: nil, daysSinceHard: nil, race: nil, course: nil,
            gel: gel, loop: BriefingLoopDay(isLong: true, canChange: true, time: RunTimeRange(fastest: 7_260, slowest: 7_500))
        )
        return PlannedChatContextBuilder.context(title: "Longão", dateText: "hoje", input: input, briefing: PlannedBriefingBuilder.briefing(input))
    }

    @Test func loopLongRunStaysALongRunInTheConversation() async throws {
        let facts = try #require(await shared(loopLongRun()))

        #expect(facts.contains("Tipo: longão.") && !facts.contains("Tipo: tiros."))
        #expect(facts.contains { $0.hasPrefix("Gel sugerido no treino: km ") && $0.contains("20 g") })
        #expect(!facts.contains { $0.localizedStandardContains("avise o treinador") })
    }

    @Test func loopTimeAndGelStayOnTheDeviceWhenThePaceUsesAStravaRun() async throws {
        let facts = try #require(await shared(loopLongRun(), strava: [30]))

        #expect(facts.contains("Tipo: longão."))
        #expect(!facts.contains { $0.contains("Gel sugerido") || $0.contains("2h0") })
    }

    private func planned() -> WorkoutChatContext {
        let plan = PlannedWorkout(
            id: 1, day: Self.today.iso, title: "Longo", estimatedSeconds: 5_400, estimatedMeters: 20_000,
            steps: [PlannedStep(kind: .other, meters: 20_000, target: .pace(fastest: 264, slowest: 280))]
        )
        let similar = [7, 200].map { days in
            SimilarRun(day: Self.today.adding(days: -days), kilometers: 18, paceSecondsPerKm: Double(270 + days), averageHeartRate: 150, maxHeartRate: 170, aerobicEffect: days == 7 ? 3 : 4.2, load: days == 7 ? 200 : 300, fadeSecondsPerKm: 9)
        }
        let input = BriefingInput(
            plan: plan, today: Self.today, similar: similar, readiness: 41, weekDoneKm: 31, weekPlannedKm: 51, weekGoalKm: 45, daysSinceHard: 4,
            race: PlannedRaceContext(name: "Exemplo", days: 45, longestKilometers: 18, longTargetKilometers: 19), course: nil, completed: nil
        )
        return PlannedChatContextBuilder.context(title: "Longo", dateText: "hoje", input: input, briefing: PlannedBriefingBuilder.briefing(input))
    }

    private func mentionsReadiness(_ facts: [String]) -> Bool { facts.contains { $0.contains("41") } }

    @Test func plannedConversationHidesReadinessThatIsNotFromGarmin() async throws {
        let garmin = try #require(await shared(planned()))
        let watch = try #require(await shared(planned(), stress: nil, watch: .appleWatch, hasRuns: false))
        let imported = try #require(await shared(planned(), stress: nil))

        #expect(mentionsReadiness(garmin))
        #expect(!mentionsReadiness(watch) && !mentionsReadiness(imported))
        #expect(watch.contains { $0.contains("20 km") })
    }

    @Test func plannedConversationLeavesOutOnlyWhatUsesTheStravaRun() async throws {
        let facts = try #require(await shared(planned(), strava: [200]))

        #expect(facts.contains { $0.contains("7 dias antes") } && !facts.contains { $0.contains("200 dias antes") })
        #expect(facts.contains { $0.contains("31") })
        let complete = try #require(await shared(planned())).joined(separator: "\n")
        let filtered = facts.joined(separator: "\n")
        #expect(complete.contains("~250") && complete.contains("4,2"))
        #expect(filtered.contains("~200") && !filtered.contains("~250") && !filtered.contains("4,2"))
        let week = try #require(await shared(planned(), strava: [0]))
        #expect(!week.contains { $0.contains("31") || $0.contains("51") } && week.contains { $0.contains("7 dias antes") })
    }

    private func nextRace() -> WorkoutChatContext {
        let info = RaceInfo(id: UUID(), name: "Corrida Exemplo", day: Self.today.adding(days: 20), distance: 10_000, goalSeconds: 2_400, priority: .a, city: nil, startTime: nil)
        let checklist = [
            ChecklistItem(kind: .longRun, title: "Longão", detail: "14 km de 16 km", status: .ok), ChecklistItem(kind: .vo2max, title: "VO2 máx", detail: "52,0", status: .ok),
            ChecklistItem(kind: .raceDayForm, title: "Forma", detail: "+4", status: .ok),
        ]
        return RaceChatContextBuilder.next(
            info: info, today: Self.today, outlook: RaceOutlookFacts(today: 2_460, sentence: "Falta 1 min para a meta."), checklist: checklist, blockReading: "Bloco com 40 km por semana.",
            strategy: [KmPlan(index: 0, pace: 246, grade: 0, label: "", manual: false)], block: [BlockWeek(start: Self.today.weekStart.adding(days: -21), km: 40, projected: false)], taper: nil, targetText: nil
        )
    }

    @Test func raceConversationUsesTheWindowOfEachNumber() async throws {
        let old = try #require(await shared(nextRace(), strava: [200])).joined(separator: "\n")
        let ancient = try #require(await shared(nextRace(), strava: [400])).joined(separator: "\n")

        for local in ["41:00", "Falta 1 min", "4:06", "VO2", "Forma"] { #expect(!old.contains(local), "\(local)") }
        for kept in ["40:00", "14 km de 16 km", "40 km por semana"] { #expect(old.contains(kept), "\(kept)") }
        #expect(ancient.contains("41:00") && ancient.contains("4:06") && !ancient.contains("VO2") && !ancient.contains("Forma"))
    }

    @Test func trainerConversationHidesTheReasonWithReadiness() async throws {
        let workout = TrainerWorkout(
            day: Self.today, kind: .optionalEasy, title: "Leve", totalMeters: 8_000, steps: [], rationale: "Prontidão 41 hoje: rodagem leve no lugar do fartlek."
        )
        let plan = TrainerPlan(
            target: TrainerTarget(kind: .race, name: "Exemplo", date: Self.today.adding(days: 70), distanceMeters: 10_000, goalSeconds: 2_400), structure: [:],
            paces: TrainerPaces(easy: 340, long: 335, threshold: 290, vo2max: 265), weeks: [], workouts: [workout], versions: []
        )
        let sharing = ChatSharedFacts.trainer(plan, facts: ["Plano contínuo."], history: TrainerHistory(runs: []), today: Self.today, upcoming: [workout])

        #expect(mentionsReadiness(try #require(await shared(context(sharing)))))
        #expect(!mentionsReadiness(try #require(await shared(context(sharing), stress: nil, watch: .appleWatch, hasRuns: false))))
    }

    @Test func evolutionConversationUsesTheWindowOfEachNumber() async throws {
        let period = EvolutionChatPeriod(windowStart: Self.today.adding(days: -70), comparison: Self.today.adding(days: -70))
        let cards = [MetricKind.cadence, .monthlyVolume, .vo2max].map { kind in
            MetricCardData(
                kind: kind, stats: MetricStats(current: 50, average: 50, minimum: 50, maximum: 50, change: nil),
                chart: MetricChartData.make(series: MetricSeries(kind: kind, points: [], trend: [], normalBand: nil, stats: MetricStats(current: nil, average: nil, minimum: nil, maximum: nil, change: nil), monthly: [], lastYear: [], reading: ""), markers: [], today: Self.today, compact: true)
            )
        }
        let context = EvolutionChatContextBuilder.context(
            headline: SameEffortHeadline(primary: "Evoluindo.", secondary: "Forma em alta."), indicators: PageTextFixtures.evolution.indicators, outlook: TodaySummary.empty.race, countdownDays: 9, cards: cards,
            records: [], zoneWeeks: [ZoneWeek(start: Self.today.weekStart, seconds: [600, 3_000, 1_200, 300, 0])], period: period, today: Self.today
        )
        let facts = try #require(await shared(context, strava: [80])).joined(separator: "\n")

        for local in ["Evoluindo", "Forma", "Previsão 10 km", "Pace na Z2", "VO2", "Volume mensal", "Cadência"] { #expect(!facts.contains(local), "\(local)") }
        for kept in ["Z2 50 min", "Prova em 9 dias."] { #expect(facts.contains(kept), "\(kept)") }
    }

    @Test func stravaRaceStaysInTheDevice() async throws {
        let summary = CompletedRaceSummary(
            info: PageTextFixtures.info(), resultSeconds: 2_500, resultActivityId: StravaActivityId.make(1_000), resultIsSuggestion: false, eveSeconds: nil, isPR: false, splits: [],
            lesson: AnalysisColumns(negative: [], positive: [], expected: [])
        )

        #expect(try await shared(RaceChatContextBuilder.completed(summary)) == nil)
    }
}
