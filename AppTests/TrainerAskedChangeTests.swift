import Foundation
import Insights
import LoopCore
import Testing
@testable import loop

@Suite struct TrainerAskedChangeTests {
    private typealias R = TrainerAskedChangeReader
    private static let monday = Day(iso: "2026-11-02")!
    private static let days = (0 ..< 7).map { TrainerAskedDay(day: monday.adding(days: $0), weekday: "dia", workout: "Rodagem, 10 km") }

    private func change(_ action: String, _ days: [Int], question: String = "") -> TrainerAskedChange? {
        R.change("{\"action\":\"\(action)\",\"days\":\(days),\"question\":\"\(question)\"}", days: Self.days, today: Self.monday.adding(days: 2))
    }

    @Test func actionsBecomeOnlyWhatTheAppAlreadyDoes() {
        #expect(change("swapDays", [3, 5]) == .swap(Self.monday.adding(days: 2), Self.monday.adding(days: 4)))
        #expect(change("changeDay", [6, 7]) == .move(from: Self.monday.adding(days: 5), to: Self.monday.adding(days: 6)))
        #expect(change("shorten", [4]) == .edit(Self.monday.adding(days: 3)))
        #expect(change("lightWeek", []) == .lightWeek(Self.monday))
        #expect(change("pain", []) == .request(.pain, from: nil, until: nil))
        #expect(change("travel", [4, 6]) == .request(.travel, from: Self.monday.adding(days: 3), until: Self.monday.adding(days: 5)))
        #expect(change("travel", [1]) == .request(.travel, from: Self.monday.adding(days: 2), until: nil))
        #expect(change("unclear", [], question: "Para qual dia?") == .question("Para qual dia?"))
    }

    @Test func invalidAnswersFallBackToTheKeywords() {
        #expect(change("swapDays", [3]) == nil)
        #expect(change("swapDays", [3, 3]) == nil)
        #expect(change("changeDay", [3, 9]) == nil)
        #expect(change("shorten", []) == nil)
        for day in [Int.min, Int.max, 0, -1] { #expect(change("shorten", [day]) == nil) }
        #expect(R.change(#"{"action":"shorten","days":[1],"question":""}"#, days: [], today: Self.monday) == nil)
        #expect(change("runFaster", [1]) == nil)
        #expect(change("unclear", []) == nil)
        #expect(change("unclear", [], question: "Quer correr 12 km?") == nil)
        #expect(R.change("texto", days: Self.days, today: Self.monday) == nil)
    }

    @Test func promptCarriesDaysWithoutDatesAndTheRequestAsData() {
        let prompt = R.prompt("Troca sexta com sábado", days: Self.days)

        #expect(prompt.input.contains("Troca sexta com sábado") && !prompt.input.contains("2026"))
        #expect(!prompt.instructions.contains("Troca sexta"))
        #expect(prompt.thinking == .low && prompt.maxOutputTokens == 4_096)
    }
}
