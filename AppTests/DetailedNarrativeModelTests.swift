import Foundation
import GarminAPI
import HealthImport
import LoopCore
import Storage
import Synchronization
import Testing
@testable import loop

@MainActor
@Suite struct DetailedNarrativeModelTests {
    private typealias F = DetailedNarrativeFixtures
    private typealias G = GeminiFixtures
    private static let route = G.route
    private static let text = #"{"topics":[],"sections":[{"part":"workout","text":"Foram 10,0 km a 5:00/km."}],"steps":[]}"#
    private static let written = G.reply(text)

    private final class Clock { var now = F.now }

    private let defaults = UserDefaults(suiteName: "narrative-\(UUID().uuidString)")!
    private let clock = Clock()

    private func model(_ server: any HTTPTransport, records: [ActivityRecord]? = nil, enabled: Bool = true, key: String? = G.key, apple: (@Sendable (String) -> String?)? = nil) throws -> DetailedNarrativeModel {
        let container = try F.container(records ?? [F.record(F.easy, name: "Rodagem 10 km")])
        let gemini = G.model(server, defaults: defaults, key: key, enabled: enabled) { [clock] in clock.now }
        let model = DetailedNarrativeModel(container: container, defaults: defaults, gemini: gemini, apple: G.apple(defaults, reply: apple)) { [clock] in clock.now }
        model.watch = { .garmin }
        model.isActive = { true }
        return model
    }

    private func ask(_ model: DetailedNarrativeModel, _ id: Int64 = F.garminId) async {
        model.request([id])
        await model.finish()
    }

    @Test func isOffUntilThePersonTurnsItOn() async throws {
        #expect(!DetailedNarrativePreference(defaults: defaults).isEnabled)
        let server = FakeSyncServer()
        let model = try model(server, enabled: false)

        await ask(model)
        model.requestAutomatic()
        await model.finish()

        #expect(server.requests.isEmpty)
        #expect(model.status(F.garminId) == .app)
        #expect(DeviceSyncConstants.trackedKeys.contains(DetailedNarrativeConstants.enabledKey))
    }

    @Test func newRunIsWrittenOnceAndKept() async throws {
        let server = FakeSyncServer([Self.route: [Self.written]])
        let model = try model(server)

        model.requestAutomatic()
        #expect(model.status(F.garminId) == .writing)
        model.request([F.garminId])
        await model.finish()
        await ask(model)

        #expect(server.requests == [Self.route])
        #expect(model.narrative(F.garminId)?.summary == "Foram 10,0 km a 5:00/km.")
        #expect(GeneratedTextStore(defaults: defaults).pendingNarratives().count == 1)
    }

    @Test func oldRunsKeepTheAppText() async throws {
        let server = FakeSyncServer()
        let model = try model(server, records: [F.record(F.easy, name: "Rodagem", daysAgo: 3)])

        await ask(model)
        model.requestAutomatic()
        await model.finish()

        #expect(server.requests.isEmpty)
        #expect(model.status(F.garminId) == .app)
    }

    @Test func textThatArrivesDuringTheCallSurvivesTheFailure() async throws {
        let defaults = defaults
        let server = HookServer { _ in
            DetailedNarrativeStore(defaults: defaults).save(DetailedNarrative(summary: "Foram 10,0 km.", blocks: [:]), for: F.garminId)
            let store = GeneratedTextStore(defaults: defaults)
            store.markNarrativesPushed(store.pendingNarratives())
            return G.reply("{", status: "incomplete")
        }
        let model = try model(server)

        await ask(model)

        #expect(model.narrative(F.garminId)?.summary == "Foram 10,0 km.")
        #expect(GeneratedTextStore(defaults: defaults).pendingNarratives().isEmpty)
    }

    @Test func textPulledBeforeSavingIsKept() async throws {
        let defaults = defaults
        let server = FakeSyncServer([Self.route: [Self.written]])
        let model = try model(server)
        model.pull = { [weak model] in
            guard model?.writing != nil else { return }
            DetailedNarrativeStore(defaults: defaults).save(DetailedNarrative(summary: "Foram 10,0 km.", blocks: [:]), for: F.garminId)
        }

        await ask(model)

        #expect(server.requests.count == 1)
        #expect(model.narrative(F.garminId)?.summary == "Foram 10,0 km.")
    }

