import Foundation

struct IntroTimeline: Equatable {
    var hasLanding: Bool

    private typealias C = IntroConstants

    var lapStart: Double { C.holdSeconds }
    var shrinkStart: Double { lapStart + C.lapSeconds }
    var lettersStart: Double { shrinkStart + C.lettersDelay }
    var flyStart: Double { lettersStart + C.lettersSeconds + C.flyDelay }
    var landTime: Double { flyStart + C.flySeconds }
    var revealStart: Double { hasLanding ? landTime - C.revealLead : flyStart }
    var end: Double { revealStart + C.revealSeconds }

    func lap(_ time: Double) -> Double { Self.smooth(Self.progress(time, start: lapStart, duration: C.lapSeconds)) }
    func shrink(_ time: Double) -> Double { Self.smooth(Self.progress(time, start: shrinkStart, duration: C.shrinkSeconds)) }
    func letters(_ time: Double) -> Double { Self.smooth(Self.progress(time, start: lettersStart, duration: C.lettersSeconds)) }
    func fly(_ time: Double) -> Double { hasLanding ? Self.smooth(Self.progress(time, start: flyStart, duration: C.flySeconds)) : 0 }
    func runner(_ time: Double) -> Double { 1 - Self.progress(time, start: flyStart, duration: C.runnerFadeSeconds) }
    func reveal(_ time: Double) -> Double { Self.smooth(Self.progress(time, start: revealStart, duration: C.revealSeconds)) }

    static func progress(_ time: Double, start: Double, duration: Double) -> Double {
        guard duration > 0 else { return time >= start ? 1 : 0 }
        return min(max((time - start) / duration, 0), 1)
    }

    static func smooth(_ value: Double) -> Double {
        value * value * (3 - 2 * value)
    }
}
