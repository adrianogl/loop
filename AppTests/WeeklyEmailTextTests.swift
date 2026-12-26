import Foundation
import GarminAPI
import LoopCore
import Storage
import Testing
@testable import loop

@MainActor
@Suite struct WeeklyEmailTextTests {
    private typealias G = GeminiFixtures
    private typealias F = DetailedNarrativeFixtures
    private static let emailRoute = "POST /api/v1/weekly-email"
    private static let text = "A semana teve volume perto do plano."
    private let next = Day.today().weekStart
    private var closed: Day { next.adding(days: -7) }

    private func app(_ server: any HTTPTransport, defaults: UserDefaults = G.defaults(), key: String? = G.key) throws -> AppModel {
        let url = URL(string: "https://sync.example.test")!
        let run = F.record(F.easy, name: "Rodagem")
        run.start = closed.adding(days: 2).chartDate.addingTimeInterval(43_200)
        run.localDay = closed.adding(days: 2).iso
        DetailedNarrativePreference(defaults: defaults).set(true)
        let app = try AppModel(
            container: F.container([run], readiness: nil), account: AccountModel(store: MemoryKeyStore("sessao"), transport: server, baseURL: url, defaults: defaults),
            keyStore: MemoryKeyStore(), transport: server, remoteKeyStore: MemoryKeyStore(nil), watchTokenStore: MemoryKeyStore(nil), garminSessionStore: MemoryKeyStore(nil),
            geminiKeyStore: MemoryKeyStore(key), remoteDefaults: defaults,
            trainerStore: TrainerStore(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json"), defaults: defaults),
            remoteBaseURL: url, autoSyncEnabled: false, appleWriter: AppleTextWriter(isAvailable: { false }, respond: { _, _ in nil })
        )
        let store = store(app)
        store.markPublished(next)
        store.savePending(WeeklyPendingEmail(week: next.iso, closed: closed.iso, trigger: .time, publishedAt: .now))
        return app
    }

    private func store(_ app: AppModel) -> WeeklyPublishStore { WeeklyPublishStore(defaults: app.trainer.defaults) }

    private func send(_ app: AppModel) async {
        app.startWeeklyEmail(store: store(app), today: .today())
        await app.finishWeeklyEmail()
    }

    private func server(_ gemini: [FakeSyncServer.Reply], email: [FakeSyncServer.Reply] = [.status(200, #"{"sent":true}"#)]) -> FakeSyncServer {
        FakeSyncServer([G.route: gemini, Self.emailRoute: email])
    }

    private static let reply = G.reply(PageTextFixtures.reply(parts: ["outcome": text]))

    @Test func emailTakesTheGeminiTextAndTheScreenShowsTheSameOne() async throws {
        let server = server([Self.reply])
        let app = try app(server)
        app.pages.isActive = { false }

        await send(app)

        let body = try #require(server.bodies(Self.emailRoute).first)
        #expect(body.contains(Self.text) && body.contains(WeeklyPublishConstants.coachTextMark))
        app.pages.isActive = { true }
        let source = try #require(await app.weekSource(closed))
        await app.pages.open(source)
        #expect(app.pages.written(source).parts["outcome"]?.text == Self.text)
        #expect(server.requests.filter { $0 == G.route }.count == 1)
    }

    @Test func withoutKeyTheEmailLeavesWithTheTextOfTheApp() async throws {
        let server = server([])
        let app = try app(server, key: nil)

        await send(app)

        #expect(server.bodies(Self.emailRoute).count == 1 && !server.requests.contains(G.route))
        #expect(server.bodies(Self.emailRoute).first?.contains(WeeklyPublishConstants.coachTextTitle) == false)
        #expect(store(app).pendingEmail() == nil && store(app).emailSentWeek() == next)
    }

    @Test func lateTextDoesNotHoldTheEmailAndStaysForTheScreen() async throws {
        var emails: [String] = []
        let server = HookServer { request in
            if request.url?.path == "/api/v1/weekly-email" {
                emails.append(request.httpBody.map { String(decoding: $0, as: UTF8.self) } ?? "")
                return .status(200, #"{"sent":true}"#)
            }
            guard request.url?.path == "/v1beta/interactions" else { return .offline }
            while emails.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
            return Self.reply
        }
        let app = try app(server)
        app.weekTextWaits.active = 0.2

        await send(app)

        #expect(emails.count == 1 && emails.first?.contains(Self.text) == false)
        let source = try #require(await app.weekSource(closed))
        for _ in 0..<200 where app.pages.saved(.week, key: closed.iso) == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(app.pages.written(source).parts["outcome"]?.source == .gemini)
    }

    @Test func reachedLimitSendsTheTextOfTheApp() async throws {
        let defaults = G.defaults()
        let server = server([Self.reply])
        let app = try app(server, defaults: defaults)
        for index in 0..<3 { _ = GeminiLedger(defaults: defaults, device: "b").reserve(.plan, micros: 1, text: "t\(index)", isBackfill: false, now: .now) }

        await send(app)

        #expect(app.gemini.block(.plan, text: "novo") != nil)
        #expect(server.bodies(Self.emailRoute).count == 1 && !server.requests.contains(G.route))
    }

    @Test func savedTextIsUsedWithoutAskingAgain() async throws {
        let server = server([])
        let defaults = G.defaults()
        let app = try app(server, defaults: defaults)
        let source = try #require(await app.weekSource(closed))
        PageTextStore(defaults: defaults).save(PageText(version: source.version, topics: nil, parts: ["outcome": Self.text]), .week, key: closed.iso)

        await send(app)

        #expect(server.bodies(Self.emailRoute).first?.contains(Self.text) == true && !server.requests.contains(G.route))
    }

    @Test func repeatedPublicationSendsOneEmailAndAsksOnce() async throws {
        let server = server([Self.reply])
        let app = try app(server)

        app.startWeeklyEmail(store: store(app), today: .today())
        app.startWeeklyEmail(store: store(app), today: .today())
        await app.finishWeeklyEmail()
        await send(app)

        #expect(server.bodies(Self.emailRoute).count == 1)
        #expect(server.requests.filter { $0 == G.route }.count == 1)
    }

    @Test func textIsTriedAgainOnlyWhileTheEmailItselfWaits() async throws {
        let server = server([.offline, Self.reply], email: [.offline, .status(200, #"{"sent":true}"#)])
        let app = try app(server)

        await send(app)
        #expect(store(app).pendingEmail()?.body == nil && store(app).pendingEmail()?.textTries == 1)
        await send(app)

        #expect(server.bodies(Self.emailRoute).count == 2 && store(app).pendingEmail() == nil)
    }

    @Test func longTextEndsAtASentenceAndKeepsTheMark() throws {
        let part = String(repeating: "Foram 62 km na semana. ", count: 30)
        let text = try #require(WeeklyEmailBuilder.coachText(PageText(version: "1", topics: nil, parts: ["outcome": part, "body": part])))

        #expect(text.unicodeScalars.count <= WeeklyPublishConstants.sectionTextLimit)
        #expect(text.hasSuffix("na semana.\n" + WeeklyPublishConstants.coachTextMark))
    }
}
