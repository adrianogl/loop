import Foundation
import Insights
import LoopCore
import Metrics

extension ForecastChartData {
    private typealias G = GarminComparisonConstants

    static func make(
        label: String, today: Double, history: [(Day, Double)], events: [PredictionEvent], raceDays: [Day],
        lastYear: [(Day, Double)] = [], garmin: GarminPredictionSeries? = nil
    ) -> ForecastChartData {
        let raceDays = Set(raceDays).union(events.filter { $0.kind == .race }.map(\.day))
        return ForecastChartData(
            label: label,
            today: today,
            loop: EvolutionForecastSeries.line(history, events: events, raceDays: raceDays),
            races: races(history, days: raceDays),
            garmin: points(garmin?.points ?? []),
            loopLastYear: points(lastYear),
            garminLastYear: points(garmin?.lastYear ?? [])
        )
    }

    var selectable: [ChartPoint] {
        [loop, garmin, loopLastYear, garminLastYear].first { !$0.isEmpty } ?? []
    }

    var labelledRaces: Set<Date> {
        guard let first = loop.first?.date, let last = loop.last?.date else { return [] }
        let gap = last.timeIntervalSince(first) * EvolutionForecastConstants.raceLabelGapFraction
        return races.reduce(into: (days: Set<Date>(), last: Date.distantPast)) { result, race in
            guard race.date.timeIntervalSince(result.last) >= gap else { return }
            result.days.insert(race.date)
            result.last = race.date
        }.days
    }

    func scale(reference: ForecastReference) -> EvolutionForecastScale {
        let lines = [loop, races, garmin, loopLastYear, garminLastYear].flatMap { $0.map(\.value) }
        return EvolutionForecastSeries.scale(values: lines + [reference.target, reference.record].compactMap { $0 }, today: today)
    }

    func selection(at date: Date) -> ForecastSelection? {
        guard let index = EvolutionForecastSeries.nearest(selectable, to: date) else { return nil }
        let day = selectable[index].date
        return ForecastSelection(
            date: day,
            loop: value(loop, on: day),
            garmin: value(garmin, on: day),
            loopLastYear: value(loopLastYear, on: day),
            garminLastYear: value(garminLastYear, on: day)
        )
    }

    private func value(_ points: [ChartPoint], on day: Date) -> Double? {
        let tolerance = Double(G.selectionToleranceDays) * G.secondsPerDay
        return EvolutionForecastSeries.nearest(points, to: day).flatMap { index in
            abs(points[index].date.timeIntervalSince(day)) <= tolerance ? points[index].value : nil
        }
    }

    private static func points(_ values: [(Day, Double)]) -> [ChartPoint] {
        values.map { ChartPoint(date: $0.0.chartDate, value: $0.1) }
    }

    private static func races(_ history: [(Day, Double)], days: Set<Day>) -> [ChartPoint] {
        guard let first = history.first?.0, let last = history.last?.0 else { return [] }
        return days.filter { $0 >= first && $0 <= last }.sorted().compactMap { day in
            history.last { $0.0 <= day }.map { ChartPoint(date: day.chartDate, value: $0.1) }
        }
    }
}
