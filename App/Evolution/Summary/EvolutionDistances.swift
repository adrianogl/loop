import Foundation
import Insights
import LoopCore

enum EvolutionDistances {
    private typealias C = EvolutionSummaryConstants

    static func make(_ source: EvolutionDistanceSource) -> [EvolutionDistance] {
        let race = raceDistance(source)
        let others = MetricKind.predictionKinds.compactMap { distance($0, source: source, race: race) }
        return [race].compactMap { $0 } + others.sorted { $0.meters < $1.meters }
    }

    static func initial(_ distances: [EvolutionDistance]) -> EvolutionDistance? {
        distances.first(where: \.isRace) ?? distances.first { $0.target != nil } ?? distances.first
    }

    static func rows(_ distances: [EvolutionDistance], columns: Int) -> [[EvolutionDistance]] {
        let others = distances.filter { !$0.isRace }
        return distances.filter(\.isRace).map { [$0] } + stride(from: 0, to: others.count, by: columns).map { Array(others[$0..<min($0 + columns, others.count)]) }
    }

    static func matches(_ first: Double, _ second: Double) -> Bool {
        second > 0 && abs(first - second) / second <= C.distanceTolerance
    }

    private static func raceDistance(_ source: EvolutionDistanceSource) -> EvolutionDistance? {
        guard let raceDay = source.raceDay, let prediction = source.outlook.today else { return nil }
        let points = source.racePoints
        return EvolutionDistance(
            meters: source.outlook.distance,
            label: source.outlook.label,
            isRace: true,
            caption: EvolutionSummaryText.raceCaption(day: raceDay, today: source.today),
            today: prediction,
            change: points.first.map { prediction - $0.value },
            target: source.outlook.goalSeconds ?? openGoal(source, meters: source.outlook.distance)?.targetSeconds,
            record: EvolutionExtras.record(for: source.outlook.distance, in: source.records)?.seconds,
            points: points,
            events: source.raceEvents
        )
    }

    private static func distance(_ kind: MetricKind, source: EvolutionDistanceSource, race: EvolutionDistance?) -> EvolutionDistance? {
        guard let meters = kind.predictionMeters, let card = source.cards[kind], let prediction = card.stats.current,
              race.map({ !matches(meters, $0.meters) }) ?? true
        else { return nil }
        let goal = openGoal(source, meters: meters)
        guard C.distanceKinds.contains(kind) || goal != nil else { return nil }
        return EvolutionDistance(
            meters: meters,
            label: C.predictionLabels[kind] ?? "",
            isRace: false,
            caption: EvolutionSummaryText.goalCaption(goal),
            today: prediction,
            change: card.stats.change,
            target: goal?.targetSeconds,
            record: EvolutionExtras.record(for: meters, in: source.records)?.seconds,
            points: card.points ?? card.chart.average,
            events: card.events ?? []
        )
    }

    private static func openGoal(_ source: EvolutionDistanceSource, meters: Double) -> GoalSnapshot? {
        source.goals.first { goal in
            guard case .time(let progress) = goal.progress else { return false }
            return progress.achievedOn == nil && goal.targetSeconds != nil && matches(goal.distanceKm * C.metersPerKilometer, meters)
        }
    }
}
