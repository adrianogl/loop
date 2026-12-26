import Foundation
import WorkoutAnalysis

struct DetailedNarrativeLaps {
    private typealias C = DetailedNarrativeFallbackConstants

    private let rep: DetailedRep
    private let reading: DetailedPaceReading

    init?(_ rep: DetailedRep) {
        guard let reading = DetailedPaceReading(rep.laps.map(\.pace)) else { return nil }
        self.rep = rep
        self.reading = reading
    }

    var shape: DetailedPaceShape? { isLoss && (climbWeighs || staysInTarget || isNeverSlower) ? nil : reading.shape }

    var sentences: [String] {
        let first = pace(reading.first)
        let last = pace(reading.last)
        let slowest = pace(reading.slowest)
        let fastest = pace(reading.fastest)
        let fullOne = rep.dropsLastLap ? C.fullLapOne : ""
        let fullMany = rep.dropsLastLap ? C.fullLapMany : ""
        if reading.shape == .steady {
            return [fastest == slowest ? String(format: C.lapSameFormat, fullMany, first) : String(format: C.lapSteadyFormat, fullMany, fastest, slowest)]
        }
        if reading.shape == .built { return [String(format: C.lapBuiltFormat, first, fullOne, last)] }
        if staysInTarget { return [String(format: C.lapInsideFormat, fullMany, fastest, slowest)] }
        if isLoss, climbWeighs { return [String(format: startsDownhill ? C.lapReliefFormat : C.lapClimbFormat, first, fullOne, last)] }
        if isNeverSlower { return [String(format: C.lapNeutralFormat, first, fullOne, last)] }
        switch reading.shape {
        case .recovered: return [String(format: C.lapRecoveredFormat, slowest, fullOne, last)]
        case .partlyRecovered: return [String(format: C.lapPartlyRecoveredFormat, slowest, fullOne, last)]
        case .faded, .settled: return [String(format: C.lapFadedFormat, first, fullOne, last)]
        case .uneven, .steady, .built: return [String(format: C.lapUnevenFormat, fullMany, fastest, slowest)]
        }
    }

    var advice: DetailedAdvice? {
        shape.map { [.faded, .settled, .partlyRecovered].contains($0) } == true && rep.laps.count >= C.minimumAdviceRepeats && rep.place != .unfinished ? .startEasier : nil
    }

    var ends: (first: String, last: String) { (pace(reading.first), pace(reading.last)) }

    var descentHelps: Bool {
        let first = rep.laps[reading.first]
        let last = rep.laps[reading.last]
        return last.pace < first.pace && first.levelPace - last.levelPace < C.climbStep
    }

    private var isLoss: Bool { [.faded, .settled, .partlyRecovered].contains(reading.shape) }
    var staysInTarget: Bool { rep.laps.allSatisfy { $0.place == .inside } }
    private var isNeverSlower: Bool { rep.laps.allSatisfy { $0.place == .inside || $0.place == .faster } }

    private var startsDownhill: Bool { rep.laps[reading.first].levelPace > rep.laps[reading.first].pace }

    private var climbWeighs: Bool {
        let first = rep.laps[reading.first]
        let last = rep.laps[reading.last]
        let change = last.pace - first.pace
        let climb = change - (last.levelPace - first.levelPace)
        return change > 0 && (climb >= C.climbStep || climb * 2 > change)
    }

    private func pace(_ index: Int) -> String { WorkoutFormat.clock(rep.laps[index].pace) }
}
