import FITReader
import Foundation
import Storage
import TrainingCore

private typealias C = BlockWorkConstants

public func isBlockWorkout(_ kind: RunKind) -> Bool {
    C.kinds.contains(kind)
}

public func blockWork(_ record: ActivityRecord, zones: HeartRateZones? = nil) -> BlockWork? {
    guard let data = record.structureData,
          let structure = try? JSONDecoder().decode(WorkoutStructure.self, from: data),
          hasPrescription(structure),
          !isContinuousByName(record, structure: structure),
          isBlockWorkout(classifyRun(record, longGoalKm: nil, raceGoalKms: []))
    else { return nil }
    return blockWork(blocks: buildBlocks(structure, zones: zones))
}

public func blockWork(blocks: [WorkoutBlock]) -> BlockWork? {
    let active = blocks.filter { $0.kind == .active && $0.prescribed != nil }
    guard !active.isEmpty, let pace = workPace(blocks: blocks) else { return nil }
    let measured = active.filter { $0.avgHeartRate != nil && $0.seconds > 0 }
    let seconds = measured.reduce(0) { $0 + $1.seconds }
    let heartRate = seconds > 0 ? measured.reduce(0) { $0 + Double($1.avgHeartRate ?? 0) * $1.seconds } / seconds : nil
    let distances = active.map { block -> Double? in
        if case let .distance(meters)? = block.prescribed?.duration { return meters }
        return nil
    }
    let prescribed = distances.contains(nil) ? nil : distances.compactMap { $0 }.reduce(0, +)
    return BlockWork(
        blocks: blocks, pace: pace, heartRate: heartRate,
        meters: active.reduce(0) { $0 + $1.distance }, prescribedMeters: prescribed
    )
}

public func lastBlockFade(_ blocks: [WorkoutBlock], samples: [FITSample]) -> Double? {
    guard let block = blocks.last(where: { $0.kind == .active && !$0.laps.isEmpty }),
          let first = block.laps.first, let last = block.laps.last else { return nil }
    let end = last.startOffset + last.timerSeconds
    let moving = samples
        .filter { $0.t >= first.startOffset && $0.t <= end && ($0.speed ?? 0) >= C.minimumSpeed }
        .sorted { $0.t < $1.t }
    let count = Int((Double(moving.count) * C.fadeShare).rounded(.down))
    guard count >= C.fadeMinimumSamples else { return nil }
    func pace(_ part: ArraySlice<FITSample>) -> Double {
        C.metersPerKilometer / (part.compactMap(\.speed).reduce(0, +) / Double(part.count))
    }
    return pace(moving.suffix(count)) - pace(moving.prefix(count))
}
