import Foundation
import LoopCore
import RemoteSync
import Testing
@testable import loop

@MainActor
@Suite struct NarrativeSpendingTests {
    static let normal = NarrativeSpending(
        month: "2026-12", spentUsd: 0.84, limitUsd: 3.2, texts: 21, textLimit: 40, averageUsd: 0.04,
        history: [NarrativeMonth(month: "2026-11", spentUsd: 0.96, texts: 24), NarrativeMonth(month: "2025-12", spentUsd: 0.04, texts: 1)]
    )
    static let reached = NarrativeSpending(month: "2026-12", spentUsd: 3.16, limitUsd: 3.2, texts: 38, textLimit: 40, averageUsd: 0.08, history: normal.history)

    static let today = Day(year: 2026, month: 12, day: 10)
    static let credited = with(NarrativeCredit(totalUsd: 20, remainingUsd: 18, expiresOn: "2027-10-15"))
    static let creditLow = with(NarrativeCredit(totalUsd: 20, remainingUsd: 2.4, expiresOn: "2027-10-15"))
    static let bothWarnings = with(NarrativeCredit(totalUsd: 20, remainingUsd: 2.4, expiresOn: "2027-10-15"), base: reached)

    private static func with(_ credit: NarrativeCredit, base: NarrativeSpending = normal) -> NarrativeSpending {
        var spending = base
        spending.credit = credit
        return spending
    }

    private typealias T = NarrativeSpendingText
    private static let route = "GET /api/v1/narratives/spending"

    private func client(_ server: FakeSyncServer) -> AdminClient {
        AdminClient(baseURL: URL(string: "https://example.test")!, token: "t", transport: server)
    }

    @Test func valuesReadInPortuguese() {
        #expect(T.money(0.84) == "US$\u{a0}0,84")
        #expect(T.limit(Self.normal) == "de US$\u{a0}3,20 em dezembro")
        #expect(T.history(Self.normal.history[0], current: Self.normal.month) == "Novembro · 24 textos")
        #expect(T.history(Self.normal.history[1], current: Self.normal.month) == "Dezembro de 2025 · 1 texto")
        #expect(T.limitDetail(Self.reached) == "Até 1º de janeiro, as análises usam o texto do app, sem custo.")
    }

    @Test func limitIsReachedByTextsOrByTheNextTextNotFitting() {
        var texts = Self.normal
        texts.texts = 40

        #expect(!T.isLimitReached(Self.normal))
        #expect(T.isLimitReached(Self.reached))
        #expect(T.isLimitReached(texts))
    }

    @Test func failureCanBeTriedAgain() async throws {
        let body = try #require(String(data: JSONEncoder().encode(Self.normal), encoding: .utf8))
        let server = FakeSyncServer([Self.route: [.offline, .status(403, #"{"error":"forbidden"}"#), .status(200, body)]])
        let client = client(server)
        let model = NarrativeSpendingModel(client: { client })

        await model.load()
        #expect(model.state == .failed)
        await model.load()
        #expect(model.state == .failed)
        await model.load()
        #expect(model.state == .loaded(Self.normal))
    }

    @Test(arguments: [
        (18.0, "2027-10-15", NarrativeCreditStatus.available, nil, 18.0, "vence"), (3.2, "2027-10-15", .available, nil, 3.2, "vence"),
        (3.19, "2027-10-15", .low, "Crédito acabando.", 3.19, "vence"), (0, "2027-10-15", .spent, "Crédito esgotado.", 0, "vence"),
        (18, "2026-12-10", .available, nil, 18, "vence"), (18, "2026-12-09", .expired, "Crédito vencido.", 0, "venceu"),
        (0, "2026-12-09", .expired, "Crédito vencido.", 0, "venceu"),
    ] as [(Double, String, NarrativeCreditStatus, String?, Double, String)])
    func creditStates(remaining: Double, expiresOn: String, status: NarrativeCreditStatus, warning: String?, shown: Double, verb: String) {
        let credit = NarrativeCredit(totalUsd: 20, remainingUsd: remaining, expiresOn: expiresOn)
        let result = T.creditStatus(credit, limitUsd: 3.2, today: Self.today)

        #expect(result == status)
        #expect(T.creditWarning(result) == warning)
        #expect(T.creditUsd(credit, status: result) == shown)
        #expect(T.creditShare(credit, status: result) == shown / 20)
        #expect(T.creditCaption(credit, status: result).contains("· \(verb) em "))
    }

    @Test func creditCaptionReadsInPortuguese() {
        func caption(_ day: String) -> String { T.creditCaption(NarrativeCredit(totalUsd: 20.5, remainingUsd: 18, expiresOn: day), status: .available) }

        #expect(caption("2027-10-15") == "de US$\u{a0}20,50 · vence em 15 de outubro de 2027")
        #expect(caption("2027-03-01") == "de US$\u{a0}20,50 · vence em 1º de março de 2027")
        #expect(caption("") == "de US$\u{a0}20,50")
    }

    @Test func spendingFromAServerWithoutCreditStillLoads() async throws {
        let body = #"{"month":"2026-12","spentUsd":0.84,"limitUsd":3.2,"texts":21,"textLimit":40,"averageUsd":0.04,"failed":0,"estimated":0,"history":[]}"#
        let client = client(FakeSyncServer([Self.route: [.status(200, body)]]))
        let model = NarrativeSpendingModel(client: { client })

        await model.load()

        guard case .loaded(let spending) = model.state else { return #expect(Bool(false)) }
        #expect(spending.credit == nil)
    }
}