    @Test func turningOffWhileTheWorkoutLoadsSendsNothing() async throws {
        let server = FakeSyncServer([Self.route: [Self.written]])
        let model = try model(server)
        let preference = DetailedNarrativePreference(defaults: defaults)
        model.plannedMeters = { _, _ in
            preference.set(false)
            return nil
        }

        await ask(model)

        #expect(server.requests.isEmpty)
        #expect(model.status(F.garminId) == .app)
    }

    @Test func automaticStartsInTheWeekItWasTurnedOnAndDoesNotMove() {
        let preference = DetailedNarrativePreference(defaults: defaults)
        let today = Day(year: 2026, month: 3, day: 12)
        preference.startWeek(today: today)
        #expect(preference.firstDay == nil)

        preference.set(true)
        preference.startWeek(today: today)
        preference.set(false)
        preference.set(true)
        preference.startWeek(today: today.adding(days: 21))

        #expect(preference.firstDay == today.weekStart)
        #expect(DeviceSyncConstants.trackedKeys.contains(DetailedNarrativeConstants.firstDayKey))
    }

    private func history() -> [ActivityRecord] {
        [(0, 5), (3, 6), (4, 7), (20, 8), (30, 9)].map { days, kilometers in
            F.record(F.continuous(Array(repeating: 300, count: kilometers), heartRates: Array(repeating: 140, count: kilometers)), name: "Rodagem", id: F.garminId + 100 + Int64(kilometers), daysAgo: days)
        }
    }

    private func startedOn(daysAgo: Int) {
        defaults.set(Day.today(now: F.now).adding(days: -daysAgo).iso, forKey: DetailedNarrativeConstants.firstDayKey)
    }

    private func sent(_ server: FakeSyncServer) -> [String] {
        server.bodies(Self.route).map { body in
            let kilometers = body.firstMatch(of: /Distância total: (\d+),/).map { String($0.1) } ?? "?"
            return kilometers
        }
    }

