import Foundation
import LoopCore
import Testing
@testable import loop

@MainActor
@Suite struct GeminiModelTests {
    private typealias G = GeminiFixtures
    private typealias C = GeminiConstants
    private static let now = DetailedNarrativeFixtures.now

    private func json(_ body: String) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: Data(body.utf8)) as? [String: Any])
    }

    @Test func requestFollowsTheDocumentedFormatAndTheKeyGoesOnlyInTheHeader() async throws {
        var seen: URLRequest?
        let server = HookServer { request in
            seen = request
            return G.reply("ok")
        }
        #expect(await G.model(server).write(G.prompt, use: .workout, text: "t") == .text("ok"))

        let request = try #require(seen)
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        let body = try json(text)
        let configuration = try #require(body["generation_config"] as? [String: Any])
        let format = try #require(body["response_format"] as? [String: Any])
        #expect(request.url?.host() == "generativelanguage.googleapis.com")
        #expect(request.value(forHTTPHeaderField: "x-goog-api-key") == G.key)
        #expect(!text.contains(G.key) && request.url?.absoluteString.contains(G.key) == false)
        #expect(body["model"] as? String == "gemini-helium")
        #expect(body["store"] as? Bool == false)
        #expect(configuration["thinking_level"] as? String == "medium")
        #expect(configuration["max_output_tokens"] as? Int == 16_384)
        #expect(format["mime_type"] as? String == "application/json")
        #expect((format["schema"] as? [String: Any])?["required"] as? [String] == ["text"])
    }

    @Test func usageChargesThinkingAsOutput() async {
        let model = G.model(FakeSyncServer([G.route: [G.reply("ok")]]))

        _ = await model.write(G.prompt, use: .plan, text: "t")

        #expect(model.month[.plan] == GeminiUseTotal(count: 1, micros: G.measuredMicros))
        #expect(model.month.estimated == 0)
    }

    @Test func answerWithoutUsageChargesTheWorstCase() async {
        let model = G.model(FakeSyncServer([G.route: [G.reply("ok", usage: false)]]))

        _ = await model.write(G.prompt, use: .workout, text: "t")

        #expect(model.month.micros > 122_880)
        #expect(model.month.estimated == 1)
    }

    @Test func incompleteAnswerIsPaidAndNotUsed() async {
        let model = G.model(FakeSyncServer([G.route: [G.reply("{", status: "incomplete")]]))

        #expect(await model.write(G.prompt, use: .workout, text: "t") == .failed)
        #expect(model.month.micros == G.measuredMicros)
    }

    @Test(arguments: [
        (401, "{}", GeminiPauseReason.rejectedKey), (400, #"{"error":{"message":"API key not valid. Please pass a valid API key."}}"#, .rejectedKey),
        (402, "{}", .noCredit), (429, "{}", .busy), (503, "{}", .unavailable),
    ])
    func refusalIsFreeAndPauses(status: Int, body: String, reason: GeminiPauseReason) async {
        let server = FakeSyncServer([G.route: [.status(status, body)]])
        let model = G.model(server)

        #expect(await model.write(G.prompt, use: .conversation) == .blocked(.paused(reason)))
        #expect(await model.write(G.prompt, use: .conversation) == .blocked(.paused(reason)))

        #expect(server.requests.count == 1)
        #expect(model.month.micros == 0)
        #expect(model.month.texts == 0)
    }

    @Test func pauseEndsAndTheRejectedKeyWaitsForANewOne() async {
        var now = Self.now
        let server = FakeSyncServer([G.route: [.status(429, "{}"), .status(401, "{}"), G.reply("ok")]])
        let model = G.model(server) { now }

        _ = await model.write(G.prompt, use: .conversation)
        now += C.shortPause + 1
        _ = await model.write(G.prompt, use: .conversation)
        now += 90 * 86_400
        #expect(model.block(.conversation) == .paused(.rejectedKey))

        #expect(await model.save("outra-chave") == .valid)
        #expect(await model.write(G.prompt, use: .conversation) == .text("ok"))
    }

    @Test func offlineIsFreeAndLostChargesTheWorstCase() async {
        let offline = G.model(FakeSyncServer([G.route: [.offline]]))
        #expect(await offline.write(G.prompt, use: .workout, text: "t") == .offline)
        #expect(offline.month.micros == 0 && offline.block(.workout, text: "t") == nil)

        let lost = G.model(HookServer { _ in throw URLError(.timedOut) })
        #expect(await lost.write(G.prompt, use: .workout, text: "t") == .lost)
        #expect(lost.month.estimated == 1)
    }

    @Test func keyIsCheckedWithoutTokensBeforeSaving() async throws {
        let defaults = G.defaults()
        let server = FakeSyncServer([G.check: [.status(400, #"{"error":{"message":"API_KEY_INVALID"}}"#), .offline, .status(200, "{}")]])
        let model = G.model(server, defaults: defaults, key: nil, enabled: false)

        #expect(await model.save(" ") == .rejected)
        #expect(await model.save("errada") == .rejected)
        #expect(await model.save("certa") == .offline)
        #expect(!model.hasKey)
        #expect(await model.save("  certa \n") == .valid)

        #expect(model.isOn)
        #expect(server.requests == Array(repeating: G.check, count: 3))
        #expect(!"\(defaults.dictionaryRepresentation())".contains("certa"))
        model.removeKey()
        #expect(!model.hasKey && model.block(.conversation) == .off)
    }

    @Test func reservationLeftByACrashKeepsTheWorstCase() {
        let defaults = G.defaults()
        let ledger = GeminiLedger(defaults: defaults, device: "a")
        _ = ledger.reserve(.workout, micros: 150_000, text: "t", isBackfill: false, now: Self.now)

        #expect(G.model(FakeSyncServer(), defaults: defaults).month[.workout] == GeminiUseTotal(count: 1, micros: 150_000))
    }

    private func spend(_ ledger: GeminiLedger, _ use: GeminiUse, micros: Int, times: Int = 1, isBackfill: Bool = false, now: Date = Self.now) {
        for index in 0 ..< times {
            let reservation = ledger.reserve(use, micros: micros, text: use.isText ? "\(use)\(index)\(now)" : nil, isBackfill: isBackfill, now: now)
            ledger.settle(reservation, charge: .measured(micros), now: now)
        }
    }

    @Test func conversationHasItsOwnLimitInsideTheMonth() {
        let defaults = G.defaults()
        let model = G.model(FakeSyncServer(), defaults: defaults)
        spend(GeminiLedger(defaults: defaults, device: "a"), .conversation, micros: 990_000)

        #expect(model.block(.conversation) == .conversationLimit)
        #expect(model.block(.workout) == nil)
        #expect(model.month.texts == 0)
    }

    @Test func monthAndDayLimits() {
        let defaults = G.defaults()
        let ledger = GeminiLedger(defaults: defaults, device: "a")
        let model = G.model(FakeSyncServer(), defaults: defaults)
        spend(ledger, .workout, micros: 10_000, times: 3)
        #expect(model.block(.workout) == .dayLimit)
        #expect(model.block(.workout, isBackfill: true) == nil)

        spend(ledger, .plan, micros: 10_000, times: 18, isBackfill: true)
        #expect(model.block(.workout, isBackfill: true) == .backfillLimit)
        spend(ledger, .closing, micros: 2_960_000, isBackfill: true)
        #expect(model.block(.workout) == .monthLimit)
        #expect(model.block(.conversation) == .monthLimit)
    }

    @Test func limitsTurnWithTheMonth() {
        var now = Self.now
        let defaults = G.defaults()
        let model = G.model(FakeSyncServer(), defaults: defaults) { now }
        spend(GeminiLedger(defaults: defaults, device: "a"), .workout, micros: 3_200_000)
        #expect(model.block(.conversation) == .monthLimit)

        now = GeminiCalendar.nextMonth(after: now)
        #expect(model.block(.conversation) == nil && model.month.micros == 0)
    }

    @Test func quotaTurnsAtMidnightInThePacific() throws {
        let format = Date.ISO8601FormatStyle()
        let now = try format.parse("2026-12-31T07:30:00Z")

        #expect(GeminiCalendar.day(now).iso == "2026-12-30")
        #expect(GeminiCalendar.nextDay(after: now) == (try format.parse("2026-12-31T08:00:00Z")))
        #expect(GeminiCalendar.nextMonth(after: now) == (try format.parse("2027-01-01T08:00:00Z")))
    }

    @Test func twoDevicesShareTheSpending() async {
        let phone = G.defaults(), tablet = G.defaults()
        let first = G.model(FakeSyncServer([G.route: [G.reply("ok")]]), defaults: phone, device: "a")
        let second = G.model(FakeSyncServer([G.route: [G.reply("ok")]]), defaults: tablet, device: "b")
        for model in [first, second] { model.pull = { G.exchange([phone, tablet]) } }

        _ = await first.write(G.prompt, use: .workout, text: "1")
        _ = await second.write(G.prompt, use: .conversation)
        G.exchange([phone, tablet])

        #expect(first.month == second.month)
        #expect(first.month.micros == 2 * G.measuredMicros)
        #expect(DeviceSyncConstants.trackedPrefixes.contains(C.ledgerPrefix))
        #expect(!DeviceSyncConstants.trackedKeys.contains(C.keychainAccount))
    }

    @Test func sameTextOnTwoDevicesAtOnceIsPaidOnce() async {
        let phone = G.defaults(), tablet = G.defaults()
        let server = FakeSyncServer([G.route: [G.reply("ok")]])
        let first = G.model(server, defaults: phone, device: "a")
        let second = G.model(server, defaults: tablet, device: "b") { Self.now + 1 }
        var isNested = false
        var other: GeminiAnswer?
        first.pull = {
            G.exchange([phone, tablet])
            guard !isNested, !GeminiLedger(defaults: phone, device: "a").own.open.isEmpty else { return }
            isNested = true
            other = await second.write(G.prompt, use: .workout, text: "t")
            G.exchange([phone, tablet])
        }
        second.pull = { G.exchange([phone, tablet]) }

        #expect(await first.write(G.prompt, use: .workout, text: "t") == .text("ok"))
        #expect(other == .blocked(.inProgress))
        #expect(server.requests.count == 1)
    }

    @Test func eachTextIsWrittenAtMostTwice() async {
        let model = G.model(FakeSyncServer([G.route: [G.reply("ok")]]))

        for _ in 0 ..< 2 { #expect(await model.write(G.prompt, use: .workout, text: "t") == .text("ok")) }
        #expect(await model.write(G.prompt, use: .workout, text: "t") == .blocked(.alreadyWritten))
    }

    @Test func creditCountsFromThePurchaseAndExpiresInAYear() throws {
        let defaults = G.defaults()
        let model = G.model(FakeSyncServer(), defaults: defaults)
        let ledger = GeminiLedger(defaults: defaults, device: "a")
        spend(ledger, .conversation, micros: 100_000, now: Self.now - 3 * 86_400)
        spend(ledger, .conversation, micros: 200_000)
        #expect(model.balance == nil)

        model.setCredit(GeminiCredit(micros: 10_000_000, day: GeminiCalendar.day(Self.now).iso))
        let balance = try #require(model.balance)

        #expect(balance == GeminiCreditBalance(purchased: 10_000_000, remaining: 9_800_000, expires: "2027-03-10", isExpired: false))
        #expect(GeminiCreditBalance(GeminiCredit(micros: 1, day: "2024-02-29"), spent: 0, today: "2025-02-28")?.isExpired == true)
        #expect(DeviceSyncConstants.trackedKeys.contains(C.creditKey))
    }

    @Test func keyCheckedAfterSigningOutIsNotSaved() async {
        var model: GeminiModel?
        let server = HookServer { _ in
            model?.close()
            return .status(200, "{}")
        }
        model = G.model(server, key: nil, enabled: false)

        #expect(await model?.save("certa") == .unavailable)
        #expect(model?.hasKey == false && model?.isOn == false)
    }

    @Test(arguments: [GeminiUse.workout, .conversation])
    func whatTheFirstPullTurnsOffIsNotSent(use: GeminiUse) async {
        for removesKey in [true, false] {
            let defaults = G.defaults()
            let server = FakeSyncServer([G.route: [G.reply("ok")]])
            let model = G.model(server, defaults: defaults)
            model.pull = { [unowned model] in
                if removesKey { model.removeKey() } else { DetailedNarrativePreference(defaults: defaults).set(false) }
            }

            #expect(await model.write(G.prompt, use: use, text: use.isText ? "t" : nil) == .blocked(.off))
            #expect(server.requests.isEmpty && model.month.micros == 0)
        }
    }

    @Test func limitReachedOnTheOtherDeviceStopsTheConversation() async {
        let phone = G.defaults(), tablet = G.defaults()
        spend(GeminiLedger(defaults: tablet, device: "b"), .conversation, micros: 990_000)
        let server = FakeSyncServer([G.route: [G.reply("ok")]])
        let model = G.model(server, defaults: phone)
        model.pull = { G.exchange([phone, tablet]) }

        #expect(await model.write(G.prompt, use: .conversation) == .blocked(.conversationLimit))
        #expect(server.requests.isEmpty)
    }
}
