import Foundation
import Metrics

struct RacePhaseReading: Equatable, Sendable, Identifiable {
    let phase: RacePhase
    let first: Int
    let last: Int
    let pace: Double
    let climb: Double?
    let gain: Double?
    let paceGap: Double?

    var id: String { RacePageConstants.phaseKeys[phase] ?? "" }

    static func make(_ splits: [RaceSplit], climbs: [Int: Double], goalPace: Double?) -> [RacePhaseReading] {
        let kms = splits.count
        return RacePhase.allCases.compactMap { phase in
            let own = splits.filter { racePhase(index: $0.index, kms: kms) == phase }
            let kilometers = own.reduce(0) { $0 + $1.distance } / RacesConstants.metersPerKm
            guard let first = own.first, let last = own.last, kilometers > 0 else { return nil }
            let seconds = own.reduce(0) { $0 + $1.pace * $1.distance / RacesConstants.metersPerKm }
            let climb = own.compactMap { climbs[$0.index + 1] }
            return RacePhaseReading(
                phase: phase, first: first.index + 1, last: last.index + 1, pace: seconds / kilometers,
                climb: climb.isEmpty ? nil : climb.reduce(0, +), gain: goalPace.map { $0 * kilometers - seconds }, paceGap: goalPace.map { $0 - seconds / kilometers }
            )
        }
    }
}
