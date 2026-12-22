import Foundation
import LoopCore
import Storage
import SwiftData

public func yearTotals(context: ModelContext, year: Int) throws -> YearTotals {
    let calendar = Calendar(identifier: .gregorian)
    guard let lower = calendar.date(from: DateComponents(year: year, month: 1, day: 0)),
          let upper = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 2)) else { return YearTotals() }
    let records = try context.fetch(FetchDescriptor<ActivityRecord>(
        predicate: #Predicate<ActivityRecord> { $0.start >= lower && $0.start < upper },
        sortBy: [SortDescriptor(\ActivityRecord.start, order: .reverse)]
    )).filter { activityDay($0).year == year }
    let runs = records.filter { ActivityTypeKey.isRun($0.typeKey) }
    let strength = records.filter { ActivityTypeKey.isStrength($0.typeKey) }
    return YearTotals(
        runKm: runs.reduce(0) { $0 + ($1.distance ?? 0) } / 1_000,
        runs: runs.count,
        runSeconds: runs.reduce(0) { $0 + ($1.duration ?? 0) },
        strengthDays: Dictionary(strength.map { ($0.activityId, activityDay($0)) }) { first, _ in first },
        strengthSeconds: strength.reduce(0) { $0 + ($1.duration ?? 0) }
    )
}

public func strengthSetTotal(ids: some Sequence<Int64>, counts: [Int64: Int]) -> Int? {
    var total = 0
    for id in ids {
        guard let count = counts[id] else { return nil }
        total += count
    }
    return total
}
