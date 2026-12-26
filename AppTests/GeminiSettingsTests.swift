import Foundation
import LoopCore
import Testing
@testable import loop

@Suite struct GeminiSettingsTests {
    private typealias T = GeminiSpendingText

    static let month = GeminiMonth(uses: [
        .conversation: GeminiUseTotal(count: 32, micros: 320_000), .workout: GeminiUseTotal(count: 14, micros: 840_000),
        .plan: GeminiUseTotal(count: 3, micros: 120_000), .closing: GeminiUseTotal(count: 1, micros: 60_000),
    ])

    @Test func barsShareTheMonthAndAddUpToTheTotal() {
        let shares = GeminiUse.allCases.map { T.share($0, Self.month) }

        #expect(abs(shares.reduce(0, +) - 1) < 0.000_1)
        #expect(GeminiUse.allCases.map { Self.month[$0].micros }.reduce(0, +) == Self.month.micros)
        #expect(T.money(Self.month.micros) == "US$\u{a0}1,34")
        #expect(T.share(.plan, GeminiMonth()) == 0)
    }

    @Test func captionsReadInPortuguese() {
        #expect(T.caption(.conversation, Self.month) == "32 perguntas · até US$\u{a0}1,00 por mês")
        #expect(T.caption(.workout, Self.month) == "14 textos · US$\u{a0}0,06 cada")
        #expect(T.caption(.closing, Self.month) == "1 texto · US$\u{a0}0,06")
        #expect(T.caption(.closing, GeminiMonth()) == "nenhum texto neste mês")
    }

    @Test(arguments: [
        (28_750_000, false, GeminiCreditStatus.available), (3_000_000, false, .low), (0, false, .spent), (9_000_000, true, .expired),
    ])
    func creditStatus(remaining: Int, isExpired: Bool, status: GeminiCreditStatus) {
        let balance = GeminiCreditBalance(purchased: 30_090_000, remaining: remaining, expires: "2027-12-25", isExpired: isExpired)

        #expect(T.status(balance) == status)
        #expect(T.creditCaption(balance) == "de US$\u{a0}30,09 · \(isExpired ? "venceu" : "vence") em 25 de dezembro de 2027")
    }

    @Test func creditAcceptsCommaAndRejectsWhatIsNotAValue() {
        let day = Day(year: 2026, month: 12, day: 25)

        #expect(T.credit("30,09", day: day) == GeminiCredit(micros: 30_090_000, day: "2026-12-25"))
        #expect(T.credit("", day: day) == nil && T.credit("0", day: day) == nil && T.credit("abc", day: day) == nil && T.credit("99999999", day: day) == nil)
    }
}
