import Foundation
import GarminAPI
import Insights
import LoopCore
import Storage
import Testing
@testable import loop

@MainActor
@Suite struct PageTextTests {
    private typealias G = GeminiFixtures
    private typealias F = PageTextFixtures

    private func pages(
        _ server: any HTTPTransport, defaults: UserDefaults = G.defaults(), key: String? = G.key, device: String = "a", apple: (@Sendable (String) -> String?)? = nil,
        now: @escaping () -> Date = { DetailedNarrativeFixtures.now }
    ) -> PageTextModel {
        let model = PageTextModel(defaults: defaults, gemini: G.model(server, defaults: defaults, key: key, device: device, now: now), apple: G.apple(defaults, reply: apple), now: now)
        model.isActive = { true }
        return model
    }

    private func sources(_ page: WrittenPage) -> [String: SummaryTopicSource] { page.parts.mapValues(\.source) }

    @Test func weekIsWrittenOnceAndSaved() async {
        let server = FakeSyncServer([G.route: [G.reply(F.reply(parts: F.weekParts))]])
        let defaults = G.defaults()
        let model = pages(server, defaults: defaults)
        var pushes = 0
        model.push = { pushes += 1 }

        await model.open(F.week())
        await model.open(F.week())

        #expect(server.requests.count == 1 && pushes == 1)
        #expect(sources(model.written(F.week())) == ["outcome": .gemini, "body": .gemini])
        #expect(sources(pages(server, defaults: defaults).written(F.week())) == ["outcome": .gemini, "body": .gemini])
    }

    @Test func inventedNumberIsReplacedAndTheRestStays() async {
        var parts = F.weekParts
        parts["body"] = "A prontidão média foi de 99."
        let model = pages(FakeSyncServer([G.route: [G.reply(F.reply(parts: parts))]]), apple: G.joined)

        await model.open(F.week())
        let page = model.written(F.week())

        #expect(sources(page) == ["outcome": .gemini, "body": .apple])
        #expect(WrittenMark.text(page.sources) == WrittenMarkConstants.mixed)
        #expect(page.parts["body"]?.text.contains("99") == false)
    }

    @Test func withoutKeyAppleWritesAndWithoutAppleTheAppDoes() async {
        let server = FakeSyncServer()
        let apple = pages(server, key: nil, apple: G.joined)
        await apple.open(F.week())
        let app = pages(server, key: nil)
        await app.open(F.week())

        #expect(Set(apple.written(F.week()).sources) == [.apple])
        #expect(WrittenMark.text(apple.written(F.week()).sources) == "escrito pela Apple Intelligence")
        #expect(Set(app.written(F.week()).sources) == [.app])
        #expect(WrittenMark.text([.apple, .app]) == "escrito em parte pela Apple Intelligence")
        #expect(WrittenMark.text([.app]) == nil)
        #expect(server.requests.isEmpty)
    }

    @Test func appleTextNeverStopsGeminiFromWritingLater() async {
        var now = DetailedNarrativeFixtures.now
        let server = FakeSyncServer([G.route: [.offline, G.reply(F.reply(parts: F.weekParts))]])
        let model = pages(server, apple: G.joined, now: { now })

        await model.open(F.week())
        #expect(Set(model.written(F.week()).sources) == [.apple])
        now += PageTextConstants.retrySeconds + 1
        await model.open(F.week())

        #expect(Set(model.written(F.week()).sources) == [.gemini])
    }

    @Test func secondDeviceUsesTheTextOfTheFirst() async {
        let (first, second) = (G.defaults(), G.defaults())
        let server = FakeSyncServer([G.route: [G.reply(F.reply(parts: F.weekParts))]])
        await pages(server, defaults: first).open(F.week())
        let other = pages(server, defaults: second, device: "b")
        other.pull = {
            for narrative in GeneratedTextStore(defaults: first).pendingNarratives() { _ = GeneratedTextStore(defaults: second).apply(narrative) }
        }

        await other.open(F.week())

        #expect(server.requests.count == 1)
        #expect(Set(other.written(F.week()).sources) == [.gemini])
    }

    @Test func weekSharesAveragesAndNeverThePlanReason() {
        let facts = F.week().facts.joined(separator: "\n")
        let local = F.week(WeekPageSharing(runs: true))

        #expect(!facts.contains("Exemplo") && facts.contains("64") && facts.contains("Próxima semana: 68 km planejados."))
        #expect(!facts.contains("54") && !facts.contains(F.day.iso))
        #expect(!local.facts.joined().contains("64") && local.parts.contains { $0.key == "body" && $0.draft.contains("64") })
        #expect(!F.week(WeekPageSharing()).canSend && !F.week(isLast: false).canSend)
    }

