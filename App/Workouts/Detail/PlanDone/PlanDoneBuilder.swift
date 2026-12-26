import FITReader
import Foundation
import LoopCore
import WorkoutAnalysis

enum PlanDoneBuilder {
    private typealias C = PlanDoneConstants
    private typealias D = WorkoutDetailConstants
    private typealias T = PlanDoneText

    static func table(_ forecast: PlannedForecast, done: PlanDoneFacts) -> PlanDoneTable? {
        let repeats = repeats(done.blocks)
        let rows = [
            time(forecast, done: done), heartRate(forecast, done: done, isSeries: repeats.count > 1),
            progression(forecast, repeats: repeats) ?? ending(done.check), aerobicEffect(forecast, done: done), load(forecast, done: done),
            goal(forecast, done: done), anaerobicEffect(done), highZones(done),
        ].compactMap { $0 }
        guard rows.contains(where: { $0.planned != nil }) else { return nil }
        return PlanDoneTable(rows: rows, effectLabel: done.effect?.label.flatMap { D.effectLabels[$0] })
    }

    private static func time(_ forecast: PlannedForecast, done: PlanDoneFacts) -> PlanDoneRow? {
        let moving = done.movingSeconds
        guard let seconds = forecast.hasRests ? done.timerSeconds ?? moving : moving, seconds > 0 else { return nil }
        let includesRests = moving.map { WorkoutFormat.clock($0) != WorkoutFormat.clock(seconds) } ?? false
        return PlanDoneRow(
            kind: .time, title: includesRests ? C.timeWithRests : C.time, planned: forecast.time.map(RunTimeText.range), done: WorkoutListModel.clockText(seconds),
            word: forecast.time.map { timeWord($0, seconds: seconds) }
        )
    }

    private static func timeWord(_ range: RunTimeRange, seconds: Double) -> String {
        let bounds = RunTimeText.minuteBounds(range)
        let minute = Int(C.secondsPerMinute)
        if bounds.low == bounds.high, Int((seconds / C.secondsPerMinute).rounded()) == bounds.low { return C.equal }
        return T.distance(from: bounds.low * minute...bounds.high * minute, to: Int(seconds.rounded()), text: T.duration)
    }

    private static func heartRate(_ forecast: PlannedForecast, done: PlanDoneFacts, isSeries: Bool) -> PlanDoneRow? {
        guard let average = done.check.averageHeartRate, average > 0 else { return nil }
        let value = Int(average.rounded())
        return PlanDoneRow(
            kind: .heartRate, title: !done.check.isBlocks ? C.heartRate : isSeries ? C.heartRateRepeats : C.heartRateBlock,
            planned: forecast.heartRate.map(T.range), done: "\(value)", word: forecast.heartRate.map { T.distance(from: $0, to: value) { "\($0)" } }
        )
    }

    private static func repeats(_ blocks: [WorkoutBlock]) -> [WorkoutBlock] {
        blocks.filter { block in
            block.kind == .active && !block.strides && block.prescribed != nil && block.seconds > 0 && block.distance > 0
                && block.status != .incomplete && block.status != .notExecuted
        }
    }

    private static func progression(_ forecast: PlannedForecast, repeats: [WorkoutBlock]) -> PlanDoneRow? {
        let anchor = forecast.repeatSize.map { size in repeats.first { matches($0, size) } } ?? repeats.first
        guard let step = anchor?.prescribed else { return nil }
        let series = repeats.filter { $0.prescribed?.target == step.target && $0.prescribed?.duration == step.duration }
        guard series.count > 1, let first = series.first.map(pace), let last = series.last.map(pace) else { return nil }
        let planned = forecast.progression.map { (first: Int($0.first.rounded()), last: Int($0.last.rounded())) }
        return PlanDoneRow(
            kind: .progression, title: C.progression, planned: planned.map { clocks($0.first, $0.last) }, done: clocks(first, last),
            word: planned.map { planned in last == planned.last && first != planned.first ? C.equalAtEnd : T.pace(last - planned.last) }
        )
    }

