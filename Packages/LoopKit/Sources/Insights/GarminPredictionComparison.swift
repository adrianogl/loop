import Foundation
import LoopCore
import Storage
import SwiftData

public extension MetricKind {
    static let garminPredictionKinds: [MetricKind] = [.prediction5k, .prediction10k, .predictionHalf, .predictionFull]

    var comparesWithGarmin: Bool { Self.garminPredictionKinds.contains(self) }

    func garminSeconds(_ record: GarminRacePredictionRecord) -> Int? {
        switch self {
        case .prediction5k: record.time5K
        case .prediction10k: record.time10K
        case .predictionHalf: record.timeHalfMarathon
        case .predictionFull: record.timeMarathon
        default: nil
        }
    }
}

public func garminPredictionSeries(_ kind: MetricKind, context: ModelContext, start: Day, today: Day) throws -> GarminPredictionSeries {
    guard kind.comparesWithGarmin else { return GarminPredictionSeries(points: [], lastYear: []) }
    let yearDays = InsightsConstants.yearDays
    let values = try garminValues(kind, context: context, from: start.adding(days: -yearDays), through: today)
    return GarminPredictionSeries(
        points: values.filter { $0.0 >= start },
        lastYear: shiftedOneYear(values, start: start, today: today)
    )
}

public func latestGarminPrediction(_ kind: MetricKind, context: ModelContext, today: Day) throws -> Double? {
    guard kind.comparesWithGarmin else { return nil }
    let upper = today.iso
    var descriptor = FetchDescriptor<GarminRacePredictionRecord>(
        predicate: #Predicate { $0.day <= upper },
        sortBy: [SortDescriptor(\.day, order: .reverse)]
    )
    descriptor.fetchLimit = GarminPredictionComparisonConstants.latestLookbackRecords
    return try context.fetch(descriptor).lazy.compactMap { kind.garminSeconds($0) }.first { $0 > 0 }.map(Double.init)
}

public func shiftedOneYear(_ values: [(Day, Double)], start: Day, today: Day) -> [(Day, Double)] {
    let yearDays = InsightsConstants.yearDays
    let lower = start.adding(days: -yearDays)
    let upper = today.adding(days: -yearDays)
    return values.filter { $0.0 >= lower && $0.0 <= upper }.map { ($0.0.adding(days: yearDays), $0.1) }
}

public func predictionDifferences(loop: [(Day, Double)], garmin: [(Day, Double)]) -> [(Day, Double)] {
    let garminByDay = Dictionary(garmin.map { ($0.0, $0.1) }, uniquingKeysWith: { _, last in last })
    return loop.compactMap { day, value in garminByDay[day].map { (day, $0 - value) } }
}

public func predictionDifferenceRange(loop: [(Day, Double)], garmin: [(Day, Double)]) -> ClosedRange<Double>? {
    let differences = predictionDifferences(loop: loop, garmin: garmin).map { $0.1.rounded() }
    guard let low = differences.min(), let high = differences.max() else { return nil }
    return low...high
}

private func garminValues(_ kind: MetricKind, context: ModelContext, from lower: Day, through upper: Day) throws -> [(Day, Double)] {
    let lowerISO = lower.iso
    let upperISO = upper.iso
    let records = try context.fetch(FetchDescriptor<GarminRacePredictionRecord>(
        predicate: #Predicate { $0.day >= lowerISO && $0.day <= upperISO },
        sortBy: [SortDescriptor(\.day)]
    ))
    return records.compactMap { record in
        guard let day = Day(iso: record.day), let seconds = kind.garminSeconds(record), seconds > 0 else { return nil }
        return (day, Double(seconds))
    }
}
