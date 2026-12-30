import FITReader
import Foundation
import LoopCore
import Metrics
import Storage
import SwiftData
import Sync
import WorkoutAnalysis

private typealias C = SameEffortConstants

public func sameEffortReport(context: ModelContext, today: Day, period: MetricPeriod, planStart: Day? = nil) throws -> SameEffortReport {
    let races = try raceIndex(in: context, withStrategies: false)
    let runs = try fetchActivities(context, since: period.windowStart(today: today, planStart: planStart), through: today)
        .filter { isRun($0) && !races.isRace($0) }
    var efforts: [SameEffortKind: [SameEffortRun]] = [:]
    var longRecords: [ActivityRecord] = []
    for run in runs {
        switch effortGroup(run) {
        case .easy: if let effort = sameEffortRun(run) { efforts[.easy, default: []].append(effort) }
        case .threshold: if let effort = sameEffortRun(run) { efforts[.threshold, default: []].append(effort) }
        case .long: longRecords.append(run)
        case nil: continue
        }
    }
    let relation = beatsPerSpeed(efforts.values.flatMap { $0 })
    let longRuns = longRecords.compactMap { longRunFade($0, beatsPerSpeed: relation) }
    return SameEffortReport(
        progress: SameEffortKind.allCases.compactMap { kind in efforts[kind].map { sameEffortProgress(kind, runs: $0, beatsPerSpeed: relation) } },
        endurance: longRuns.isEmpty ? nil : longRunEndurance(longRuns)
    )
}

func sameEffortProgress(_ kind: SameEffortKind, runs: [SameEffortRun], beatsPerSpeed: Double?) -> SameEffortProgress {
    let size = C.groupSizes[kind] ?? 1
    let recent = Array(runs.suffix(size))
    let reference = Int((average(recent.map(\.heartRate)) ?? 0).rounded())
    var progress = SameEffortProgress(
        kind: kind, groupSize: size, referenceHeartRate: reference, beatsPerSpeed: beatsPerSpeed, runs: runs, trend: [],
        before: nil, now: nil, chance: nil, verdict: .insufficient
    )
    guard let beatsPerSpeed else { return progress }
    let paces = runs.compactMap(progress.pace(of:))
    guard paces.count == runs.count, runs.count >= size else { return progress }
    progress.trend = (size...runs.count).compactMap { end in
        average(Array(paces[(end - size)..<end])).map { SameEffortTrendPoint(day: runs[end - 1].day, pace: $0) }
    }
    progress.now = progress.trend.last?.pace
    guard runs.count >= size * 2 else { return progress }
    progress.before = progress.trend.first?.pace
    let speed = average(recent.map(\.speed)) ?? 0
    let beats = { (run: SameEffortRun) in run.heartRate - beatsPerSpeed * (run.speed - speed) }
    let before = runs.prefix(size).map(beats)
    let now = recent.map(beats)
    let smallest = C.smallestChange * Double(reference)
    let faster = dropChance(from: before, to: now, smallest: smallest)
    let slower = dropChance(from: now, to: before, smallest: smallest)
    progress.verdict = faster >= C.requiredChance ? .faster : slower >= C.requiredChance ? .slower : .unclear
    progress.chance = max(faster, slower)
    return progress
}

func paceAtHeartRate(_ run: SameEffortRun, reference: Int, beatsPerSpeed: Double) -> Double? {
    let speed = run.speed + (Double(reference) - run.heartRate) / beatsPerSpeed
    return speed > 0 ? C.metersPerKilometer / speed : nil
}

func beatsPerSpeed(_ runs: [SameEffortRun]) -> Double? {
    guard runs.count > 2, let speed = average(runs.map(\.speed)), let heartRate = average(runs.map(\.heartRate)) else { return nil }
    let spread = runs.reduce(0) { $0 + ($1.speed - speed) * ($1.speed - speed) }
    guard spread > 0 else { return nil }
    let slope = runs.reduce(0) { $0 + ($1.speed - speed) * ($1.heartRate - heartRate) } / spread
    let residual = runs.reduce(0) { total, run in
        let error = run.heartRate - heartRate - slope * (run.speed - speed)
        return total + error * error
    }
    let slopeError = (residual / Double(runs.count - 2) / spread).squareRoot()
    return slope > 0 && slopeError <= slope * C.maximumSlopeError ? slope : nil
}