    private static func matches(_ block: WorkoutBlock, _ size: PlannedRepeatSize) -> Bool {
        switch (block.prescribed?.duration, size) {
        case (.distance(let done)?, .meters(let planned)): abs(done - planned) <= C.metersTolerance
        case (.time(let done)?, .seconds(let planned)): abs(done - planned) <= C.metersTolerance
        default: false
        }
    }

    private static func pace(_ block: WorkoutBlock) -> Int {
        Int((block.seconds / block.distance * WorkoutConstants.metersPerKilometer).rounded())
    }

    private static func clocks(_ first: Int, _ last: Int) -> String {
        WorkoutFormat.clock(Double(first)) + C.progressionSeparator + WorkoutFormat.clock(Double(last))
    }

    private static func ending(_ check: CompletedCheck) -> PlanDoneRow? {
        guard let fade = check.fadeSecondsPerKm else { return nil }
        let seconds = Int(max(0, fade).rounded())
        let steady = PlannedBriefingConstants.compareSteady
        return PlanDoneRow(
            kind: .progression, title: check.isBlocks ? C.endingLastBlock : C.ending, planned: steady,
            done: seconds == 0 ? steady : String(format: PlannedBriefingConstants.compareFadeFormat, seconds),
            word: seconds == 0 ? C.equal : fade < PlannedBriefingConstants.fadeSignificant ? C.inside : C.droppedAtEnd
        )
    }

    private static func aerobicEffect(_ forecast: PlannedForecast, done: PlanDoneFacts) -> PlanDoneRow? {
        guard let value = done.effect?.aerobic else { return nil }
        let tenths = tenths(value)
        return PlanDoneRow(
            kind: .aerobicEffect, title: C.aerobic, planned: forecast.aerobicEffect.map(PlannedBriefingBuilder.effectText), done: T.effect(tenths),
            word: forecast.aerobicEffect.map { T.distance(from: self.tenths($0.lowerBound)...self.tenths($0.upperBound), to: tenths, text: T.effect) } ?? level(value)
        )
    }

    private static func load(_ forecast: PlannedForecast, done: PlanDoneFacts) -> PlanDoneRow? {
        guard let load = done.effect?.load else { return nil }
        let value = Int(load.rounded())
        return PlanDoneRow(
            kind: .load, title: C.load, planned: forecast.load.map(String.init), done: "\(value)",
            word: forecast.load.map { T.distance(from: $0...$0, to: value) { "\($0)" } }
        )
    }

    private static func goal(_ forecast: PlannedForecast, done: PlanDoneFacts) -> PlanDoneRow? {
        guard let goal = forecast.goal, let pace = done.check.paceSecondsPerKm else { return nil }
        let gap = PlannedBriefingBuilder.goalGap(pace, goalPace: goal.paceSeconds)
        return PlanDoneRow(
            kind: .goal, title: String(format: C.goalFormat, PlannedBriefingBuilder.km(goal.kilometers)), planned: goal.gap.map(T.gap), done: T.gap(gap),
            word: goal.gap.map { T.pace(gap - $0) }
        )
    }

    private static func anaerobicEffect(_ done: PlanDoneFacts) -> PlanDoneRow? {
        done.effect?.anaerobic.map { PlanDoneRow(kind: .anaerobicEffect, title: C.anaerobic, planned: nil, done: T.effect(tenths($0)), word: level($0)) }
    }

    private static func highZones(_ done: PlanDoneFacts) -> PlanDoneRow? {
        done.effect?.highZoneSeconds.map { PlanDoneRow(kind: .highZones, title: C.highZones, planned: nil, done: WorkoutFormat.clock($0), word: nil) }
    }

    private static func tenths(_ value: Double) -> Int { Int((value * C.effectScale).rounded()) }

    private static func level(_ value: Double) -> String { D.effectLevels[min(max(Int(value), 0), D.effectLevels.count - 1)] }
}