    @Test func bodyThatStaysOnTheDeviceIsNotAskedForInTheRequest() throws {
        let prompt = PageTextPrompt.make(F.week(WeekPageSharing(runs: true)))

        #expect(prompt.input.contains("outcome") && !prompt.input.contains("\"body\""))
    }

    @Test func racePhasesFollowTheStrategyAndAddUp() {
        let phases = PageSource.phases(F.summary(), climbs: [6: 38])

        #expect(phases.map(\.first) == [1, 3, 8] && phases.map(\.last) == [2, 7, 10])
        #expect(phases.compactMap(\.climb) == [38])
        #expect(phases.compactMap(\.gain).reduce(0, +) == 2_520 - 2_498)
        let source = PageSource.race(F.summary(), extra: F.raceFacts)
        #expect(source.parts.map(\.key) == ["summary", "start", "middle", "end"] && source.canSend)
        let facts = source.facts.joined(separator: "\n")
        #expect(facts.contains("km 6: 4:16/km, estratégia 4:12/km, 38 m de subida.") && !facts.contains("Exemplo"))
        #expect(!PageSource.race(F.summary(), extra: RacePageFacts()).canSend)
        #expect(PageSource.race(F.summary(goal: nil), extra: F.raceFacts).version != source.version)
    }

    @Test func everyDraftPassesItsOwnCheck() throws {
        let eve = try #require(PageSource.eve(F.eve(), history: SharedHistory()))
        for source in [F.week(), PageSource.race(F.summary(), extra: F.raceFacts), .cycle(F.cycle, sharing: CyclePageSharing(runs: true, predictions: true, readiness: true))] {
            for part in source.parts { #expect(DetailedNarrativeCheck.accepts(part.draft, facts: source.facts, maxCharacters: 700), "\(source.kind) \(part.key): \(part.draft)") }
        }
        for source in [eve, PageSource.evolution(F.evolution, history: SharedHistory())] {
            #expect(source.topics.count == 3)
            for topic in source.topics { #expect(topic.isAccepted(facts: source.facts), "\(source.kind): \(topic)") }
        }
    }

    @Test func eveSpeaksOfClimbOnlyWithACourse() async throws {
        let with = try #require(PageSource.eve(F.eve(), history: SharedHistory()))
        let without = try #require(PageSource.eve(F.eve(hasCourse: false), history: SharedHistory()))
        let invented = [
            SummaryTopic(mark: .good, title: "Segure a largada.", detail: "Comece a 4:12/km."), SummaryTopic(mark: .attention, title: "Cuidado com a subida.", detail: "Segure o ritmo."),
            SummaryTopic(mark: .good, title: "Amanhã é com você.", detail: "A previsão é 41:50."),
        ]
        let model = pages(FakeSyncServer([G.route: [G.reply(F.reply(topics: invented))]]))

        await model.open(without)
        let topics = model.written(without).topics

        #expect(with.topics[1].title == "A subida vem no km 6." && !without.facts.joined().contains("subida"))
        #expect(topics.filter { $0.source == .gemini }.map(\.topic.title) == ["Segure a largada."] && topics.count == 3)
        #expect(!topics.contains { $0.topic.title.contains("subida") || $0.topic.title.contains("Amanhã") })
        #expect(!with.facts.joined().contains("Exemplo") && !with.facts.joined().contains(F.day.iso))
    }

    @Test func changedStrategyHidesTheOldTextAndAllowsOneMore() async throws {
        let topics = [
            SummaryTopic(mark: .good, title: "Segure a largada.", detail: "Comece a 4:12/km."), SummaryTopic(mark: .good, title: "O final conta.", detail: "Feche a 4:12/km."),
            SummaryTopic(mark: .good, title: "A previsão ajuda.", detail: "Ela é 41:50."),
        ]
        let reply = G.reply(F.reply(topics: topics))
        let server = FakeSyncServer([G.route: [reply, reply, reply]])
        let model = pages(server)
        let first = try #require(PageSource.eve(F.eve(), history: SharedHistory()))
        let second = try #require(PageSource.eve(F.eve(pace: 250), history: SharedHistory()))
        let third = try #require(PageSource.eve(F.eve(pace: 248), history: SharedHistory()))

        await model.open(first)
        #expect(Set(model.written(first).sources) == [.gemini])
        #expect(Set(model.written(second).sources) == [.app])
        await model.open(second)
        await model.open(third)

        #expect(server.requests.count == 2)
        #expect(Set(model.written(third).sources) == [.app])
    }

    @Test func eveLastsUntilTheStart() {
        let info = F.info()

        #expect(!PageSource.isEve(info, today: F.day.adding(days: -2), minutes: 600))
        #expect(PageSource.isEve(info, today: F.day.adding(days: -1), minutes: 0))
        #expect(PageSource.isEve(info, today: F.day, minutes: 419) && !PageSource.isEve(info, today: F.day, minutes: 420))
        #expect(PageSource.isEve(F.info(start: nil), today: F.day, minutes: 1_000) && !PageSource.isEve(info, today: F.day.adding(days: 1), minutes: 0))
    }

    @Test func evolutionKeepsThePreviousTextWhileTheNewIsWritten() async {
        let previous = F.evolution(week: F.day.adding(days: -14))
        let topics = PageSource.evolution(F.evolution, history: SharedHistory()).topics
        let model = pages(FakeSyncServer([G.route: [G.reply(F.reply(topics: topics)), .status(400, "{}")]]))
        let current = PageSource.evolution(F.evolution, history: SharedHistory())

        await model.open(.evolution(previous, history: SharedHistory()))

        #expect(model.isExpecting(current))
        #expect(model.previousEvolution(before: F.day, period: .plan)?.week == F.day.adding(days: -14))
        #expect(model.previousEvolution(before: F.day, period: .sixMonths) == nil)
        #expect(!model.isExpecting(.evolution(F.evolution, history: nil)))
        await model.open(current)
        #expect(!model.isExpecting(current))
    }

    @Test(arguments: [("2026-11-11", nil, "2026-11-02"), ("2026-11-14", "2026-11-16", "2026-11-09"), ("2026-11-17", "2026-11-16", "2026-11-09"), ("2026-11-17", "2026-10-05", "2026-11-09")] as [(String, String?, String)])
    func closedWeekFollowsThePublication(today: String, published: String?, expected: String) throws {
        #expect(PageSource.closedWeek(today: try #require(Day(iso: today)), published: published.flatMap(Day.init(iso:))) == Day(iso: expected))
    }

    @Test func cycleWithoutSharedReadinessStillExplainsThePredictions() {
        let source = PageSource.cycle(F.cycle, sharing: CyclePageSharing(runs: true, predictions: true))

        #expect(source.canSend && source.facts.contains("Previsão 10 km: de 42:30 para 41:38.") && !source.facts.joined().contains("Prontidão"))
        #expect(source.parts.map(\.key) == ["progress", "execution"])
        #expect(!PageSource.cycle(F.cycle, sharing: CyclePageSharing()).canSend)
    }

    @Test func otherPeriodShowsOnlyTheAppTopicsAndTheOpeningOneComesBack() async {
        let topics = [
            SummaryTopic(mark: .good, title: "O ritmo leve melhorou.", detail: "Passou de 5:05/km para 4:57/km."), SummaryTopic(mark: .good, title: "O volume subiu.", detail: "Foi a 65 km."),
            SummaryTopic(mark: .good, title: "A base está firme.", detail: "Ficou em 78% leve."),
        ]
        let server = FakeSyncServer([G.route: [G.reply(F.reply(topics: topics))]])
        let model = pages(server, apple: G.joined)
        let opening = F.evolution, other = F.evolution(period: .oneYear, isOpening: false)
        func text(_ input: EvolutionPageInput) -> EvolutionWhyText { model.evolution(.evolution(input, history: SharedHistory()), input: input) }

        await model.openEvolution(.evolution(opening, history: SharedHistory()), input: opening)
        #expect(text(opening).week == F.day && text(opening).topics.contains { $0.source == .gemini })

        await model.openEvolution(.evolution(other, history: SharedHistory()), input: other)
        #expect(text(other).week == nil && !text(other).topics.isEmpty && text(other).topics.allSatisfy { $0.source == .app })
        #expect(text(opening).topics.contains { $0.source == .gemini } && server.requests.count == 1)
        #expect(!PageSource.evolution(other, history: SharedHistory()).canSend)
    }

    @Test func textSavedForAnotherOpeningPeriodIsNotShown() async {
        let topics = PageSource.evolution(F.evolution, history: SharedHistory()).topics
        let model = pages(FakeSyncServer([G.route: [G.reply(F.reply(topics: topics)), .status(400, "{}")]]))
        let halfYear = F.evolution(period: .sixMonths)

        await model.openEvolution(.evolution(F.evolution, history: SharedHistory()), input: F.evolution)
        await model.openEvolution(.evolution(halfYear, history: SharedHistory()), input: halfYear)

        #expect(model.evolution(.evolution(F.evolution, history: SharedHistory()), input: F.evolution).topics.contains { $0.source == .gemini })
        #expect(model.evolution(.evolution(halfYear, history: SharedHistory()), input: halfYear).topics.allSatisfy { $0.source == .app })
    }

    @Test func topicsWithoutGeminiAreTheAppOnes() async {
        let model = pages(FakeSyncServer(), key: nil, apple: G.joined)
        let other = F.evolution(period: .oneYear, isOpening: false)

        await model.openEvolution(.evolution(F.evolution, history: SharedHistory()), input: F.evolution)

        #expect(model.evolution(.evolution(F.evolution, history: SharedHistory()), input: F.evolution).topics.allSatisfy { $0.source == .app })
        #expect(model.evolution(.evolution(other, history: SharedHistory()), input: other).topics.allSatisfy { $0.source == .app })
    }

    @Test func evolutionLeavesOutOnlyTheNumbersThatUsedTheStravaRun() {
        func facts(_ daysBefore: Int) -> String {
            PageSource.evolution(F.evolution, history: SharedHistory(localRuns: [F.windowStart.adding(days: -daysBefore)])).facts.joined(separator: "\n")
        }
        let justBefore = facts(1), month = facts(40), old = facts(100), ancient = facts(400)

        #expect(!justBefore.contains("Previsão 10 km") && !justBefore.contains("Forma") && !justBefore.contains("Pace na Z2") && !justBefore.contains("70%"))
        #expect(justBefore.contains("78%") && justBefore.contains("56, 60, 64, 66"))
        #expect(month.contains("Pace na Z2") && !month.contains("70%") && !month.contains("Previsão 10 km"))
        #expect(old.contains("70%") && !old.contains("Previsão 10 km"))
        #expect(ancient.contains("Previsão 10 km") && !ancient.contains("Forma"))
        #expect(!facts(-1).contains("78%") && !facts(-1).contains("56, 60"))
    }

    @Test func cycleRaceAndEveUseTheWindowOfThePrediction() throws {
        let day = F.day.adding(days: -200)
        let history = SharedHistory(localRuns: [day])
        let cycle = PageSource.cycle(F.cycle, sharing: CyclePageSharing(F.cycle, history: history))
        let eve = try #require(PageSource.eve(F.eve(), history: history))
        let byGoal = try #require(PageSource.eve(F.eve(target: StrategyTarget(seconds: 2_520, source: .goal, frozenOn: nil)), history: history))
        let race = PageSource.race(F.summary(), extra: RacePageFacts(sharesRun: true)).facts.joined()

        #expect(cycle.canSend && !cycle.facts.joined().contains("Previsão") && cycle.asked.map(\.key) == ["execution"])
        #expect(!eve.canSend)
        #expect(byGoal.canSend && !byGoal.facts.joined().contains("41:50") && byGoal.facts.joined().contains("4:12/km"))
        #expect(!race.contains("42:10") && !race.contains("estratégia") && race.contains("4:16/km"))
        #expect(try #require(PageSource.eve(F.eve(), history: SharedHistory(localRuns: [F.day.adding(days: -400)]))).canSend)
    }

    @Test func weekSendsScoresOnlyUnderTheRuleOfTheAnalysis() {
        let without = F.week(WeekPageSharing(runs: true, load: true, readiness: true, nights: true))

        #expect(F.week().facts.joined().contains("90"))
        #expect(!without.facts.joined().contains("90") && without.canSend)
        #expect(without.parts.map(\.draft) == F.week().parts.map(\.draft))
    }

    @Test func historyReadsTheOriginOfRunsAndDays() throws {
        let runs = [DetailedNarrativeFixtures.record(DetailedNarrativeFixtures.easy, name: "a"), DetailedNarrativeFixtures.record(DetailedNarrativeFixtures.easy, name: "b", id: StravaActivityId.make(1_000), daysAgo: 3)]
        let day = try #require(runs[0].localDay.flatMap(Day.init(iso:)))
        let garmin = try #require(NarrativeSharing.history(container: try DetailedNarrativeFixtures.container(runs), watch: .garmin))
        let empty = try #require(NarrativeSharing.history(container: try DetailedNarrativeFixtures.container([]), watch: .appleWatch))

        #expect(!garmin.sharesRuns(since: day.adding(days: -3)) && garmin.sharesRuns(since: day.adding(days: -2)))
        #expect(!garmin.sharesReadiness(from: day, to: day) && garmin.sharesNights(from: day, to: day) && !garmin.scores)
        #expect(empty.sharesRuns(since: nil) && !empty.sharesReadiness(from: day, to: day) && !empty.scores)
        #expect(NarrativeSharing.history(container: try DetailedNarrativeFixtures.container([DetailedNarrativeFixtures.record(DetailedNarrativeFixtures.easy, name: "c")], stress: nil), watch: .garmin)?.sharesReadiness(from: day, to: day) == false)
    }

    @Test func nightsStayInTheWeekWhenTheReadinessCannotGo() {
        let facts = F.week(WeekPageSharing(runs: true, nights: true)).facts.joined(separator: "\n")

        #expect(facts.contains("HRV") && facts.localizedStandardContains("sono"))
        #expect(!facts.localizedStandardContains("prontidão"))
        #expect(!F.week(WeekPageSharing(runs: true)).facts.joined().contains("HRV"))
    }

    @Test func nothingIsSavedAfterTheAccountCloses() async {
        for closesDuringPull in [true, false] {
            let defaults = G.defaults()
            let model = pages(FakeSyncServer([G.route: [G.reply(F.reply(parts: F.weekParts))]]), defaults: defaults, apple: G.joined)
            var pulls = 0
            model.pull = {
                pulls += 1
                if closesDuringPull || pulls == 2 { model.close() }
            }

            await model.open(F.week())

            #expect(PageTextStore(defaults: defaults).text(F.week()) == nil)
            #expect(AppleTextStore(defaults: defaults).texts(F.week().id).isEmpty)
        }
    }

    @Test func stoppingWaitsForThePageThatIsBeingWritten() async {
        let model = pages(FakeSyncServer([G.route: [G.reply(F.reply(parts: F.weekParts))]]))
        var finished = false
        model.pull = {
            try? await Task.sleep(for: .seconds(5))
            finished = true
        }
        let opening = Task { await model.open(F.week()) }
        while model.writing.isEmpty { await Task.yield() }
        await Task.yield()
        await model.stop()

        #expect(finished && model.saved(.week, key: F.week().key) == nil)
        await opening.value
    }

    @Test func eveTurnsIntoTodayWithTheScreenOpen() throws {
        let zone = try #require(TimeZone(identifier: "America/Sao_Paulo"))
        func day(_ text: String) throws -> Day? { PageSource.eveDay(F.info(), at: try Date.ISO8601FormatStyle().parse(text), timeZone: zone) }

        #expect(try day("2026-11-09T02:59:00Z") == F.day.adding(days: -1))
        #expect(try day("2026-11-09T03:00:00Z") == F.day)
        #expect(try day("2026-11-09T10:00:00Z") == nil)
    }

    @Test func paceKeepsItsUnitOnTheSameLine() {
        #expect("Feche a 3:59/km.".unbrokenPace == "Feche a 3:59\u{2060}/\u{2060}km.")
    }

    @Test func emailKeepsEverySectionInsideTheServerLimit() {
        let sections = WeeklyReview.sections(F.weekReview)
        let written = WeeklyEmailBuilder.sections(sections, text: "Texto.")

        #expect(sections.count == 4 && written.count == 4)
        #expect(written[0] == WeeklyReviewSection(title: "Texto do treinador", text: "Texto."))
        #expect(written[3].text.contains(sections[2].text) && written[3].text.contains(sections[3].text) && written[3].text.contains(sections[3].title))
        #expect(WeeklyEmailBuilder.sections(sections, text: nil) == sections)
    }

    @Test func emailKeepsTheWeekTextAndTheCyclePartialInFourSections() {
        let sections = WeeklyReview.sections(F.weekReview)
        let written = WeeklyEmailBuilder.sections(TrainerCyclePartialText.sections(sections, partial: TrainerCyclePartialFixtures.adjust), text: "Texto.")
        let all = written.map { $0.title + $0.text }.joined(separator: "\n")

        #expect(written.count == WeeklyPublishConstants.sectionsLimit && written[0].text == "Texto.")
        #expect(all.contains("Como está o ciclo") && all.contains("85 → 76 km") && sections.allSatisfy { all.contains($0.text) })
        #expect(WeeklyEmailBuilder.analysis(written).map(\.text) == written.map(\.text))
    }
}
