import LoopCore

enum FactHistory: Equatable, Sendable {
    case runs(since: Day?, until: Day? = nil)
    case readiness(Day)
}

struct SharedFact: Equatable, Sendable {
    let text: String
    var history: [FactHistory] = []
}

struct SharedHistory: Equatable, Sendable {
    var localRuns: [Day] = []
    var nights: [Day: Bool] = [:]
    var scores = false
}
