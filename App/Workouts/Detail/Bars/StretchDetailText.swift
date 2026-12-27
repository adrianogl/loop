import FITReader
import Foundation
import WorkoutAnalysis

enum StretchDetailText {
    private typealias C = StretchDetailTextConstants

    static func summary(_ bar: WorkoutBar, section: WorkoutSection) -> WorkoutChartResult {
        var sentences = [incomplete(bar), target(bar)].compactMap { $0 }
        let conditions = conditions(bar.block)
        if conditions.isEmpty {
            if let comparison = comparison(bar, section: section) { sentences.append(comparison) }
        } else {
            sentences += conditions
        }
        return WorkoutChartResult(lead: sentences.first ?? "", rest: sentences.dropFirst().joined(separator: " "))
    }

    static func numbers(_ bar: WorkoutBar, section: WorkoutSection) -> [StretchNumber] {
        let block = bar.block
        let compares = section.efforts.count > 1
        let averages = averages(section)
        let detail = bar.detail
        return [
            block.avgHeartRate.map { value in
                StretchNumber(
                    value: "\(value)", caption: block.dominantZone.map { String(format: C.heartRateZoneFormat, ZoneText.short($0)) } ?? C.heartRate,
                    note: compares ? section.averages.heartRate.map { heartRateNote(value - $0) } : nil
                )
            },
            block.maxHeartRate.map { StretchNumber(value: "\($0)", caption: C.maxHeartRate, note: nil) },
            pause(bar, section: section) ?? elevation(block),
            detail?.cadence.map { number(whole($0), caption: C.cadence, average: compares ? averages.cadence.map(whole) : nil) },
            detail?.strideMeters.map { number(meters($0), caption: C.stride, average: compares ? averages.strideMeters.map(meters) : nil) },
            detail?.stanceMilliseconds.map { number(milliseconds($0), caption: C.stance, average: compares ? averages.stanceMilliseconds.map(milliseconds) : nil) },
        ].compactMap { $0 }
    }

    static func isRunningForm(_ number: StretchNumber) -> Bool {
        C.runningFormCaptions.contains(number.caption)
    }

    static func curves(_ bar: WorkoutBar, section: WorkoutSection) -> [StretchCurve] {
        guard let detail = bar.detail else { return [] }
        let noun = WorkoutBarText.noun(section).single
        let target = WorkoutChartText.paceTarget(section).map { $0.fast ... max($0.fast, $0.slow) }
        return [
            curve(detail.paces, title: String(format: C.paceCurveFormat, noun), band: target, isInverted: true, span: C.minimumPaceSpan, text: WorkoutFormat.clock),
            curve(detail.heartRates, title: String(format: C.heartRateCurveFormat, noun), band: nil, isInverted: false, span: C.minimumHeartRateSpan, text: whole),
        ].compactMap { $0 }
    }

    private static func curve(_ values: [Double], title: String, band: ClosedRange<Double>?, isInverted: Bool, span: Double, text: (Double) -> String) -> StretchCurve? {
        guard values.count > 1 else { return nil }
        return StretchCurve(
            title: title, range: String(format: C.curveRangeFormat, text(values[0]), text(values[values.count - 1])), values: values, band: band, isInverted: isInverted, minimumSpan: span
        )
    }

    private static func incomplete(_ bar: WorkoutBar) -> String? {
        bar.block.status == .incomplete ? String(format: C.incompleteFormat, WorkoutFormat.blockDistance(bar.block.distance)) : nil
    }

    private static func target(_ bar: WorkoutBar) -> String? {
        guard !TargetFitBuilder.isHeartRate(bar.target) || bar.fit == .onTarget else {
            return bar.fit == .none ? nil : WorkoutBarText.target(bar).map { $0.prefix(1).uppercased() + $0.dropFirst() + "." }
        }
        let excess = abs(TargetFitBuilder.excess(bar.block))
        let lap = relevantLap(bar.block)
        let climb = Int((lap?.climb ?? 0).rounded())
        let descent = Int((lap?.descent ?? 0).rounded())
        switch bar.fit {
        case .none: return nil
        case .onTarget: return C.onTarget
        case .above: return String(format: C.fasterFormat, excess, descent > climb ? String(format: C.descentFormat, descent) : "")
        case .below: return String(format: C.slowerFormat, excess, climb > descent ? String(format: C.climbFormat, climb) : "")
        }
    }

