import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

struct TrainerCycleStep: Equatable {
    var settings: TrainerCycleSettings
    var startMeters: Double
    var peakMeters: Double
    var holdsPeak: Bool
    var wishedPeakMeters: Double? = nil
    var isAboveRoom = false
}

extension TrainerEngine {
    public static func cycleIncreaseLimit(peakMeters: Double) -> Double {
        floorKilometers(peakMeters * C.cycleIncreasePeakShare)
    }

    public static func cycleMaximumRange(peakMeters: Double) -> ClosedRange<Double> {
        peakMeters...max(peakMeters, C.cycleMaximumCeilingMeters)
    }

    public static func defaultCycleProgression(peakMeters: Double) -> (increaseMeters: Double, maximumPeakMeters: Double) {
        (min(C.cycleIncreaseDefaultMeters, cycleIncreaseLimit(peakMeters: peakMeters)), max(C.cycleMaximumDefaultMeters, peakMeters))
    }

    static func cycleStep(
        after settings: TrainerCycleSettings, startMeters: Double, peakMeters: Double, emphasis: TrainerEmphasis?, cause: TrainerEmphasisCause? = nil,
        verdict: TrainerCycleVerdict, room: ((Double, TrainerCycleSettings) -> Double)? = nil
    ) -> TrainerCycleStep {
        var next = settings
        if settings.focus == .performance {
            next.emphasis = emphasis
            next.emphasisCause = cause
        }
        if settings.focus == .comeback {
            next.focus = .performance
            next.emphasis = .long
            next.referenceMeters = settings.referenceMeters ?? C.cycleReferencePredictionMeters
        }
        func step(_ start: Double, _ peak: Double, holds: Bool = false) -> TrainerCycleStep {
            TrainerCycleStep(settings: next, startMeters: min(start, peak), peakMeters: peak, holdsPeak: holds)
        }
        func raised(to wished: Double, start: (Double) -> Double) -> TrainerCycleStep {
            let fitting = room?(wished, next) ?? wished
            let peak = max(peakMeters, min(wished, fitting))
            var result = step(start(peak), peak)
            result.isAboveRoom = peak > fitting
            if peak < wished, !result.isAboveRoom { result.wishedPeakMeters = wished }
            return result
        }
        if verdict == .decrease {
            return step(floorKilometers(startMeters * C.cycleDecreaseFactor), floorKilometers(peakMeters * C.cycleDecreaseFactor))
        }
        let maximum = max(settings.maximumPeakMeters, peakMeters)
        switch settings.focus {
        case .maintenance, .speed:
            return step(startMeters, peakMeters)
        case .comeback:
            guard verdict == .increase else { return step(peakMeters, peakMeters) }
            return raised(to: min(floorKilometers(peakMeters * (C.cyclePeakShare[.performance] ?? 1)), maximum)) { _ in peakMeters }
        case .performance, .volume, .endurance:
            guard verdict == .increase else { return step(startMeters, peakMeters) }
            let holds = settings.focus == .performance && emphasis == .vo2
            let raise = min(settings.increaseMeters, cycleIncreaseLimit(peakMeters: peakMeters))
            func start(_ peak: Double) -> Double {
                max(min(floorKilometers(startMeters * C.cycleIncreaseFactor), floorKilometers(peak * C.cycleStartPeakShare)), min(startMeters, peak))
            }
            return holds ? step(start(peakMeters), peakMeters, holds: true) : raised(to: min(peakMeters + raise, maximum), start: start)
        }
    }

    static func cycleRoom(structure: [Int: TrainerDayKind], paces: TrainerPaces, target: TrainerTarget) -> (Double, TrainerCycleSettings) -> Double {
        { peak, settings in
            var next = target
            next.cycle = settings
            return possiblePeak(structure: structure, peakMeters: peak, paces: paces, target: next)
        }
    }

    static func shiftingWeeks(_ plan: TrainerPlan, by delta: Int) -> TrainerPlan {
        guard delta != 0 else { return plan }
        var result = plan
        result.weeks = plan.weeks.map { week in
            var moved = week
            moved.index += delta
            if moved.index <= 0, week.closedNumber == nil, week.index > 0 { moved.closedNumber = week.index }
            return moved
        }
        result.versions = plan.versions.map { version in
            var moved = version
            switch version.trigger {
            case .weekEnded(let index): moved.trigger = .weekEnded(index + delta)
            case .weekRevisited(let index): moved.trigger = .weekRevisited(index + delta)
            default: break
            }
            moved.changes = version.changes.map { change in
                var shifted = change
                shifted.weekIndex = change.weekIndex.map { $0 + delta }
                return shifted
            }
            return moved
        }
        return result
    }

