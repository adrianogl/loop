import FITReader
import Foundation
import WorkoutAnalysis

enum SessionEffortText {
    private typealias C = SessionEffortConstants

    static func headline(_ review: SessionEffortReview) -> String? {
        switch review.kind {
        case .continuous: review.comparison.map(halves)
        case .equalBlocks: review.comparison.map(blocks) ?? withoutComparison(review, noun: C.blockNoun)
        case .shortRepeats: review.comparison.map(repeats) ?? withoutComparison(review, noun: C.repeatNoun)
        case .differentBlocks: parts(review)
        }
    }

    private static func withoutComparison(_ review: SessionEffortReview, noun: String) -> String {
        String(format: review.completed == 1 ? C.oneCompleteFormat : C.noneCompleteFormat, noun)
    }

    private static func change(_ trend: SessionEffortPaceTrend) -> String? {
        switch trend {
        case .same: nil
        case .slightlySlower: C.slightly + C.slowerWord
        case .slower: C.slowerWord
        case .slightlyFaster: C.slightly + C.fasterWord
        case .faster: C.fasterWord
        }
    }

    private static func isSlower(_ trend: SessionEffortPaceTrend) -> Bool {
        trend == .slower || trend == .slightlySlower
    }

    private static func heartRate(_ comparison: SessionEffortComparison) -> String? {
        let beats = abs(comparison.heartRateDelta ?? 0)
        return switch comparison.heartRate {
        case .higher: String(format: C.heartRateHigherFormat, beats)
        case .lower: String(format: C.heartRateLowerFormat, beats)
        case .same: C.heartRateStable
        case nil: nil
        }
    }

    private static func halves(_ comparison: SessionEffortComparison) -> String {
        let beats = heartRate(comparison)
        guard let change = change(comparison.pace) else {
            guard let beats else { return C.halvesPaceStable }
            return switch comparison.heartRate {
            case .higher: C.halvesMoreEffortSamePace
            case .lower: String(format: C.halvesSamePaceFormat, beats)
            default: C.halvesStable
            }
        }
        guard let beats else { return String(format: C.halvesPaceChangedFormat, change) }
        if isSlower(comparison.pace), comparison.heartRate == .higher { return String(format: C.halvesMoreEffortFormat, change) }
        return String(format: C.halvesChangedFormat, change, beats)
    }

    private static func blocks(_ comparison: SessionEffortComparison) -> String {
        let beats = heartRate(comparison)
        guard let change = change(comparison.pace) else {
            guard let beats else { return comparison.steadyBetween ? C.blocksPaceStable : C.blocksPaceStableEnds }
            if comparison.heartRate == .same { return comparison.steadyBetween ? C.blocksStable : C.blocksStableEnds }
            guard comparison.steadyBetween else { return String(format: C.blocksSamePaceEndsFormat, beats) }
            return String(format: comparison.paceDelta == 0 ? C.blocksEqualPaceFormat : C.blocksSamePaceFormat, beats)
        }
        guard let beats else { return String(format: C.blocksPaceChangedFormat, change) }
        if isSlower(comparison.pace), comparison.heartRate == .higher { return String(format: C.blocksMoreEffortFormat, change) }
        return String(format: C.blocksChangedFormat, change, beats)
    }

    private static func repeats(_ comparison: SessionEffortComparison) -> String {
        guard let change = change(comparison.pace) else { return comparison.steadyBetween ? C.repeatsSteady : C.repeatsSteadyEnds }
        return String(format: C.repeatsChangedFormat, change)
    }

    private static func parts(_ review: SessionEffortReview) -> String? {
        guard review.targeted > 0 else { return nil }
        guard review.targeted > 1 else { return review.onTarget == 1 ? C.oneOnTarget : C.oneOffTarget }
        let suffix = review.completed < review.total ? C.completeSuffix : ""
        let count = C.numberWords[review.targeted] ?? "\(review.targeted)"
        if review.onTarget == review.targeted { return String(format: C.allOnTargetFormat, count, suffix) }
        if review.onTarget == 0 { return String(format: C.noneOnTargetFormat, count, suffix) }
        return String(format: C.someOnTargetFormat, review.onTarget, review.targeted, suffix, review.onTarget == 1 ? C.leftOne : C.leftMany)
    }

