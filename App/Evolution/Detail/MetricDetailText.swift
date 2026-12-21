import Foundation

enum MetricDetailText {
    typealias C = MetricDetailConstants

    @MainActor
    static func sentence(model: MetricDetailModel) -> (primary: String, secondary: String?) {
        guard model.hasData, let stats = model.stats else { return (C.noDataPrimary, EvolutionConstants.detailNoData) }
        let change = model.change
        let primary = change.map { $0.trend == .same ? EvolutionConstants.noChange.prefix(1).uppercased() + EvolutionConstants.noChange.dropFirst() + "." : String(format: C.changeFormat, capitalized($0.text)) }
            ?? String(format: C.averageFormat, EvolutionText.value(stats.average, EvolutionConstants.metricFormats[model.kind]))
        if let today = model.garminToday {
            return (primary, String(format: C.garminFormat, today.garmin))
        }
        let average = String(format: C.averageFormat, EvolutionText.value(stats.average, EvolutionConstants.metricFormats[model.kind]))
        return (primary, change == nil ? nil : average)
    }

    private static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }
}
