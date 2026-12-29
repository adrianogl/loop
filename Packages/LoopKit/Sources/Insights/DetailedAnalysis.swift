import FITReader
import Foundation
import Metrics
import Storage
import LoopCore
import WorkoutAnalysis

private typealias C = DetailedAnalysisConstants

struct PreparedRun {
    let record: ActivityRecord
    let day: Day
    let splits: [DetailedSplit]
    let partialSplit: DetailedSplit?
    let continuity: RunContinuity?
    let plannedMeters: Double?
    let fadeKm: Int?
    let startPace: Double?
    let drift: Double?
    let meters: Double
    let work: BlockWork?
    let blockFindings: [Finding]
    let beforeStrides: RunBeforeStrides?
    private let heartRateBeforeStrides: Double?

    init(_ record: ActivityRecord, plannedMeters planned: Double? = nil) {
        self.record = record
        day = Self.day(of: record)
        let samples = SampleStore.samples(record)
        let beforeStrides = runBeforeStrides(record)
        let runSamples = beforeStrides.map { run in samples.filter { $0.t < run.endSeconds } } ?? samples
        let parts = detailedSplitParts(runSamples)
        self.beforeStrides = beforeStrides
        splits = parts.full
        partialSplit = parts.partial
        continuity = runContinuity(runSamples)
        heartRateBeforeStrides = beforeStrides.flatMap { average(runSamples.compactMap { $0.heartRate.map(Double.init) }) ?? $0.heartRate }
        plannedMeters = planned ?? Self.plannedMeters(record)
        work = blockWork(record)
        if let work {
            fadeKm = nil
            startPace = nil
            drift = nil
            blockFindings = blockLapFindings(work.blocks, samples: samples)
        } else {
            fadeKm = fadeKilometer(splits.map(\.levelPace))
            startPace = openingPace(splits)
            drift = decoupling(splits)
            blockFindings = []
        }
        meters = record.distance ?? runContinuity(samples)?.totalMeters ?? 0
    }

    func point(usesBlocks: Bool) -> DetailedRunPoint {
        if !usesBlocks, let run = beforeStrides, run.meters > 0 {
            return DetailedRunPoint(
                activityId: record.activityId, day: day, pace: paceBeforeStrides(run), heartRate: heartRateBeforeStrides,
                kilometers: run.meters / C.metersPerKilometer, totalKilometers: meters / C.metersPerKilometer
            )
        }
        return DetailedRunPoint(
            activityId: record.activityId, day: day, pace: usesBlocks ? work?.paceSeconds : wholePace,
            heartRate: usesBlocks ? work?.heartRate : record.averageHR ?? averageHeartRate, kilometers: meters / C.metersPerKilometer
        )
    }

    private var wholePace: Double? {
        guard let seconds = record.movingDuration ?? record.duration, seconds > 0, meters > 0 else { return averagePace }
        return seconds * C.metersPerKilometer / meters
    }

    private func paceBeforeStrides(_ run: RunBeforeStrides) -> Double? {
        if let continuity, continuity.movingSeconds > 0 { return continuity.movingSeconds * C.metersPerKilometer / continuity.totalMeters }
        return run.seconds > 0 ? run.seconds * C.metersPerKilometer / run.meters : nil
    }

    var averagePace: Double? { average(splits.map(\.paceSeconds)) }
    var averageHeartRate: Double? { average(splits.compactMap(\.heartRate)) }

    static func day(of record: ActivityRecord) -> Day {
        record.localDay.flatMap(Day.init(iso:)) ?? Day.today(now: record.start)
    }

    static func plannedMeters(_ record: ActivityRecord) -> Double? {
        let steps = record.structureData.flatMap { try? JSONDecoder().decode(WorkoutStructure.self, from: $0) }?.prescription?.steps ?? []
        func distance(_ step: PrescribedStep) -> Double? {
            switch (step.duration, step.target) {
            case let (.distance(meters), _): meters
            case let (.time(seconds), .speed(low, high)): seconds * (low + high) / 2
            default: [.rest, .recovery].contains(step.intensity) ? 0 : nil
            }
        }
        var total = 0.0
        for step in steps {
            if case let .repeatSteps(fromIndex, count) = step.duration {
                let body = steps.filter { $0.index >= fromIndex && $0.index < step.index }.compactMap(distance).reduce(0, +)
                total += body * Double(max(count - 1, 0))
            } else if let meters = distance(step) {
                total += meters
            } else {
                return nil
            }
        }
        return total > 0 ? total : nil
    }
}

struct DetailedContext {
    let kind: RunKind
    let current: PreparedRun
    let similar: [PreparedRun]
    let currentPercent: Double?
    let similarPercents: [Double?]
    let readiness: [String: Int]
    let runs: [ActivityRecord]
    let goals: [DetailedGoalNote]
    let longGoalKm: Double?
    let raceGoalKms: [Double]

    var knownSimilarPercents: [Double] { similarPercents.compactMap { $0 } }
}

