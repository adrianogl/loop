import Foundation
import GarminAPI
import LoopCore
import Storage
import SwiftData

public enum GarminRacePredictionSync {
    private typealias C = GarminRacePredictionSyncConstants

    @discardableResult
    public static func sync(
        container: ModelContainer,
        today: Day,
        fetch: @Sendable (Day, Day) async throws -> [RacePredictionDTO]
    ) async throws -> Int {
        let context = ModelContext(container)
        let range = fetchRange(lastDay: try lastStoredDay(in: context), today: today)
        let predictions = try await fetch(range.lowerBound, range.upperBound)
        return try upsert(predictions, in: context)
    }

    public static func fetchRange(lastDay: Day?, today: Day) -> ClosedRange<Day> {
        guard let lastDay else { return today.adding(days: 1 - C.initialDays)...today }
        return min(lastDay.adding(days: -C.overlapDays), today)...today
    }

    static func lastStoredDay(in context: ModelContext) throws -> Day? {
        var descriptor = FetchDescriptor<GarminRacePredictionRecord>(sortBy: [SortDescriptor(\.day, order: .reverse)])
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first.flatMap { Day(iso: $0.day) }
    }

    @discardableResult
    static func upsert(_ predictions: [RacePredictionDTO], in context: ModelContext) throws -> Int {
        guard let lower = predictions.map(\.day).min()?.iso, let upper = predictions.map(\.day).max()?.iso else { return 0 }
        let existing = try context.fetch(FetchDescriptor<GarminRacePredictionRecord>(
            predicate: #Predicate { $0.day >= lower && $0.day <= upper }
        ))
        var byDay = Dictionary(existing.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
        var changed = 0
        for prediction in predictions {
            let day = prediction.day.iso
            let record: GarminRacePredictionRecord
            if let found = byDay[day] {
                record = found
            } else {
                record = GarminRacePredictionRecord(day: day)
                context.insert(record)
                byDay[day] = record
            }
            record.time5K = prediction.time5K
            record.time10K = prediction.time10K
            record.timeHalfMarathon = prediction.timeHalfMarathon
            record.timeMarathon = prediction.timeMarathon
            record.updatedAt = .now
            changed += 1
        }
        try context.save()
        return changed
    }
}
