import Foundation

struct IntroTimeline: Equatable {
    var hasGauge: Bool

    private typealias C = IntroConstants

    var lapStart: Double { C.holdSeconds }
    var morphStart: Double { lapStart + C.lapSeconds }
    var drainStart: Double { morphStart + C.morphSeconds }
    var settleTime: Double { drainStart + C.drainSeconds }
    var flyStart: Double { settleTime + C.readSeconds }
    var landTime: Double { flyStart + C.flySeconds }
    var revealStart: Double { hasGauge ? landTime : morphStart + C.revealDelayWithoutGauge }
    var end: Double { revealStart + C.revealSeconds }

    func trackDim(_ time: Double) -> Double { Self.progress(time, start: lapStart, duration: C.trackDimSeconds) }
    func lap(_ time: Double) -> Double { Self.smooth(Self.progress(time, start: lapStart, duration: C.lapSeconds)) }
    func morph(_ time: Double) -> Double { hasGauge ? Self.smooth(Self.progress(time, start: morphStart, duration: C.morphSeconds)) : 0 }
    func drain(_ time: Double) -> Double { hasGauge ? Self.smooth(Self.progress(time, start: drainStart, duration: C.drainSeconds)) : 0 }
    func fly(_ time: Double) -> Double { hasGauge ? Self.smooth(Self.progress(time, start: flyStart, duration: C.flySeconds)) : 0 }
    func reveal(_ time: Double) -> Double { Self.smooth(Self.progress(time, start: revealStart, duration: C.revealSeconds)) }

    static func progress(_ time: Double, start: Double, duration: Double) -> Double {
        guard duration > 0 else { return time >= start ? 1 : 0 }
        return min(max((time - start) / duration, 0), 1)
    }

    static func smooth(_ value: Double) -> Double {
        value * value * (3 - 2 * value)
    }
}
