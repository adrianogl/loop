import Foundation
import Insights
import WorkoutAnalysis

enum DetailedKilometerText {
    private typealias C = DetailedKilometerConstants

    static func chart(_ analysis: DetailedAnalysis, paces: TrainerPaces?, metric: DetailedKilometerMetric) -> DetailedKilometerChart {
        let kilometers = analysis.kilometers(paces: paces)
        let values = kilometers.compactMap { amount($0, metric: metric) }
        let mean = metric == .pace ? analysis.current.pace.map { -$0 } : analysis.current.heartRate
        func share(_ value: Double) -> Double {
            guard let low = values.min(), let high = values.max() else { return 0 }
            let range = max(high - low, metric == .pace ? C.paceRange : C.heartRateRange)
            return min(max(1 - (high - value) / range * (1 - C.minimumShare), 0), 1)
        }
        let rows = kilometers.map { row in
            let notes = notes(row, analysis: analysis, lastId: kilometers.last?.id ?? row.id)
            return DetailedKilometerRow(
                id: row.id, label: label(row), value: value(row, metric: metric), share: amount(row, metric: metric).map(share) ?? 0, zone: row.zone,
                note: notes.isEmpty ? nil : notes.joined(separator: C.noteSeparator), spoken: spoken(row, notes: notes)
            )
        }
        return DetailedKilometerChart(rows: rows, average: mean.map(share), legend: legend(analysis, metric: metric))
    }

    static func strides(_ analysis: DetailedAnalysis, metric: DetailedKilometerMetric) -> DetailedStridesRow? {
        guard let strides = analysis.strides, strides.count > 0 else { return nil }
        let value = metric == .pace ? strides.paceSeconds.map(WorkoutFormat.clock) : strides.maxHeartRate.map { String(format: C.maxHeartRateFormat, whole($0)) }
        return DetailedStridesRow(title: stridesTitle(strides), value: value ?? PlanDoneConstants.missing)
    }

    static func stridesTitle(_ strides: DetailedStrides) -> String {
        guard let meters = strides.meters.map(WorkoutFormat.blockDistance) else { return String(format: strides.count == 1 ? C.strideFormat : C.stridesFormat, strides.count) }
        if strides.isHills { return String(format: TrainerHillsText.sprintsTitleFormat, strides.count, meters) }
        return String(format: strides.count == 1 ? C.sizedStrideFormat : C.sizedStridesFormat, strides.count, meters)
    }

    private static func amount(_ row: DetailedKilometer, metric: DetailedKilometerMetric) -> Double? {
        metric == .pace ? -row.split.paceSeconds : row.split.heartRate
    }

    private static func value(_ row: DetailedKilometer, metric: DetailedKilometerMetric) -> String {
        metric == .pace ? WorkoutFormat.clock(row.split.paceSeconds) : row.split.heartRate.map { "\(whole($0))" } ?? PlanDoneConstants.missing
    }

    private static func label(_ row: DetailedKilometer) -> String {
        if let meters = row.partialMeters { return WorkoutFormat.blockDistance(meters) }
        return row.id == 1 ? String(format: C.kilometerFormat, row.id) : "\(row.id)"
    }

    private static func notes(_ row: DetailedKilometer, analysis: DetailedAnalysis, lastId: Int) -> [String] {
        let climb = row.isClimb ? String(format: C.climbFormat, whole(row.split.climb), WorkoutFormat.clock(row.split.levelPace)) : nil
        let pauses = zip(analysis.pauseKilometers, analysis.pauseSeconds).filter { min(Int($0.0) + 1, lastId) == row.id }.map { WorkoutFormat.clock($0.1) }
        let pause = pauses.isEmpty ? nil : String(format: pauses.count == 1 ? C.pauseFormat : C.pausesFormat, pauses.formatted(.list(type: .and).locale(WorkoutFormat.locale)))
        return [climb, pause].compactMap { $0 }
    }

    private static func spoken(_ row: DetailedKilometer, notes: [String]) -> String {
        let name = row.partialMeters.map { String(format: C.lastMetersFormat, WorkoutFormat.blockDistance($0)) } ?? String(format: C.kilometerFormat, row.id)
        let numbers = [WorkoutFormat.clock(row.split.paceSeconds) + EvolutionConstants.perKilometerSuffix, row.split.heartRate.map { String(format: C.heartRateFormat, whole($0)) }].compactMap { $0 }
        return ([name] + numbers + notes).joined(separator: C.spokenSeparator)
    }

    private static func legend(_ analysis: DetailedAnalysis, metric: DetailedKilometerMetric) -> String {
        let noun = DetailedKindNoun.of(analysis.kind)
        let mean = metric == .pace
            ? analysis.current.pace.map { WorkoutFormat.clock($0) + EvolutionConstants.perKilometerSuffix }
            : analysis.current.heartRate.map { String(format: C.beatsFormat, whole($0)) }
        return [mean.map { String(format: C.averageFormat, noun.form("do", "da"), noun.singular, $0) }, metric == .pace ? C.paceDirection : C.heartRateDirection]
            .compactMap { $0 }.joined(separator: " ")
    }

    private static func whole(_ value: Double) -> Int { Int(value.rounded()) }
}