    private static func conditions(_ block: WorkoutBlock) -> [String] {
        let wind = KilometerWindBuilder.wind(block).map { wind in
            String(
                format: C.windFormat, wind.headwind ? WorkoutDetailConstants.headwindLabel : WorkoutDetailConstants.tailwindLabel, wind.speedText,
                WorkoutDetailConstants.calmPaceLabel, wind.calmPace
            )
        }
        return [KilometerElevationBuilder.elevation(block).map { String(format: C.flatPaceFormat, $0.flatPace) }, wind].compactMap { $0 }
    }

    private static func comparison(_ bar: WorkoutBar, section: WorkoutSection) -> String? {
        let efforts = section.efforts.filter { !$0.isMissing }
        guard efforts.count > 1, let pace = WorkoutBarScale.pace(bar), let average = section.averages.paceSeconds else { return nil }
        if section.kind == .repeats, efforts.count >= C.minimumRanked {
            let paces = efforts.compactMap(WorkoutBarScale.pace).map { Int($0.rounded()) }
            let own = Int(pace.rounded())
            let isAlone = paces.filter { $0 == own }.count == 1
            let noun = WorkoutBarText.noun(section).single
            if isAlone, own == paces.min() { return String(format: C.fastestFormat, noun, efforts.count) }
            if isAlone, own == paces.max() { return String(format: C.slowestFormat, noun, efforts.count) }
        }
        let difference = Int(pace.rounded()) - Int(average.rounded())
        guard difference != 0 else { return C.sameAsAverage }
        return String(format: difference < 0 ? C.fasterThanAverageFormat : C.slowerThanAverageFormat, abs(difference))
    }

    private static func pause(_ bar: WorkoutBar, section: WorkoutSection) -> StretchNumber? {
        guard let index = section.bars.firstIndex(where: { $0.id == bar.id }), index + 1 < section.bars.count, section.bars[index + 1].isPause else { return nil }
        let clock = WorkoutListModel.clockText(section.bars[index + 1].block.seconds)
        guard let rates = bar.detail?.pauseHeartRate else { return StretchNumber(value: clock, caption: C.pauseAfter, note: nil) }
        let drop = rates.from - rates.to
        return StretchNumber(
            value: drop == 0 ? C.sameHeartRate : String(format: drop > 0 ? C.dropFormat : C.riseFormat, abs(drop)), caption: String(format: C.pauseFormat, clock),
            note: String(format: C.pauseRangeFormat, rates.from, rates.to)
        )
    }

    private static func elevation(_ block: WorkoutBlock) -> StretchNumber? {
        guard block.laps.count == 1, let climb = block.laps[0].climb, let descent = block.laps[0].descent else { return nil }
        return StretchNumber(value: String(format: C.elevationFormat, Int(climb.rounded()), Int(descent.rounded())), caption: C.elevation, note: nil)
    }

    private static func relevantLap(_ block: WorkoutBlock) -> LapSummary? {
        block.laps.count == 1 && hasElevation(block.laps[0]) ? block.laps[0] : nil
    }

    private static func averages(_ section: WorkoutSection) -> StretchAverages {
        func average(_ value: (StretchDetail) -> Double?) -> Double? {
            let measured = section.efforts.compactMap { bar in bar.detail.flatMap(value).map { (value: $0, seconds: bar.block.seconds) } }
            let seconds = measured.reduce(0) { $0 + $1.seconds }
            return seconds > 0 ? measured.reduce(0) { $0 + $1.value * $1.seconds } / seconds : nil
        }
        return StretchAverages(cadence: average(\.cadence), strideMeters: average(\.strideMeters), stanceMilliseconds: average(\.stanceMilliseconds))
    }

    private static func number(_ value: String, caption: String, average: String?) -> StretchNumber {
        StretchNumber(value: value, caption: caption, note: average.map { $0 == value ? C.equalToAverage : String(format: C.averageFormat, $0) })
    }

    private static func heartRateNote(_ difference: Int) -> String {
        difference == 0 ? C.equalToAverage : String(format: difference > 0 ? C.aboveAverageFormat : C.belowAverageFormat, abs(difference))
    }

    private static func whole(_ value: Double) -> String { "\(Int(value.rounded()))" }
    private static func meters(_ value: Double) -> String { String(format: C.strideFormat, TodayText.decimal(value, fractionDigits: 2)) }
    private static func milliseconds(_ value: Double) -> String { String(format: C.stanceFormat, Int(value.rounded())) }
}