    static func table(_ review: SessionEffortReview) -> EffortCompareTable? {
        guard let comparison = review.comparison else { return nil }
        let format = review.kind == .shortRepeats ? C.repeatFormat : C.blockFormat
        let halves = review.kind == .continuous
        var rows = [EffortCompareRow(
            title: C.paceOption, first: WorkoutFormat.clock(comparison.first.paceSeconds), last: WorkoutFormat.clock(comparison.last.paceSeconds),
            difference: difference(comparison.paceDelta, more: C.slowerFormat, less: C.fasterFormat)
        )]
        if let from = comparison.first.heartRate, let to = comparison.last.heartRate {
            rows.append(EffortCompareRow(
                title: review.kind == .shortRepeats ? C.maximumHeartRate : C.heartRateOption, first: "\(from)", last: "\(to)",
                difference: difference(to - from, more: C.moreBeatsFormat, less: C.fewerBeatsFormat)
            ))
        }
        return EffortCompareTable(
            first: halves ? C.firstHalf : String(format: format, comparison.first.ordinal),
            last: halves ? C.secondHalf : String(format: format, comparison.last.ordinal), rows: rows
        )
    }

    private static func difference(_ delta: Int, more: String, less: String) -> String {
        delta == 0 ? C.equal : String(format: delta > 0 ? more : less, abs(delta))
    }

    static func groups(_ review: SessionEffortReview) -> [EffortGroupRow] {
        let zones = review.groups.compactMap(\.zone)
        let mixesEffort = zones.contains { $0 <= C.easyZone } && zones.contains { $0 > C.easyZone }
        return review.groups.map { group in
            let status = group.sameStatus ? status(group.status)
                : (text: String(format: C.partOnTargetFormat, group.onTarget, group.completed), tone: EffortTone.attention)
            return EffortGroupRow(
                title: groupTitle(group, named: mixesEffort), target: target(group.target).map { String(format: C.targetFormat, $0) },
                pace: WorkoutFormat.clock(group.paceSeconds), heartRate: group.heartRate.map(String.init) ?? C.missing,
                status: status.text, tone: status.tone
            )
        }
    }

    private static func groupTitle(_ group: SessionEffortGroup, named: Bool) -> String {
        let size = BlockNaming.durationText(group.size) ?? C.blockNoun
        if group.completed < group.total { return String(format: C.groupPartialFormat, group.completed, group.total, size) }
        if group.total > 1 { return String(format: C.groupRepeatFormat, group.total, size) }
        guard named, let zone = group.zone else { return size }
        let easy = zone <= C.easyZone
        let word = size == C.singleKilometer ? (easy ? C.easySingular : C.hardSingular) : (easy ? C.easyPlural : C.hardPlural)
        return "\(size) \(word)"
    }

    private static func status(_ status: BlockStatus) -> (text: String, tone: EffortTone) {
        switch status {
        case .inTarget: (C.onTarget, .good)
        case .slower: (C.slowerWord, .attention)
        case .faster: (C.fasterWord, .attention)
        case .aboveTarget: (C.heartRateAbove, .attention)
        case .belowTarget: (C.heartRateBelow, .attention)
        case .noTarget, .incomplete, .notExecuted: (C.noTarget, .neutral)
        }
    }

    static func target(_ target: StepTarget) -> String? {
        switch target {
        case let .speed(low, high):
            guard let fast = WorkoutListModel.paceClock(metersPerSecond: high), let slow = WorkoutListModel.paceClock(metersPerSecond: low) else { return nil }
            return String(format: C.rangeFormat, fast, slow)
        case let .heartRateZone(zone): return String(format: C.zoneFormat, zone)
        case let .heartRateBpm(low, high): return String(format: C.beatsFormat, range(low, high))
        case let .heartRatePercentMax(low, high): return String(format: C.percentFormat, range(low, high))
        case .open: return nil
        }
    }

