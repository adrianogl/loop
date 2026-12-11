import TrainingCore

public enum WeeklyReviewStatus: String, Sendable, Equatable, Codable {
    case done, partial, missed, off, extra, upcoming
}

public enum WeeklyReviewKind: Sendable, Equatable {
    case easy, quality, long, race
}

public struct WeeklyReviewHeat: Sendable, Equatable {
    public let temperature: Double
    public let dewPoint: Double?
    public let seconds: Int

    public init(temperature: Double, dewPoint: Double?, seconds: Int) {
        self.temperature = temperature
        self.dewPoint = dewPoint
        self.seconds = seconds
    }
}

public struct WeeklyReviewDay: Sendable, Equatable {
    public let weekday: String
    public let noun: String?
    public let kind: WeeklyReviewKind?
    public let plannedKm: Double?
    public let doneKm: Double?
    public let status: WeeklyReviewStatus
    public let score: Int?
    public let heat: WeeklyReviewHeat?
    public let offTarget: Bool

    public init(
        weekday: String, noun: String?, kind: WeeklyReviewKind?, plannedKm: Double?, doneKm: Double?, status: WeeklyReviewStatus,
        score: Int? = nil, heat: WeeklyReviewHeat? = nil, offTarget: Bool = false
    ) {
        self.weekday = weekday
        self.noun = noun
        self.kind = kind
        self.plannedKm = plannedKm
        self.doneKm = doneKm
        self.status = status
        self.score = score
        self.heat = heat
        self.offTarget = offTarget
    }
}

public struct WeeklyReviewCount: Sendable, Equatable {
    public let done: Int
    public let planned: Int

    public init(done: Int, planned: Int) {
        self.done = done
        self.planned = planned
    }
}

public struct WeeklyReviewRecovery: Sendable, Equatable {
    public let readiness: [Int]
    public let hrv: [Double]
    public let hrvRange: ClosedRange<Double>?
    public let sleepSeconds: [Int]
    public let load: Double?
    public let previousLoad: Double?
    public let acuteChronic: Double?

    public init(
        readiness: [Int] = [], hrv: [Double] = [], hrvRange: ClosedRange<Double>? = nil, sleepSeconds: [Int] = [],
        load: Double? = nil, previousLoad: Double? = nil, acuteChronic: Double? = nil
    ) {
        self.readiness = readiness
        self.hrv = hrv
        self.hrvRange = hrvRange
        self.sleepSeconds = sleepSeconds
        self.load = load
        self.previousLoad = previousLoad
        self.acuteChronic = acuteChronic
    }
}

public struct WeeklyReviewNext: Sendable, Equatable {
    public let index: Int?
    public let total: Int?
    public let reason: String?
    public let plannedKm: Double?
    public let longBefore: String?
    public let longAfter: String?

    public init(index: Int?, total: Int? = nil, reason: String?, plannedKm: Double?, longBefore: String? = nil, longAfter: String? = nil) {
        self.index = index
        self.total = total
        self.reason = reason
        self.plannedKm = plannedKm
        self.longBefore = longBefore
        self.longAfter = longAfter
    }
}

public struct WeeklyReviewInput: Sendable, Equatable {
    public let doneKm: Double
    public let plannedKm: Double?
    public let runs: Int
    public let plannedRuns: Int?
    public let days: [WeeklyReviewDay]
    public let strength: WeeklyReviewCount?
    public let recovery: WeeklyReviewRecovery
    public let next: WeeklyReviewNext

    public init(
        doneKm: Double, plannedKm: Double?, runs: Int, plannedRuns: Int?, days: [WeeklyReviewDay], strength: WeeklyReviewCount?,
        recovery: WeeklyReviewRecovery, next: WeeklyReviewNext
    ) {
        self.doneKm = doneKm
        self.plannedKm = plannedKm
        self.runs = runs
        self.plannedRuns = plannedRuns
        self.days = days
        self.strength = strength
        self.recovery = recovery
        self.next = next
    }
}

public struct WeeklyReviewSection: Sendable, Equatable {
    public let title: String
    public let text: String

    public init(title: String, text: String) {
        self.title = title
        self.text = text
    }
}
