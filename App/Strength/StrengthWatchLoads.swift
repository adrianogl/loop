import Foundation
import GarminAPI
import Insights
import MFIT

enum StrengthWatchLoads {
    static func records(sets: [StrengthSet], blocks: [StrengthBlock], workoutId: Int64, day: String) -> [MFITLoadRecord] {
        let queue: [(name: String, category: String?, reps: Int?)] = blocks.flatMap { block in
            (0..<max(block.sets, 1)).flatMap { _ in block.exercises.map { (name: $0.name, category: $0.category, reps: $0.reps) } }
        }
        var pointer = 0
        var used = Set<Int>()
        var done: [String: [StrengthSet]] = [:]
        var order: [String] = []
        for set in sets {
            guard let category = set.category else { continue }
            let matches: (Int) -> Bool = { !used.contains($0) && queue[$0].category == category }
            guard let found = (pointer..<queue.count).first(where: matches) ?? (0..<min(pointer, queue.count)).first(where: matches) else { continue }
            used.insert(found)
            pointer = found + 1
            let name = queue[found].name
            if done[name] == nil { order.append(name) }
            done[name, default: []].append(set)
        }
        return order.compactMap { name in
            let results = done[name] ?? []
            let loads = results.compactMap(\.weight).filter { $0 > 0 }
            guard !loads.isEmpty else { return nil }
            let planned = queue.filter { $0.name == name }
            let reps = Set(planned.map(\.reps)).count == 1 ? planned.first?.reps : nil
            return MFITLoadRecord(
                exercise: name, key: MFITParser.exerciseKey(name), day: day, loads: loads, workoutId: workoutId, fromWatch: true, reps: reps,
                completed: reps.map { LiveStrengthReport.closed(sets: planned.count, target: $0, done: results.map(\.reps)) }
            )
        }
    }
}
