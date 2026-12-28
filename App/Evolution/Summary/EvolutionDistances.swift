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

    static func route(meters: Double) -> EvolutionRoute {
        standardKind(meters: meters).map(EvolutionRoute.metric) ?? .raceForecast(meters)
    }

    static func label(meters: Double) -> String {
        if let kind = standardKind(meters: meters), let label = C.predictionLabels[kind] { return label }
        let kilometers = meters / C.metersPerKilometer
        return String(format: EvolutionVolumeConstants.kilometersFormat, TodayText.decimal(kilometers, fractionDigits: kilometers.rounded() == kilometers ? 0 : 1))
    }

    static func reference(meters: Double, source: EvolutionDistanceSource) -> ForecastReference {
        let record = EvolutionExtras.record(for: meters, in: source.records)?.seconds
        let goal = openGoal(source, meters: meters)
        guard let raceDay = source.raceDay, isSame(meters, source.outlook.distance) else {
            return ForecastReference(caption: goal.map(EvolutionSummaryText.goalCaption), target: goal?.targetSeconds, record: record)
        }
        return ForecastReference(
            isRace: true, caption: EvolutionSummaryText.raceCaption(day: raceDay, today: source.today),
            target: source.outlook.goalSeconds ?? goal?.targetSeconds, record: record
        )
    }

    private static func standardKind(meters: Double) -> MetricKind? {
        MetricKind.predictionKinds.first { kind in kind.predictionMeters.map { isSame(meters, $0) } ?? false }
    }

    private static func isSame(_ first: Double, _ second: Double) -> Bool {
        second > 0 && abs(first - second) / second <= C.sameDistanceTolerance
    }

    static func matches(_ first: Double, _ second: Double) -> Bool {
        second > 0 && abs(first - second) / second <= C.distanceTolerance
    }

    private static func raceDistance(_ source: EvolutionDistanceSource) -> EvolutionDistance? {
        guard source.raceDay != nil, let prediction = source.outlook.today else { return nil }
        return EvolutionDistance(
            meters: source.outlook.distance,
            label: source.outlook.label,
            isRace: true,
            today: prediction,
            change: source.racePoints.first.map { prediction - $0.value },
            reference: reference(meters: source.outlook.distance, source: source),
            points: source.racePoints
        )
    }

    private static func distance(_ kind: MetricKind, source: EvolutionDistanceSource, race: EvolutionDistance?) -> EvolutionDistance? {
        guard let meters = kind.predictionMeters, let card = source.cards[kind], let prediction = card.stats.current,
              race.map({ !matches(meters, $0.meters) }) ?? true
        else { return nil }
        let reference = reference(meters: meters, source: source)
        guard C.distanceKinds.contains(kind) || reference.target != nil else { return nil }
        return EvolutionDistance(
            meters: meters,
            label: C.predictionLabels[kind] ?? "",
            isRace: false,
            today: prediction,
            change: card.stats.change,
            reference: reference,
            points: card.points ?? card.chart.average
        )
    }

    private static func openGoal(_ source: EvolutionDistanceSource, meters: Double) -> GoalSnapshot? {
        source.goals.first { goal in
            guard case .time(let progress) = goal.progress else { return false }
            return progress.achievedOn == nil && goal.targetSeconds != nil && matches(goal.distanceKm * C.metersPerKilometer, meters)
        }
    }
}
