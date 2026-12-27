import Foundation
import Insights
import LoopCore

struct MetricChartMarker: Sendable, Identifiable, Codable {
    let date: Date
    let name: String

    var id: Date { date }
}

struct MetricChartData: Sendable, Codable {
    var kind: MetricKind
    var daily: [ChartPoint]
    var average: [ChartPoint]
    var lastYear: [ChartPoint]
    var normalBand: ClosedRange<Double>?
    var markers: [MetricChartMarker]
    var todayDate: Date
    var comparesGarmin = false
    var garmin: [ChartPoint] = []
    var garminLastYear: [ChartPoint] = []

    var isEmpty: Bool { average.isEmpty && daily.isEmpty }

    var xRange: ClosedRange<Date>? {
        let dates = (daily + average + garmin).map(\.date)
        guard let first = dates.min(), let last = dates.max() else { return nil }
        return first...last
    }

    static func make(
        series: MetricSeries, garmin: GarminPredictionSeries? = nil, markers: [RaceMarker], today: Day, compact: Bool
    ) -> MetricChartData {
        let comparesGarmin = series.kind.comparesWithGarmin
        let average = series.trend.map { ChartPoint(date: $0.0.chartDate, value: $0.1) }
        let first = average.first?.date ?? today.chartDate
        let visibleMarkers = compact ? [] : markers
            .map { MetricChartMarker(date: $0.day.chartDate, name: $0.name) }
            .filter { $0.date >= first && $0.date <= today.chartDate }
            .sorted { $0.date < $1.date }
        return MetricChartData(
            kind: series.kind,
            daily: compact || comparesGarmin || (series.trendRule == .rolling && series.points.count > 1) ? [] : series.points.map { ChartPoint(date: $0.0.chartDate, value: $0.1) },
            average: compact ? downsample(average, limit: EvolutionConstants.compactPointLimit) : average,
            lastYear: compact ? [] : series.lastYear.map { ChartPoint(date: $0.0.chartDate, value: $0.1) },
            normalBand: series.normalBand,
            markers: visibleMarkers,
            todayDate: today.chartDate,
            comparesGarmin: comparesGarmin,
            garmin: compact ? [] : (garmin?.points ?? []).map { ChartPoint(date: $0.0.chartDate, value: $0.1) },
            garminLastYear: compact ? [] : (garmin?.lastYear ?? []).map { ChartPoint(date: $0.0.chartDate, value: $0.1) }
        )
    }

    var hasGarmin: Bool { !garmin.isEmpty || !garminLastYear.isEmpty }

    func selection(at date: Date) -> MetricChartSelection? {
        let day = Day.today(now: date).chartDate
        let loop = Self.nearest(average, to: day)
        let garminValue = Self.nearest(garmin, to: day)
        let loopLastYear = Self.nearest(lastYear, to: day)
        let garminLastYearValue = Self.nearest(garminLastYear, to: day)
        guard loop != nil || garminValue != nil || loopLastYear != nil || garminLastYearValue != nil else { return nil }
        return MetricChartSelection(
            date: day,
            loop: loop,
            garmin: garminValue,
            loopLastYear: loopLastYear,
            garminLastYear: garminLastYearValue
        )
    }

    private static func nearest(_ points: [ChartPoint], to date: Date) -> Double? {
        let tolerance = Double(GarminComparisonConstants.selectionToleranceDays) * GarminComparisonConstants.secondsPerDay
        return points
            .min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
            .flatMap { abs($0.date.timeIntervalSince(date)) <= tolerance ? $0.value : nil }
    }

    static func downsample(_ points: [ChartPoint], limit: Int) -> [ChartPoint] {
        guard points.count > limit, limit > 1 else { return points }
        let step = Double(points.count - 1) / Double(limit - 1)
        return (0..<limit).map { points[Int((Double($0) * step).rounded())] }
    }
}
