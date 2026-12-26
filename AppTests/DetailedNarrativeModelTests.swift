import Foundation
import GarminAPI
import HealthImport
import LoopCore
import Storage
import Synchronization
import Testing
@testable import loop

private final class LostServer: HTTPTransport {
    private let count = Mutex(0)
    var calls: Int { count.withLock { $0 } }
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        count.withLock { $0 += 1 }
        throw URLError(.timedOut)
    }
}

@MainActor
@Suite struct DetailedNarrativeModelTests {
    private typealias F = DetailedNarrativeFixtures
    private static let route = "POST /api/v1/narratives/generate"
    private static let written = #"{"summary":"Foram 10,0 km a 5:00/km.","blocks":[],"model":"m"}"#

    private final class Clock { var now = F.now }

    private let defaults = UserDefaults(suiteName: "narrative-\(UUID().uuidString)")!
    private let clock = Clock()

    private func model(_ server: any HTTPTransport, records: [ActivityRecord]? = nil, enabled: Bool = true, token: String? = "t") throws -> DetailedNarrativeModel {
        DetailedNarrativePreference(defaults: defaults).set(enabled)
        let container = try F.container(records ?? [F.record(F.easy, name: "Rodagem 10 km")])
        let model = DetailedNarrativeModel(container: container, defaults: defaults) { [clock] in clock.now }
        model.client = { token.map { DetailedNarrativeClient(baseURL: URL(string: "https://example.test")!, token: $0, transport: server) } }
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
        let server = FakeSyncServer([Self.route: [.status(200, Self.written)]])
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

    @Test func requestCarriesTheSessionAndWaitsTwoMinutes() async throws {
        let seen = Mutex<URLRequest?>(nil)
        let server = CapturingServer { request in seen.withLock { $0 = request } }
        await ask(try model(server))

        let request = try #require(seen.withLock { $0 })
        #expect(request.timeoutInterval == 120)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer t")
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
        let server = HookServer(status: 502, body: #"{"error":"narrative_failed"}"#) {
            DetailedNarrativeStore(defaults: defaults).save(DetailedNarrative(summary: "Foram 10,0 km.", blocks: [:]), for: F.garminId)
            let store = GeneratedTextStore(defaults: defaults)
            store.markNarrativesPushed(store.pendingNarratives())
        }
        let model = try model(server)

        await ask(model)

        #expect(model.narrative(F.garminId)?.summary == "Foram 10,0 km.")
        #expect(GeneratedTextStore(defaults: defaults).pendingNarratives().isEmpty)
    }

    @Test func textPulledBeforeSavingIsKept() async throws {
        let defaults = defaults
        let server = FakeSyncServer([Self.route: [.status(200, Self.written)]])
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
        let server = FakeSyncServer([Self.route: [.status(200, Self.written)]])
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
            return kilometers + (body.contains(#""backfill":true"#) ? "+" : "")
        }
    }

    private static let short = #"{"summary":"Foi uma rodagem.","blocks":[],"model":"m"}"#

    @Test func queueGoesFromNewToOpenedToTheWeek() async throws {
        let server = FakeSyncServer([Self.route: [.status(200, Self.short)]])
        let model = try model(server, records: history())
        startedOn(daysAgo: 5)

        model.requestAutomatic()
        model.open(F.garminId + 108)
        await model.finish()

        #expect(sent(server) == ["5", "8+", "6+", "7+"])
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

    @Test func backfillLimitHoldsOnlyTheBackfills() async throws {
        let server = FakeSyncServer([Self.route: [.status(429, #"{"error":"narrative_backfill_limit"}"#), .status(200, Self.short)]])
        let model = try model(server, records: history())
        startedOn(daysAgo: 5)

        model.open(F.garminId + 108)
        await model.finish()
        #expect(model.status(F.garminId + 108) == .limit)
        model.requestAutomatic()
        await model.finish()
        #expect(sent(server) == ["8+", "5"])

        clock.now = DetailedNarrativeQuota.nextDay(after: clock.now)
        model.open(F.garminId + 108)
        await model.finish()
        #expect(sent(server) == ["8+", "5", "8+"])
    }

    @Test func dailyLimitDoesNotHoldTheBackfills() async throws {
        let server = FakeSyncServer([Self.route: [.status(429, #"{"error":"narrative_daily_limit"}"#), .status(200, Self.short)]])
        let model = try model(server, records: history())
        startedOn(daysAgo: 5)

        model.requestAutomatic()
        await model.finish()

        #expect(sent(server) == ["5", "6+", "7+"])
        #expect(model.status(F.garminId + 105) == .limit)
    }

    @Test func appleHealthRunIsNeverSent() async throws {
        let id = HealthMapping.activityId(UUID())
        let server = FakeSyncServer()
        await ask(try model(server, records: [F.record(F.easy, name: "Rodagem", id: id)]), id)

        #expect(server.requests.isEmpty)
    }

    @Test func dailyLimitWaitsForTheNextDay() async throws {
        let server = FakeSyncServer([Self.route: [.status(429, #"{"error":"narrative_account_limit"}"#), .status(200, Self.written)]])
        let model = try model(server)

        await ask(model)
        await ask(model)
        #expect(server.requests.count == 1)
        #expect(model.status(F.garminId) == .limit)

        clock.now = DetailedNarrativeQuota.nextDay(after: clock.now)
        await ask(model)
        #expect(server.requests.count == 2)
        #expect(model.narrative(F.garminId)?.summary != nil)
    }

    @Test func monthlyLimitWaitsForTheNextMonth() async throws {
        let server = FakeSyncServer([Self.route: [.status(429, #"{"error":"narrative_monthly_limit"}"#)]])
        let model = try model(server)

        await ask(model)
        clock.now = DetailedNarrativeQuota.nextDay(after: clock.now)
        await ask(model)

        #expect(server.requests.count == 1)
        #expect(DetailedNarrativeStore(defaults: defaults).wait(backfill: false, now: clock.now)?.until == DetailedNarrativeQuota.nextMonth(after: F.now))
    }

    @Test(arguments: [(502, #"{"error":"narrative_failed"}"#), (200, #"{"summary":"Foram 99 km.","blocks":[]}"#), (200, "{}")])
    func paidFailureIsNotRepeated(status: Int, body: String) async throws {
        let server = FakeSyncServer([Self.route: [.status(status, body)]])
        let model = try model(server)

        await ask(model)
        await ask(model)

        #expect(server.requests.count == 1)
        #expect(model.narrative(F.garminId) == nil)
        #expect(GeneratedTextStore(defaults: defaults).pendingNarratives().isEmpty)
        #expect(model.status(F.garminId) == .app)
    }

    @Test func lostAnswerHasOneMoreTry() async throws {
        let server = LostServer()
        let model = try model(server)

        for _ in 0 ..< 4 { await ask(model) }

        #expect(server.calls == 2)
    }

    @Test func offlineDoesNotSpendTheTry() async throws {
        let server = FakeSyncServer([Self.route: [.offline, .offline, .offline, .status(200, Self.written)]])
        let model = try model(server)

        for _ in 0 ..< 4 { await ask(model) }

        #expect(model.narrative(F.garminId)?.summary != nil)
    }

    @Test func serverWithoutKeyIsAskedAgainOnlyTheNextDay() async throws {
        let server = FakeSyncServer([Self.route: [.status(503, #"{"error":"narrative_unavailable"}"#)]])
        let model = try model(server)

        await ask(model)
        await ask(model)

        #expect(server.requests.count == 1)
        #expect(model.status(F.garminId) == .app)
    }

    @Test func backgroundAndSignedOutDoNotAsk() async throws {
        let server = FakeSyncServer()
        let background = try model(server)
        background.isActive = { false }
        await ask(background)
        await ask(try model(server, token: nil))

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

    @Test func keyIsTheSameOnEveryDeviceAndHidesTheId() async throws {
        let server = FakeSyncServer([Self.route: [.status(200, Self.written)]])
        await ask(try model(server))
        let key = DetailedNarrativeKey.make(F.garminId)
        let body = try #require(server.bodies(Self.route).first)

        #expect(key.wholeMatch(of: /[0-9a-f]{64}/) != nil)
        #expect(key == DetailedNarrativeKey.make(F.garminId) && key != DetailedNarrativeKey.make(F.garminId + 1))
        #expect(body.contains(#""key":"\#(key)""#))
        #expect(!body.contains("\(F.garminId)"))
    }

    @Test func runInProgressElsewhereWaitsForTheNextOpeningWithoutSpendingTheTry() async throws {
        let server = FakeSyncServer([Self.route: [.status(409, #"{"error":"narrative_in_progress"}"#), .status(200, Self.short)]])
        let model = try model(server, records: history())
        startedOn(daysAgo: 5)
        var pulls = 0
        model.pull = { pulls += 1 }

        model.requestAutomatic()
        await model.finish()

        #expect(sent(server) == ["5", "6+", "7+"])
        #expect(DetailedNarrativeStore(defaults: defaults).attempts(F.garminId + 105) == 0)
        #expect(model.narrative(F.garminId + 105) == nil)
        #expect(model.status(F.garminId + 105) == .app)
        #expect(pulls == 6)

        await ask(model, F.garminId + 105)
        #expect(model.narrative(F.garminId + 105) != nil)
    }

    @Test(arguments: [true, false])
    func alreadyGeneratedUsesTheSyncedTextOrGivesUp(isSynced: Bool) async throws {
        let defaults = defaults
        let server = FakeSyncServer([Self.route: [.status(409, #"{"error":"narrative_already_generated"}"#)]])
        let model = try model(server)
        model.pull = { [weak model] in
            guard isSynced, model?.writing != nil else { return }
            DetailedNarrativeStore(defaults: defaults).save(DetailedNarrative(summary: "Foram 10,0 km.", blocks: [:]), for: F.garminId)
        }

        await ask(model)
        await ask(model)

        #expect(server.requests.count == 1)
        #expect(model.narrative(F.garminId)?.summary == (isSynced ? "Foram 10,0 km." : nil))
        #expect(model.status(F.garminId) == .app)
    }

    @Test func textSyncedWhileTheQueueRunsIsNotAskedAgain() async throws {
        let defaults = defaults
        let server = FakeSyncServer([Self.route: [.status(200, Self.short)]])
        let model = try model(server, records: history())
        startedOn(daysAgo: 5)
        model.pull = {
            guard !server.requests.isEmpty else { return }
            DetailedNarrativeStore(defaults: defaults).save(DetailedNarrative(summary: "Foi uma rodagem.", blocks: [:]), for: F.garminId + 106)
        }

        model.requestAutomatic()
        await model.finish()

        #expect(sent(server) == ["5", "7+"])
    }
}

private final class HookServer: HTTPTransport {
    private let status: Int
    private let body: String
    private let hook: @MainActor @Sendable () -> Void

    init(status: Int, body: String, hook: @escaping @MainActor @Sendable () -> Void) {
        self.status = status
        self.body = body
        self.hook = hook
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        await hook()
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
}

private final class CapturingServer: HTTPTransport {
    private let seen: @Sendable (URLRequest) -> Void
    init(_ seen: @escaping @Sendable (URLRequest) -> Void) { self.seen = seen }
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        seen(request)
        throw URLError(.notConnectedToInternet)
    }
}