public func detailedAnalysis(
    record: ActivityRecord,
    history: [ActivityRecord],
    daily: [DailyRecord],
    goals: [DetailedGoalNote] = [],
    longGoalKm: Double? = nil,
    raceGoalKms: [Double] = [],
    plannedMeters: Double? = nil
) -> DetailedAnalysis? {
    let current = PreparedRun(record, plannedMeters: plannedMeters)
    guard !current.splits.isEmpty else { return nil }
    let kind = classifyRun(record, longGoalKm: longGoalKm, raceGoalKms: raceGoalKms)
    let windowStart = current.day.adding(days: -C.windowDays)
    let runs = history.filter { ActivityTypeKey.isRun($0.typeKey) && $0.activityId != record.activityId }
    let sameKind = runs
        .filter { $0.start < record.start && PreparedRun.day(of: $0) >= windowStart && classifyRun($0, longGoalKm: longGoalKm, raceGoalKms: raceGoalKms) == kind && $0.comparisonName == record.comparisonName }
        .sorted { $0.start > $1.start }
    let similarRecords = sameKind.filter { isHeartRateComparable($0, record) }.prefix(C.maxSimilar)
    let usesBlocks = current.work != nil
    let candidates = similarRecords.reversed().map { PreparedRun($0) }
    let outliers = paceOutliers(candidates.map { $0.point(usesBlocks: usesBlocks).pace })
    let similar = zip(candidates, outliers).filter { !$0.1 }.map(\.0)
    let points = zip(candidates, outliers).map { run, isOutlier in
        var point = run.point(usesBlocks: usesBlocks)
        point.isOutlier = isOutlier
        return point
    }
    let reference = median(similar.map(\.meters).filter { $0 > 0 })
    func percent(_ run: PreparedRun) -> Double? {
        guard run.meters > 0 else { return nil }
        guard let base = run.plannedMeters ?? reference, base > 0 else { return nil }
        return (run.meters / base * 1_000).rounded() / 10
    }
    let readiness = Dictionary(daily.compactMap { row in row.readinessScore.map { (row.day, $0) } }, uniquingKeysWith: { _, last in last })
    let context = DetailedContext(
        kind: kind, current: current, similar: similar, currentPercent: percent(current), similarPercents: similar.map { percent($0).map { min($0, C.completionCap) } },
        readiness: readiness, runs: runs, goals: goals, longGoalKm: longGoalKm, raceGoalKms: raceGoalKms
    )
    let findings = detailedFindings(context)
    let fadeApplies = C.fadeKinds.contains(kind)
    let driftApplies = C.driftKinds.contains(kind)
    let kpis = DetailedKPIs(
        driftPercent: driftApplies ? current.drift.map(rounded) : nil,
        driftAverage: driftApplies ? average(similar.compactMap(\.drift)).map(rounded) : nil
    )
    let point = current.point(usesBlocks: usesBlocks)
    return DetailedAnalysis(
        kind: kind,
        kpis: kpis,
        splits: current.splits,
        fadeKm: fadeApplies ? current.fadeKm : nil,
        pauseKilometers: (current.continuity?.pauses ?? []).map { $0.startMeters / C.metersPerKilometer },
        current: point,
        similar: points,
        comparison: detailedComparison(
            kind: kind, current: point, similar: points, plannedMeters: current.plannedMeters, usesBlocks: usesBlocks, windowDays: C.windowDays,
            hasSameKind: !sameKind.isEmpty
        ),
        plannedMeters: current.plannedMeters,
        windowDays: C.windowDays,
        readinessDays: readiness.keys.compactMap(Day.init(iso:)).filter { $0 >= windowStart && $0 <= current.day }.count,
        findings: findings,
        recommendations: detailedRecommendations(context),
        work: current.work,
        blockFindings: current.blockFindings,
        pauseSeconds: (current.continuity?.pauses ?? []).map(\.seconds),
        sameKind: sameKind.map { kindRun($0, usesBlocks: usesBlocks) },
        weekLoad: weekLoad(context),
        recoveryDrops: current.work.map { recoveryDrops($0.blocks, samples: SampleStore.samples(record)) } ?? [:],
        partialSplit: current.partialSplit,
        strides: usesBlocks ? nil : current.beforeStrides?.strides
    )
}

private func kindRun(_ record: ActivityRecord, usesBlocks: Bool) -> DetailedKindRun {
    let run = usesBlocks ? nil : runBeforeStrides(record).flatMap { $0.meters > 0 ? $0 : nil }
    return DetailedKindRun(
        activityId: record.activityId, kilometers: (run?.meters ?? record.distance ?? 0) / C.metersPerKilometer, day: PreparedRun.day(of: record), hasStrides: run != nil
    )
}

private func blockLapFindings(_ blocks: [WorkoutBlock], samples: [FITSample]) -> [Finding] {
    let context = AssessmentContext(kilometers: kilometerSplits(of: blocks, samples: samples, zones: nil))
    let assessment = assess(blocks, context: context)
    return (assessment.negatives + assessment.attention + assessment.positives)
        .filter { C.blockLapKinds.contains($0.kind) }
        .sorted { ($0.blockOrdinal ?? 0) < ($1.blockOrdinal ?? 0) }
}

private func rounded(_ value: Double) -> Double {
    (value * 10).rounded() / 10
}
