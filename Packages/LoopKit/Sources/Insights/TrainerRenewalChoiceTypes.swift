import Foundation
import LoopCore

public enum TrainerRenewalOption: String, Codable, Sendable {
    case fewerRuns
    case startNow
    case easyWeek
    case keepPeak
}

public struct TrainerRenewalChoice: Codable, Sendable, Equatable {
    public var cycle: Int
    public var option: TrainerRenewalOption
    public var startMeters: Double
    public var peakMeters: Double
    public var weekday: Int?
    public var easyWeek: Day?
    public var heldLong: Double?
    public var cappedLong: Double?

    public init(
        cycle: Int, option: TrainerRenewalOption, startMeters: Double, peakMeters: Double, weekday: Int? = nil, easyWeek: Day? = nil,
        heldLong: Double? = nil, cappedLong: Double? = nil
    ) {
        self.cycle = cycle
        self.option = option
        self.startMeters = startMeters
        self.peakMeters = peakMeters
        self.weekday = weekday
        self.easyWeek = easyWeek
        self.heldLong = heldLong
        self.cappedLong = cappedLong
    }
}

public struct TrainerMissedRuns: Codable, Sendable, Equatable {
    public var done: Int
    public var total: Int
    public var needed: Int

    public init(done: Int, total: Int, needed: Int) {
        self.done = done
        self.total = total
        self.needed = needed
    }
}

public struct TrainerFewerRuns: Sendable, Equatable {
    public var weekday: Int
    public var runs: Int
    public var startMeters: Double
    public var peakMeters: Double
}

public struct TrainerEasyWeekOffer: Sendable, Equatable {
    public var meters: Double
    public var cycleStart: Day
    public var keptPeakMeters: Double
}

public enum TrainerRenewalOffer: Sendable, Equatable {
    case fewerRuns(TrainerFewerRuns)
    case easyWeek(TrainerEasyWeekOffer)
}
