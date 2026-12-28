import Foundation

extension PredictionSeriesSelection {
    typealias C = PredictionSeriesConstants

    static let standard = PredictionSeriesSelection(shown: C.standard)

    init(stored: String) {
        let shown = Set(stored.split(separator: C.storageSeparator).compactMap { PredictionSeries(rawValue: String($0)) })
        self.shown = shown.contains(where: \.isLine) ? shown : C.standard
    }

    var stored: String {
        PredictionSeries.allCases.filter(shown.contains).map(\.rawValue).joined(separator: String(C.storageSeparator))
    }

    func drawable(available: Set<PredictionSeries>) -> PredictionSeriesSelection {
        shown.intersection(available).contains(where: \.isLine) ? self : .standard
    }

    func contains(_ series: PredictionSeries) -> Bool { shown.contains(series) }

    func toggling(_ series: PredictionSeries, available: Set<PredictionSeries>) -> PredictionSeriesSelection {
        guard shown.contains(series) else { return PredictionSeriesSelection(shown: shown.union([series])) }
        let remaining = shown.subtracting([series]).intersection(available)
        guard !series.isLine || remaining.contains(where: \.isLine) else { return self }
        return PredictionSeriesSelection(shown: shown.subtracting([series]))
    }

    static func available(in chart: ForecastChartData) -> [PredictionSeries] {
        PredictionSeries.allCases.filter { series in
            switch series {
            case .loop: !chart.loop.isEmpty
            case .garmin: !chart.garmin.isEmpty
            case .loopLastYear: !chart.loopLastYear.isEmpty
            case .garminLastYear: !chart.garminLastYear.isEmpty
            case .races: !chart.races.isEmpty
            }
        }
    }

    var showsTodayComparison: Bool { shown.contains(.garmin) }

    func lastYear(_ values: GarminLastYearValues?) -> GarminLastYearValues? {
        guard let values else { return nil }
        let loop = shown.contains(.loopLastYear) ? values.loop : nil
        let garmin = shown.contains(.garminLastYear) ? values.garmin : nil
        guard loop != nil || garmin != nil else { return nil }
        return GarminLastYearValues(loop: loop, garmin: garmin)
    }

    func lastYearLine(_ text: String?, comparesGarmin: Bool) -> String? {
        guard comparesGarmin else { return text }
        return shown.contains(.loopLastYear) ? text : nil
    }

    func chart(_ data: ForecastChartData) -> ForecastChartData {
        var filtered = data
        if !shown.contains(.loop) { filtered.loop = [] }
        if !shown.contains(.garmin) { filtered.garmin = [] }
        if !shown.contains(.loopLastYear) { filtered.loopLastYear = [] }
        if !shown.contains(.garminLastYear) { filtered.garminLastYear = [] }
        if !shown.contains(.races) { filtered.races = [] }
        return filtered
    }
}
