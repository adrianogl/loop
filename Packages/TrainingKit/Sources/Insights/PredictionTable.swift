import Metrics
import TrainingCore

private let predictionTableCache = MemoCache<PredictionTableKey, [Day: [Double: Double]]>(
    capacity: InsightsConstants.predictionTableCacheCapacity
)

public func predictionTable(distances: [Double], efforts: [Effort], days: [Day]) -> [Day: [Double: Double]] {
    predictionTableCache.value(for: PredictionTableKey(distances: distances, efforts: efforts, days: days)) {
        distances.reduce(into: [:]) { table, distance in
            for (day, seconds) in predictions(distance: distance, efforts: efforts, on: days) {
                table[day, default: [:]][distance] = seconds
            }
        }
    }
}