    private static let short = G.reply(#"{"topics":[],"sections":[{"part":"workout","text":"Foi uma rodagem."}],"steps":[]}"#)

    @Test func queueGoesFromNewToOpenedToTheWeek() async throws {
        let server = FakeSyncServer([Self.route: [Self.short]])
        let model = try model(server, records: history())
        startedOn(daysAgo: 5)

        model.requestAutomatic()
        model.open(F.garminId + 108, drafts: NarrativeDrafts())
        await model.finish()

        #expect(sent(server) == ["5", "8", "6", "7"])
        #expect(server.maxInFlight == 1)
        #expect(model.narrative(F.garminId + 109) == nil)
    }

    @Test func openingTheWorkoutDetailDoesNotAskForAnOldRun() async throws {
        let server = FakeSyncServer()
        let model = try model(server, records: history())
        startedOn(daysAgo: 5)

        await ask(model, F.garminId + 108)

        #expect(server.requests.isEmpty)
    }

    @Test func appleHealthRunIsNeverSent() async throws {
        let id = HealthMapping.activityId(UUID())
        let server = FakeSyncServer()
        await ask(try model(server, records: [F.record(F.easy, name: "Rodagem", id: id)]), id)

        #expect(server.requests.isEmpty)
    }

    @Test func offlineDoesNotSpendTheTry() async throws {
        let server = FakeSyncServer([Self.route: [.offline, .offline, .offline, Self.written]])
        let model = try model(server)

        for _ in 0 ..< 4 { await ask(model) }

        #expect(model.narrative(F.garminId)?.summary != nil)
    }

    @Test func backgroundAndNoKeyDoNotAsk() async throws {
        let server = FakeSyncServer()
        let background = try model(server)
        background.isActive = { false }
        await ask(background)
        await ask(try model(server, key: nil))

        #expect(server.requests.isEmpty)
    }

    @Test func textFromTheOtherDeviceIsUsed() async throws {
        let server = FakeSyncServer()
        let model = try model(server)
        let defaults = defaults
        model.pull = { DetailedNarrativeStore(defaults: defaults).save(DetailedNarrative(summary: "Foram 10,0 km.", blocks: [:]), for: F.garminId) }

        await ask(model)

        #expect(server.requests.isEmpty)
        #expect(model.narrative(F.garminId)?.summary == "Foram 10,0 km.")
    }

    @Test func textSyncedWhileTheQueueRunsIsNotAskedAgain() async throws {
        let defaults = defaults
        let server = FakeSyncServer([Self.route: [Self.short]])
        let model = try model(server, records: history())
        startedOn(daysAgo: 5)
        model.pull = {
            guard !server.requests.isEmpty else { return }
            DetailedNarrativeStore(defaults: defaults).save(DetailedNarrative(summary: "Foi uma rodagem.", blocks: [:]), for: F.garminId + 106)
        }

        model.requestAutomatic()
        await model.finish()

        #expect(sent(server) == ["5", "7"])
    }

    @Test(arguments: ["{", #"{"topics":[],"sections":[{"part":"workout","text":"Foram 99 km."}],"steps":[]}"#])
    func paidFailureIsNotRepeated(text: String) async throws {
        let server = FakeSyncServer([Self.route: [G.reply(text)]])
        let model = try model(server)

        await ask(model)
        await ask(model)

        #expect(server.requests.count == 1)
        #expect(model.narrative(F.garminId) == nil)
        #expect(GeneratedTextStore(defaults: defaults).pendingNarratives().isEmpty)
        #expect(model.status(F.garminId) == .app)
    }

    @Test func lostAnswerHasOneMoreTry() async throws {
        let calls = Mutex(0)
        let model = try model(HookServer { _ in
            calls.withLock { $0 += 1 }
            throw URLError(.timedOut)
        })

        for _ in 0 ..< 4 { await ask(model) }

        #expect(calls.withLock { $0 } == 2)
    }

    @Test func limitShowsAndEndsWithTheDay() async throws {
        let server = FakeSyncServer([Self.route: [Self.short]])
        let model = try model(server)
        let ledger = GeminiLedger(defaults: defaults, device: "b")
        for index in 0 ..< GeminiConstants.dailyTexts { ledger.settle(ledger.reserve(.workout, micros: 1, text: "\(index)", isBackfill: false, now: clock.now), charge: .measured(1), now: clock.now) }

        await ask(model)
        #expect(server.requests.isEmpty)
        #expect(model.status(F.garminId) == .limit)

        clock.now = GeminiCalendar.nextDay(after: clock.now)
        await ask(model)
        #expect(model.narrative(F.garminId) != nil)
    }

    @Test func refusedKeyStopsTheQueue() async throws {
        let server = FakeSyncServer([Self.route: [.status(401, "{}")]])
        let model = try model(server, records: history())
        startedOn(daysAgo: 5)

        model.requestAutomatic()
        await model.finish()

        #expect(server.requests.count == 1)
        #expect(model.status(F.garminId + 105) == .app)
    }

    @Test func appleWritesWhenTheNetworkFailsAndGeminiStillWritesLater() async throws {
        let server = FakeSyncServer([Self.route: [.offline, Self.written]])
        let record = F.record(F.easy, name: "Rodagem 10 km")
        let model = try model(server, records: [record], apple: G.joined)
        let source = try #require(try F.source([F.record(F.easy, name: "Rodagem 10 km")]))
        let drafts = NarrativeDrafts.make(source)

        await ask(model)
        await model.writeOnDevice(F.garminId, drafts: drafts)
        let first = model.written(F.garminId, drafts: drafts)
        #expect(first.sections.first?.source == .apple)
        #expect(model.narrative(F.garminId) == nil)
        #expect(GeneratedTextStore(defaults: defaults).pendingNarratives().isEmpty)

        await ask(model)
        let second = model.written(F.garminId, drafts: drafts)
        #expect(second.sections.first { $0.section.kind == .workout } == WrittenSection(section: NarrativeSection(kind: .workout, text: "Foram 10,0 km a 5:00/km."), source: .gemini))
        #expect(second.sections.filter { $0.section.kind != .workout }.allSatisfy { $0.source != .gemini })
    }

    @Test func appleCanWriteForAppleHealthRunsAndRejectsInventedNumbers() async throws {
        let id = HealthMapping.activityId(UUID())
        let record = F.record(F.easy, name: "Rodagem", id: id)
        let source = try #require(try F.source([F.record(F.easy, name: "Rodagem", id: id)]))
        let drafts = NarrativeDrafts.make(source)
        let honest = try model(FakeSyncServer(), records: [record], key: nil, apple: G.joined)
        await honest.writeOnDevice(id, drafts: drafts)
        #expect(honest.written(id, drafts: drafts).sections[0].source == .apple)

        let other = UserDefaults(suiteName: "narrative-\(UUID().uuidString)")!
        let apple = G.apple(other, reply: { $0 + " Foram 99 km." })
        await apple.write(drafts.sections.map(\.text), for: "t")
        #expect(apple.texts("t").isEmpty)
    }

    @Test func summaryTopicsKeepTheirSourceAndTheOpenedTextDoesNotChange() async throws {
        let drafts = [SummaryTopic(mark: .good, title: "Ritmo no alvo", detail: "5:00/km, com todos os km na faixa."), SummaryTopic(mark: .good, title: "Distância completa", detail: "10 km.")]
        let topic = #"{"mark":"good","title":"Você segurou o ritmo.","detail":"Foram 10,0 km a 5:00/km."}"#
        let reply = #"{"topics":["# + topic + #"],"sections":[],"steps":[]}"#
        let server = FakeSyncServer([Self.route: [.offline, G.reply(reply)]])
        let model = try model(server, apple: G.joined)
        let opened = model.summary(F.garminId)
        #expect(opened.topics(drafts).allSatisfy { $0.source == .app })

        await ask(model)
        let sections = NarrativeDrafts(sections: [NarrativeSection(kind: .workout, text: "Foram 10,0 km. O ritmo ficou estável.")])
        await model.writeOnDevice(F.garminId, drafts: sections)
        #expect(model.summary(F.garminId).topics(drafts).allSatisfy { $0.source == .app })
        #expect(model.written(F.garminId, drafts: sections).sections[0].source == .apple)

        await ask(model)
        #expect(model.summary(F.garminId).topics(drafts).contains { $0.source == .gemini })
        #expect(opened.topics(drafts).map(\.topic) == drafts && opened.topics(drafts).allSatisfy { $0.source == .app })
    }

    @Test func appleTextOnlyJoinsTheSentencesOfTheApp() async {
        let draft = "Média de 3:52/km. O 7º foi o mais lento, a 3:55. Foi de 150 bpm em 03/01 para 144 bpm em 10/03."
        let replies: [(String, Bool)] = [
            ("Média de 3:52/km e o 7º foi o mais lento, a 3:55. Foi de 150 bpm em 03/01 para 144 bpm em 10/03.", true),
            ("O 7º foi o mais lento, a 3:55, enquanto média de 3:52/km. Foi de 150 bpm em 03/01 para 144 bpm em 10/03.", true),
            ("Você correu com médio de 3:52/km. O 7º foi o mais lento, a 3:55. Foi de 150 bpm em 03/01 para 144 bpm em 10/03.", false),
            ("Média de 3:52/km e o 7º foi o mais lento, a 3:55. Foi de 144 bpm em 03/01 para 150 bpm em 10/03.", false),
            ("Média de 3:52/km e o 7º foi o mais lento, a 3:55.", false),
            ("Média de 3:52/km e O 7º foi o mais lento, a 3:55. Foi de 150 bpm em 03/01 para 144 bpm em 10/03.", false),
            ("Média de 3:52/km e o 7º foi o mais lento, a 3:55 e foi de 150 bpm em 03/01 para 144 bpm em 10/03.", false),
            ("Média de 3:52/km e o 7º foi o mais lento, a 3:55. Foi de 150 bpm em 03/01 para 144 bpm em 10/03 enquanto.", false),
            (draft, false),
        ]
        for (reply, isAccepted) in replies {
            let writer = AppleTextWriter(isAvailable: { true }, respond: { _, _ in reply })
            #expect(await (writer.rewrite(draft) != nil) == isAccepted, "\(reply)")
        }
    }
}