    static func closingCycleWeeks(_ plan: TrainerPlan) -> TrainerPlan {
        shiftingWeeks(plan, by: -max(plan.weeks.map(\.index).max() ?? 0, 0))
    }

    static func renewingCycle(_ plan: TrainerPlan, closing index: Int, history: TrainerHistory, today: Day) -> TrainerPlan? {
        guard let settings = plan.cycle, settings.continuous, plan.endedOn == nil, index > 0, index >= settings.weeks,
              index == plan.weeks.map(\.index).max(), let first = plan.firstDay, let last = plan.lastDay else { return nil }
        if let next = plan.next, next.start.isoWeekStart <= last.adding(days: 1) { return nil }
        let review = cycleReview(plan: plan, history: history, today: today, first: first, last: last, endedEarly: false)
        let volumes = chosenVolumes(plan, history: history, today: today)
        let step = cycleStep(
            after: settings, startMeters: volumes.start, peakMeters: volumes.peak, emphasis: review.nextEmphasis, cause: review.nextEmphasisCause,
            verdict: review.verdict, room: cycleRoom(structure: plan.structure, paces: plan.paces, target: plan.target)
        )
        var renewedTarget = plan.target
        renewedTarget.cycle = step.settings
        let volumeNote = volumeFix(structure: plan.structure, peak: step.wishedPeakMeters ?? step.peakMeters, paces: plan.paces, target: renewedTarget)
        let reason = T.cycleRenewed(review: review, before: volumes.peak, step: step)
        var renewed = closingCycleWeeks(plan)
        renewed.cycleRecords.append(TrainerCycleRecord(
            number: plan.cycleNumber, focus: settings.focus, first: first, last: last, startMeters: volumes.start, peakMeters: volumes.peak,
            doneShare: review.doneShare, verdict: review.verdict, reason: [reason, volumeNote].compactMap { $0 }.joined(separator: " "),
            emphasis: settings.focus == .performance ? currentEmphasis(plan) : nil, missedRuns: review.missedRuns
        ))
        renewed.cycleNumber += 1
        if step.settings.focus != settings.focus { renewed.target.name = T.focusName(step.settings.focus) }
        renewed.target.cycle = step.settings
        renewed.startMeters = step.startMeters
        renewed.peakMeters = step.peakMeters
        return renewed
    }

    static func volumeFix(structure: [Int: TrainerDayKind], peak: Double, paces: TrainerPaces, target: TrainerTarget) -> String? {
        let possible = possiblePeak(structure: structure, peakMeters: peak, paces: paces, target: target)
        guard possible < peak else { return nil }
        let warning = volumeWarning(structure: structure, possible: possible, peak: peak, paces: paces, target: target)
        guard let fix = warning.fix else { return warning.text }
        return T.renewalVolume(possible: possible, peak: peak, fix: fix)
    }

    public static func renewedCycleReview(_ plan: TrainerPlan, history: TrainerHistory, today: Day) -> TrainerCycleReview? {
        guard let record = plan.cycleRecords.last, record.number == plan.cycleNumber - 1 else { return nil }
        var review = cycleReview(plan: plan, history: history, today: today, first: record.first, last: record.last, endedEarly: false)
        guard !review.weeks.isEmpty else { return nil }
        review.verdict = record.verdict
        review.currentStartMeters = record.startMeters
        review.currentPeakMeters = record.peakMeters
        review.suggestedStartMeters = plan.startMeters ?? record.startMeters
        review.suggestedPeakMeters = plan.peakMeters ?? record.peakMeters
        return review
    }

    public static func keepablePeak(_ plan: TrainerPlan, today: Day) -> Double? {
        guard let last = plan.cycleRecords.last, last.number == plan.cycleNumber - 1, let peak = plan.peakMeters, peak > last.peakMeters,
              let first = plan.firstDay, today < first.adding(days: C.recoveryEvery * C.daysPerWeek) else { return nil }
        return last.peakMeters
    }

