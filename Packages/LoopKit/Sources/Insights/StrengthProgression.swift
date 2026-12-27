import Foundation
import LoopCore

public enum StrengthProgression {
    private typealias C = StrengthProgressionConstants

    public static func next(_ record: StrengthLoadRecord, equipment: StrengthEquipment?) -> Double {
        guard record.completedAllSets, record.weight > 0 else { return record.weight }
        let step = equipment.flatMap { StrengthLoadSuggestionConstants.increments[$0] } ?? C.defaultIncrement
        let increase = max(step, (record.weight * C.minimumShare / step).rounded() * step)
        guard increase <= record.weight * C.maximumShare else { return record.weight }
        return ((record.weight + increase) / step).rounded(.down) * step
    }

    public static func load(
        reps: Int?, equipment: StrengthEquipment?, records: [StrengthLoadRecord], day: Day?, isRecoveryWeek: Bool = false
    ) -> Double? {
        guard let record = record(reps: reps, in: records) else { return nil }
        guard let reps, record.reps == reps, !isRecoveryWeek, isFresh(record, on: day) else { return record.weight }
        return next(record, equipment: equipment)
    }

    static func record(reps: Int?, in records: [StrengthLoadRecord]) -> StrengthLoadRecord? {
        guard let reps else { return latest(records) }
        let known = records.filter { $0.reps != nil }
        guard !known.isEmpty, let newest = latest(records) else { return latest(records) }
        guard let comparable = latest(known.filter { $0.reps == reps }) ?? latest(known.filter { ($0.reps ?? 0) > reps }) else { return nil }
        guard newest.reps == nil else { return comparable }
        return StrengthLoadRecord(weight: min(newest.weight, comparable.weight), completedAllSets: false, day: newest.day, reps: nil)
    }

    private static func latest(_ records: [StrengthLoadRecord]) -> StrengthLoadRecord? {
        records.reduce(nil) { best, record in
            guard let best, (best.day ?? "") >= (record.day ?? "") else { return record }
            return best
        }
    }

    private static func isFresh(_ record: StrengthLoadRecord, on day: Day?) -> Bool {
        guard let day, let done = record.day.flatMap(Day.init(iso:)) else { return false }
        return done.days(until: day) <= StrengthGeneratorConstants.rotationDays
    }
}
