import Insights
import LoopCore

extension SharedHistory {
    func sharesRuns(since: Day?, until: Day? = nil) -> Bool {
        !localRuns.contains { day in since.map { day >= $0 } ?? true && until.map { day <= $0 } ?? true }
    }

    func sharesReadiness(from first: Day, to last: Day) -> Bool {
        let load = CalculationHistory.readinessLoad(from: first, to: last)
        return sharesNights(from: first, to: last) && sharesRuns(since: load.lowerBound, until: load.upperBound)
    }

    func sharesNights(from first: Day, to last: Day) -> Bool {
        let days = nights.filter { $0.key >= first && $0.key <= last }
        return !days.isEmpty && days.values.allSatisfy { $0 }
    }

    func shares(_ fact: SharedFact) -> Bool {
        fact.history.allSatisfy { history in
            switch history {
            case .runs(let since, let until): sharesRuns(since: since, until: until)
            case .readiness(let day): sharesReadiness(from: day, to: day)
            }
        }
    }

    func shared(_ facts: [SharedFact]) -> [String] { facts.filter(shares).map(\.text) }
}

extension SharedFact {
    static func make(_ text: String?, _ history: FactHistory...) -> SharedFact? {
        text.map { SharedFact(text: $0, history: history) }
    }
}

extension Optional where Wrapped == StrategyTarget {
    func history(today: Day) -> [FactHistory] {
        self?.source == .goal ? [] : [.runs(since: CalculationHistory.predictionStart(on: self?.frozenOn ?? today))]
    }
}