    public static func keepingPeak(_ plan: TrainerPlan, history: TrainerHistory, today: Day, now: Date) -> TrainerPlan {
        guard let peak = keepablePeak(plan, today: today) else { return plan }
        let start = min(chosenVolumes(plan, history: history, today: today).start, floorKilometers(peak * C.cycleStartPeakShare))
        return applyEdit(plan, edit: TrainerEdit(startMeters: start, peakMeters: peak), history: history, today: today, now: now)
    }

    public static func cycleOutlook(_ plan: TrainerPlan, today: Day) -> [TrainerCycleOutlook] {
        guard let settings = plan.cycle, let first = plan.firstDay, let last = plan.lastDay, let start = plan.startMeters,
              let peak = plan.peakMeters else { return [] }
        let done = plan.cycleRecords.map { record in
            TrainerCycleOutlook(
                number: record.number, focus: record.focus, first: record.first, last: record.last, startMeters: record.startMeters,
                peakMeters: record.peakMeters,
                weekMeters: plan.weeks.filter { $0.start >= record.first && $0.start <= record.last }.sorted { $0.start < $1.start }.map(\.skeletonMeters),
                state: .done(record), holdsPeak: false, emphasis: record.emphasis
            )
        }
        let current = TrainerCycleOutlook(
            number: plan.cycleNumber, focus: settings.focus, first: first, last: last, startMeters: start, peakMeters: peak,
            weekMeters: plan.ownWeeks.map(\.skeletonMeters),
            state: .current(week: today < first ? 0 : first.days(until: min(today, last)) / C.daysPerWeek + 1), holdsPeak: false,
            emphasis: settings.focus == .performance ? currentEmphasis(plan) : nil
        )
        let forecast = cycleForecast(
            settings: settings, number: plan.cycleNumber, first: last.adding(days: 1), startMeters: start, peakMeters: peak,
            emphasis: currentEmphasis(plan), runs: runCount(plan.structure),
            count: max(1, C.cycleOutlookCount - done.count - 1),
            room: cycleRoom(structure: plan.structure, paces: plan.paces, target: plan.target)
        )
        return done + [current] + (settings.continuous ? forecast : [])
    }

    static func cycleForecast(
        settings: TrainerCycleSettings, number: Int, first: Day, startMeters: Double, peakMeters: Double, emphasis: TrainerEmphasis, runs: Int,
        count: Int, room: ((Double, TrainerCycleSettings) -> Double)? = nil
    ) -> [TrainerCycleOutlook] {
        var result: [TrainerCycleOutlook] = []
        var current = TrainerCycleStep(settings: settings, startMeters: startMeters, peakMeters: peakMeters, holdsPeak: false)
        var emphasis = emphasis
        var known = true
        var start = first
        for offset in 1...max(count, 1) {
            emphasis = current.settings.focus == .performance ? followingEmphasis(emphasis) : .long
            if current.settings.focus == .performance, emphasis == .long { known = false }
            current = cycleStep(
                after: current.settings, startMeters: current.startMeters, peakMeters: current.peakMeters, emphasis: emphasis, verdict: .increase,
                room: room
            )
            let weeks = current.settings.weeks
            result.append(TrainerCycleOutlook(
                number: number + offset, focus: current.settings.focus, first: start, last: start.adding(days: weeks * C.daysPerWeek - 1),
                startMeters: current.startMeters, peakMeters: current.peakMeters,
                weekMeters: cycleVolumes(start: current.startMeters, peak: current.peakMeters, weeks: weeks, runs: runs),
                state: .forecast, holdsPeak: current.holdsPeak,
                emphasis: known && current.settings.focus == .performance ? emphasis : nil
            ))
            start = start.adding(days: weeks * C.daysPerWeek)
        }
        return result
    }

    public static func cyclePeaks(
        settings: TrainerCycleSettings, startMeters: Double, peakMeters: Double, structure: [Int: TrainerDayKind], paces: TrainerPaces, target: TrainerTarget
    ) -> [Double] {
        [peakMeters] + cycleForecast(
            settings: settings, number: 1, first: C.previewWeekStart, startMeters: startMeters, peakMeters: peakMeters,
            emphasis: settings.emphasis ?? .long, runs: runCount(structure), count: C.cycleOutlookCount - 1,
            room: cycleRoom(structure: structure, paces: paces, target: target)
        ).map(\.peakMeters)
    }
}