func longRunEndurance(_ runs: [LongRunFade]) -> LongRunEndurance {
    LongRunEndurance(
        runs: runs, groupSize: C.longRunGroup, limit: C.enduranceLimit,
        typical: runs.count < C.longRunGroup ? nil : median(runs.suffix(C.longRunGroup).map(\.percent))
    )
}

private func sameEffortRun(_ record: ActivityRecord) -> SameEffortRun? {
    let structure = record.structureData.flatMap { try? JSONDecoder().decode(WorkoutStructure.self, from: $0) }
    let samples = samples(of: record) ?? []
    let built = structure.map { buildBlocks($0, zones: nil) } ?? kilometerSplits(samples, zones: nil)
    let blocks = applyWind(built, samples: samples, weather: record.runWeather).filter {
        $0.kind == .active && !$0.strides && $0.distance >= C.minimumBlockMeters && $0.seconds > 0 && ($0.avgHeartRate ?? 0) > 0
    }
    let seconds = blocks.reduce(0) { $0 + $1.seconds }
    guard seconds > 0 else { return nil }
    let meters = blocks.reduce(0) { $0 + $1.distance }
    let calmMeters = blocks.reduce(0) { $0 + $1.distance * (1 + $1.conditionsFactor) }
    let heartRate = blocks.reduce(0) { $0 + settledHeartRate($1, samples: samples, skipsWarmup: structure != nil) * $1.seconds } / seconds
    return SameEffortRun(
        activityId: record.activityId, day: activityDay(record), pace: seconds / meters * C.metersPerKilometer,
        heartRate: heartRate, calmPace: seconds / calmMeters * C.metersPerKilometer
    )
}

private func settledHeartRate(_ block: WorkoutBlock, samples: [FITSample], skipsWarmup: Bool) -> Double {
    let whole = Double(block.avgHeartRate ?? 0)
    guard skipsWarmup, let first = block.laps.first, let last = block.laps.last else { return whole }
    let settled = (first.startOffset + C.blockWarmupSeconds)..<max(last.startOffset + last.timerSeconds, first.startOffset + C.blockWarmupSeconds)
    let values = samples.filter { settled.contains($0.t) }.compactMap { $0.heartRate.map(Double.init) }.filter { $0 > 0 }
    return values.count >= C.minimumHeartRateSamples ? average(values) ?? whole : whole
}

private func longRunFade(_ record: ActivityRecord, beatsPerSpeed: Double?) -> LongRunFade? {
    guard (record.distance ?? 0) >= C.longRunMinimumMeters, let samples = samples(of: record),
          let start = longRunStretch(samples, meters: C.longRunStart), let end = longRunStretch(samples, meters: C.longRunEnd)
    else { return nil }
    let endHeartRate = beatsPerSpeed.map { end.heartRate + $0 * (start.speed - end.speed) } ?? end.heartRate * start.speed / end.speed
    guard endHeartRate > 0 else { return nil }
    return LongRunFade(
        activityId: record.activityId, day: activityDay(record),
        startPace: C.metersPerKilometer / start.speed, startHeartRate: start.heartRate,
        endPace: C.metersPerKilometer / end.speed, endHeartRate: end.heartRate,
        percent: (1 - start.heartRate / endHeartRate) * InsightsConstants.percent
    )
}

private func longRunStretch(_ samples: [FITSample], meters: Range<Double>) -> (speed: Double, heartRate: Double)? {
    let inside = samples.filter { sample in
        sample.distance.map(meters.contains) == true && (sample.speed ?? 0) > C.longRunMinimumSpeed && (sample.heartRate ?? 0) > 0
    }
    guard inside.count >= C.longRunMinimumSamples, let speed = average(inside.compactMap(\.speed)),
          let heartRate = average(inside.compactMap { $0.heartRate.map(Double.init) }) else { return nil }
    return (speed, heartRate)
}
