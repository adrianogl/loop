import FITReader
import Foundation
import Storage
import WorkoutAnalysis

private typealias C = DetailedAnalysisConstants

func runBeforeStrides(_ record: ActivityRecord) -> RunBeforeStrides? {
    guard let structure = record.structureData.flatMap({ try? JSONDecoder().decode(WorkoutStructure.self, from: $0) }) else { return nil }
    let blocks = buildBlocks(structure, zones: nil)
    guard let first = blocks.firstIndex(where: { $0.strides && !$0.laps.isEmpty }), let end = blocks[first].laps.first?.startOffset,
          !blocks[first...].contains(where: { !$0.strides && $0.kind == .active && !$0.laps.isEmpty }) else { return nil }
    let run = blocks[..<first]
    let measured = run.filter { $0.avgHeartRate != nil && $0.seconds > 0 }
    let measuredSeconds = measured.reduce(0) { $0 + $1.seconds }
    let strides = blocks[first...].filter { $0.strides && $0.kind == .active && !$0.laps.isEmpty }
    return RunBeforeStrides(
        endSeconds: end, meters: run.reduce(0) { $0 + $1.distance }, seconds: run.reduce(0) { $0 + $1.seconds },
        heartRate: measuredSeconds > 0 ? measured.reduce(0) { $0 + Double($1.avgHeartRate ?? 0) * $1.seconds } / measuredSeconds : nil,
        strides: detailedStrides(strides, isHills: record.comparisonName == TrainerWorkoutNameConstants.hillRun)
    )
}

private func detailedStrides(_ blocks: [WorkoutBlock], isHills: Bool) -> DetailedStrides {
    let meters = blocks.reduce(0) { $0 + $1.distance }
    let seconds = blocks.reduce(0) { $0 + $1.seconds }
    let sizes = Set(blocks.map { block -> Double? in
        if case let .distance(meters)? = block.prescribed?.duration { return meters }
        return nil
    })
    return DetailedStrides(
        count: blocks.count, meters: sizes.count == 1 ? sizes.first ?? nil : nil, paceSeconds: meters > 0 && seconds > 0 ? seconds * C.metersPerKilometer / meters : nil,
        maxHeartRate: blocks.compactMap(\.maxHeartRate).max().map(Double.init), isHills: isHills
    )
}
