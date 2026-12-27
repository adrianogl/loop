import Foundation
import Insights
import LoopCore
import Metrics

struct EvolutionDistance: Identifiable {
    let meters: Double
    let label: String
    let isRace: Bool
    let caption: String
    let today: Double
    let change: Double?
    let target: Double?
    let record: Double?
    let points: [ChartPoint]
    let events: [PredictionEvent]

    var id: Double { meters }
}

struct EvolutionDistanceSource {
    let outlook: RaceOutlook
    let raceDay: Day?
    let racePoints: [ChartPoint]
    let raceEvents: [PredictionEvent]
    let cards: [MetricKind: MetricCardData]
    let goals: [GoalSnapshot]
    let records: [PersonalRecord]
    let today: Day
}

enum EvolutionVolumeSpan: String, CaseIterable, Sendable {
    case week
    case month
}

struct EvolutionVolumeBar: Identifiable, Equatable, Sendable, Codable {
    let start: Day
    let kilometers: Double

    var id: Day { start }
}

struct EvolutionVolumeSummary: Equatable, Sendable, Codable {
    let recent: Double
    let bars: [EvolutionVolumeBar]

    var average: Double? {
        let closed = bars.dropLast()
        guard !closed.isEmpty else { return nil }
        return closed.reduce(0) { $0 + $1.kilometers } / Double(closed.count)
    }
}

struct EvolutionVolume: Equatable, Sendable, Codable {
    let weekly: EvolutionVolumeSummary
    let monthly: EvolutionVolumeSummary

    static let empty = EvolutionVolume(
        weekly: EvolutionVolumeSummary(recent: 0, bars: []), monthly: EvolutionVolumeSummary(recent: 0, bars: [])
    )
}

struct EvolutionPhaseSegment: Identifiable, Equatable {
    let name: String
    let start: Int
    let end: Int
    let isLight: Bool
    let isCurrent: Bool

    var id: Int { start }
    var count: Int { end - start + 1 }
}

struct EvolutionStrengthWeek: Identifiable, Equatable {
    let start: Day
    let count: Int

    var id: Day { start }

    static func average(_ weeks: [EvolutionStrengthWeek]) -> Double {
        let closed = weeks.count > 1 ? weeks.dropLast() : weeks[...]
        guard !closed.isEmpty else { return 0 }
        return (10 * Double(closed.reduce(0) { $0 + $1.count }) / Double(closed.count)).rounded() / 10
    }
}
