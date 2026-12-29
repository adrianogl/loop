import Foundation
import Insights
import Storage
import WorkoutAnalysis

extension DetailedNarrativeSource {
    private typealias C = DetailedNarrativeFactsConstants

    static func compared(_ analysis: DetailedAnalysis, record: ActivityRecord, history: [ActivityRecord]) -> [DetailedComparedRun] {
        let similar = analysis.compared.suffix(C.maxCompared).map(\.activityId)
        let known = Set(analysis.similar.map(\.activityId))
        func found(_ activityId: Int64) -> ActivityRecord? { history.first { $0.activityId == activityId } }
        let others = analysis.sameKind.lazy.map(\.activityId)
            .filter { !known.contains($0) && found($0).map { !isHeartRateComparable($0, record) } == true }
            .prefix(C.maxCompared - similar.count)
        let chosen = Set(similar + others)
        return analysis.sameKind.filter { chosen.contains($0.activityId) }.compactMap { run in
            found(run.activityId).flatMap { row in compared(run, record: row, point: analysis.similar.first { $0.activityId == run.activityId }) }
        }
    }

    static func format(_ blocks: [DetailedBlock], kilometers: Double, strides: String? = nil) -> String {
        let series = blocks.filter { $0.role == .series }.map(\.title)
        let distance = String(format: C.earlierDistanceFormat, TodayText.decimal(kilometers, fractionDigits: 1))
        return series.isEmpty ? [distance, strides].compactMap { $0 }.joined(separator: C.earlierSeriesSeparator) : series.joined(separator: C.earlierSeriesSeparator)
    }

    static func stridesWord(_ analysis: DetailedAnalysis) -> String? {
        analysis.current.hasStrides ? stridesWord(isHills: analysis.strides?.isHills == true) : nil
    }

    static func stridesWord(isHills: Bool) -> String { isHills ? C.hillsWord : C.stridesWord }

    static func timeGoals(_ goals: [GoalRecord]) -> [DetailedTimeGoal] {
        goals.filter { $0.goalKind == .time && $0.distanceKm > 0 }
            .compactMap { goal in goal.targetSeconds.map { DetailedTimeGoal(kilometers: goal.distanceKm, pace: $0 / goal.distanceKm) } }
            .prefix(C.maxGoals)
            .map { $0 }
    }

    private static func compared(_ run: DetailedKindRun, record: ActivityRecord, point: DetailedRunPoint?) -> DetailedComparedRun? {
        let work = blockWork(record)
        let blocks = work.map { DetailedBlockBuilder.blocks($0.blocks) } ?? []
        let main = blocks.mainSeries
        guard let pace = point?.pace ?? work?.paceSeconds ?? wholePace(record) else { return nil }
        return DetailedComparedRun(
            activityId: run.activityId, day: run.day, format: format(blocks, kilometers: run.kilometers, strides: run.hasStrides ? stridesWord(isHills: TrainerHillsText.isHillRun(record.workoutName)) : nil),
            repeats: main?.reps.count, size: main?.size,
            kilometers: run.kilometers, pace: pace, heartRate: point.map(\.heartRate) ?? work.map(\.heartRate) ?? record.averageHR, isOtherFormat: point == nil,
            hasStrides: run.hasStrides
        )
    }

    private static func wholePace(_ record: ActivityRecord) -> Double? {
        guard let seconds = record.movingDuration ?? record.duration, let meters = record.distance, seconds > 0, meters > 0 else { return nil }
        return seconds * WorkoutConstants.metersPerKilometer / meters
    }
}

extension [DetailedBlock] {
    var mainSeries: DetailedBlock? { filter { $0.role == .series }.max { $0.meters < $1.meters } }
}