    private static func range(_ low: Int, _ high: Int) -> String {
        high > 0 ? String(format: C.rangeFormat, "\(low)", "\(high)") : String(format: C.openLowFormat, "\(low)")
    }

    static func caption(_ review: SessionEffortReview, metric: EffortMetric) -> EffortChartCaption {
        let short = review.kind == .shortRepeats
        let last = review.comparison?.last.ordinal ?? review.total
        return EffortChartCaption(
            start: short ? String(format: C.repeatFormat, 1) : C.start, target: band(review, metric: metric),
            end: short ? String(format: C.repeatFormat, last) : WorkoutFormat.blockDistance(review.chart.meters),
            showsBand: !(metric == .pace ? review.chart.paceBands : review.chart.heartRateBands).isEmpty
        )
    }

    private static func band(_ review: SessionEffortReview, metric: EffortMetric) -> String? {
        let bands = metric == .pace ? review.chart.paceBands : review.chart.heartRateBands
        guard !bands.isEmpty else { return metric == .heartRate && (review.onlyShortRepeats || !review.chart.paceBands.isEmpty) ? C.noHeartRateTarget : nil }
        let single = review.kind == .continuous || review.kind == .shortRepeats
        guard single, let target = review.target else {
            return String(format: C.bandFormat, review.kind == .differentBlocks ? C.eachPart : C.eachBlock)
        }
        let text = metric == .heartRate ? review.targetZone.map { String(format: C.zoneFormat, $0) } ?? Self.target(target) : Self.target(target)
        return text.map { String(format: C.bandFormat, $0) }
    }

    static func mark(_ mark: SessionEffortMark, short: Bool) -> String {
        let title = switch mark.kind {
        case .kilometer: String(format: C.kilometerMarkFormat, mark.ordinal)
        case .lastPart: BlockNaming.lastPart(mark.meters)
        case .block: String(format: short ? C.repeatFormat : C.blockFormat, mark.ordinal)
        }
        return [title, WorkoutFormat.clock(mark.paceSeconds), mark.heartRate.map { String(format: C.beatsFormat, "\($0)") }]
            .compactMap { $0 }.joined(separator: C.markSeparator)
    }

    static func timeTitle(_ kind: SessionEffortKind) -> String {
        switch kind {
        case .continuous, .shortRepeats: C.timeTitle
        case .equalBlocks: C.blocksTimeTitle
        case .differentBlocks: C.partsTimeTitle
        }
    }

    static func minutes(_ seconds: Double) -> String {
        guard seconds >= C.secondsPerMinute / 2 || seconds == 0 else { return C.underOneMinute }
        return String(format: C.minutesFormat, Int((seconds / C.secondsPerMinute).rounded()))
    }

    static func watchNote(divergence: Int, seconds: [Double]) -> String {
        let note = String(format: divergence < 0 ? C.watchBelowFormat : C.watchAboveFormat, abs(divergence))
        let shares = ChartData.zoneShares(seconds)
        guard let largest = shares.indices.max(by: { shares[$0] < shares[$1] }), shares[largest] > 0 else { return note }
        return note + String(format: C.watchEffectFormat, Int((shares[largest] * 100).rounded()), largest + 1)
    }

    static func accessibility(_ chart: SessionEffortChart, metric: EffortMetric) -> String {
        let values = metric == .pace ? chart.pace.flatMap { $0.map(\.value) } : chart.heartRate.map(\.value)
        guard let low = values.min(), let high = values.max() else { return C.chartTitle }
        return metric == .pace
            ? String(format: C.paceAccessibilityFormat, WorkoutFormat.clock(low), WorkoutFormat.clock(high))
            : String(format: C.heartRateAccessibilityFormat, Int(low), Int(high))
    }
}
