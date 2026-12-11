import Foundation
import GarminAPI
import Insights
import Storage
import TrainingCore
import WorkoutAnalysis

enum PlannedBriefingBuilder {
    private typealias C = PlannedBriefingConstants

    static func briefing(_ input: BriefingInput) -> PlannedBriefing {
        let plan = input.plan
        let kind = kind(plan)
        let target = paceTarget(plan)
        let kilometers = (plan.estimatedMeters ?? 0) / WorkoutConstants.metersPerKilometer
        let heart = heartRange(input.similar)
        let maxHeart = average(input.similar.compactMap(\.maxHeartRate))
        let shown = bestHours(input.weather, startHour: input.startHour)
        let heat = PlannedHourHeat.seconds(shown, pace: PlannedHourHeat.referencePace(input), hotSessions: input.hotSessions)
        let heatComparison = coolest(shown).first.flatMap {
            PlannedHourHeat.comparison(best: $0.hour, hours: shown, heat: heat, startHour: input.startHour)
        }
        return PlannedBriefing(
            kind: kind,
            stats: stats(plan, target: target, kilometers: kilometers, similar: input.similar, goal: timeGoal(kind, goals: input.goals), estimate: input.completed == nil ? PlannedTimeEstimate.total(plan, fallback: input.easyBand) : nil),
            summary: summary(kind, plan: plan, target: target, kilometers: kilometers, input: input),
            tags: tags(input, kind: kind, target: target),
            phases: phases(kind, plan: plan, target: target, kilometers: kilometers, heart: heart, zones: input.zones),
            reps: kind == .intervals ? reps(plan, target: target, maxHeart: maxHeart) : [],
            repsNote: kind == .intervals && target != nil ? C.repsNote : nil,
            expectations: expectations(input.similar, heart: heart),
            expectationNote: input.similar.isEmpty ? nil : expectationNote(kind),
            attention: attention(kind, input: input, kilometers: kilometers),
            planB: planB(kind, plan: plan, target: target, kilometers: kilometers),
            previous: Array(input.similar.prefix(C.similarLimit)),
            previousNote: previousNote(input.similar),
            carry: carry(kind, plan: plan),
            raceNote: raceNote(kind, kilometers: kilometers, race: input.race),
            bestHours: shown,
            bestHoursNote: bestHoursNote(input.weather, startHour: input.startHour, heat: heat, comparison: heatComparison),
            course: input.course,
            comparison: comparison(input.completed, plan: plan, target: target, heart: heart),
            comparisonNote: comparisonNote(input.completed, plan: plan, target: target, heart: heart),
            watchTip: watchTip(kind, plan: plan, target: target, heart: heart, weather: input.weather, startHour: input.startHour),
            hourHeat: heat,
            hourPaces: PlannedHourHeat.paces(heatComparison, plan: plan, heat: heat)
        )
    }

    static func kind(_ plan: PlannedWorkout) -> PlannedKind {
        let repeats = plan.steps.contains { step in
            step.repeats > 1 && step.children.contains { $0.kind == .active || $0.kind == .other }
        }
        if repeats { return .intervals }
        if (plan.estimatedMeters ?? 0) >= C.longMeters || (plan.estimatedSeconds ?? 0) >= C.longSeconds { return .long }
        let title = plan.title.lowercased()
        let zoneHigh = plan.steps.flatMap(\.flattened).contains { step in
            if case .zone(let zone) = step.target { return zone >= C.tempoZone }
            return false
        }
        if zoneHigh || C.tempoWords.contains(where: title.contains) { return .tempo }
        return .easy
    }

    static func similarityKey(_ title: String) -> String {
        title.lowercased()
            .split(whereSeparator: { $0 == " " || $0 == "-" })
            .map(String.init)
            .filter { word in !word.contains(where: \.isNumber) && !C.ignoredTitleWords.contains(word) }
            .joined(separator: " ")
    }

    static func paceTarget(_ plan: PlannedWorkout) -> (fast: Double, slow: Double)? {
        for step in plan.steps.filter({ !$0.isStrides }).flatMap(\.flattened) where step.kind == .active || step.kind == .other {
            if case .pace(let fastest, let slowest) = step.target { return (fastest, slowest) }
        }
        return nil
    }

    private static func stats(_ plan: PlannedWorkout, target: (fast: Double, slow: Double)?, kilometers: Double, similar: [SimilarRun], goal: GoalSnapshot?, estimate: RunTimeRange?) -> [BriefingStat] {
        var stats: [BriefingStat] = []
        if kilometers > 0 { stats.append(BriefingStat(value: "\(km(kilometers)) km", label: C.statDistance)) }
        stats.append(BriefingStat(value: target.map { "\(clock($0.fast))–\(clock($0.slow))" } ?? C.freePace, label: C.statPace))
        if let estimate {
            stats.append(BriefingStat(value: RunTimeText.range(estimate), label: C.statTime))
        } else if let target, kilometers > 0, kind(plan) != .intervals {
            stats.append(BriefingStat(value: "\(duration(kilometers * target.fast))–\(duration(kilometers * target.slow))", label: C.statTime))
        } else if let seconds = plan.estimatedSeconds {
            stats.append(BriefingStat(value: "~\(duration(seconds))", label: C.statTime))
        }
        if let load = average(similar.compactMap(\.load)) {
            stats.append(BriefingStat(value: "~\(Int(load.rounded()))", label: C.statLoad))
        }
        if let goal, let pace = goal.targetPaceSecondsPerKm {
            stats.append(BriefingStat(value: clock(pace), label: String(format: C.statGoalPaceFormat, km(goal.distanceKm))))
        }
        return stats
    }

    private static func summary(_ kind: PlannedKind, plan: PlannedWorkout, target: (fast: Double, slow: Double)?, kilometers: Double, input: BriefingInput) -> String {
        var text: String
        switch kind {
        case .long:
            text = C.summaryLong
            if let race = input.race, kilometers > race.longestKilometers {
                text += String(format: C.summaryLongestFormat, km(kilometers))
            }
        case .intervals:
            let group = plan.steps.first { $0.repeats > 1 && !$0.children.isEmpty && !$0.isStrides }
            let size = group?.children.first { $0.kind == .active || $0.kind == .other }.flatMap(sizeText) ?? ""
            text = String(format: C.summaryIntervalsFormat, group?.repeats ?? 0, size, target.map { clock(mid($0)) } ?? "—")
        case .tempo:
            text = String(format: C.summaryTempoFormat, target.map { clock(mid($0)) } ?? "—")
        case .easy:
            text = C.summaryEasy
        }
        if let readiness = input.readiness {
            let format = readiness >= C.readinessGood ? C.summaryReadyFormat : readiness >= C.readinessLow ? C.summaryCarefulFormat : C.summaryLowFormat
            text += String(format: format, readiness)
        }
        return text
    }

    private static func tags(_ input: BriefingInput, kind: PlannedKind, target: (fast: Double, slow: Double)?) -> [BriefingTag] {
        var tags: [BriefingTag] = []
        if let readiness = input.readiness {
            let tone: BriefingTone = readiness >= C.readinessGood ? .good : readiness >= C.readinessLow ? .warn : .bad
            tags.append(BriefingTag(text: String(format: C.tagReadinessFormat, readiness), tone: tone))
        }
        if let race = input.race {
            tags.append(BriefingTag(text: String(format: C.tagRaceFormat, race.name, race.days), tone: .info))
        }
        if let hot = hotHour(input.weather, startHour: input.startHour) {
            tags.append(BriefingTag(text: String(format: C.tagHeatFormat, Int(hot.temperature.rounded()), hot.hour), tone: .warn))
        }
        if let target, let pace = timeGoal(kind, goals: input.goals)?.targetPaceSecondsPerKm {
            let gap = Int((mid(target) - pace).rounded())
            if gap >= Int(C.goalPaceTolerance) {
                tags.append(BriefingTag(text: String(format: C.tagGoalFasterFormat, gap), tone: .info))
            } else if gap <= -Int(C.goalPaceTolerance) {
                tags.append(BriefingTag(text: String(format: C.tagGoalSlowerFormat, -gap), tone: .info))
            } else {
                tags.append(BriefingTag(text: C.tagGoalOnPace, tone: .good))
            }
        }
        return tags
    }

    private static func timeGoal(_ kind: PlannedKind, goals: [GoalSnapshot]) -> GoalSnapshot? {
        guard kind == .intervals || kind == .tempo else { return nil }
        return goals.first { $0.kind == .time && C.goalTimeDistances.contains($0.distanceKm) && $0.targetPaceSecondsPerKm != nil }
    }

    private static func longGoalItem(_ goals: [GoalSnapshot]) -> BriefingItem? {
        guard let goal = goals.first(where: { $0.kind == .continuousLong }), case .continuousLong(let progress) = goal.progress else { return nil }
        let latest = progress.runs.filter { $0.pauses != nil }.max { $0.day < $1.day }
        guard let latest, let pauses = latest.pauses else {
            let pace = goal.targetPaceSecondsPerKm.map(clock) ?? C.freePace
            return BriefingItem(title: C.attentionGoalLongTitle, detail: String(format: C.attentionGoalLongNoDataFormat, km(goal.distanceKm), pace), tone: .info)
        }
        guard let last = pauses.max(by: { $0.startMeters < $1.startMeters }) else {
            return BriefingItem(title: C.attentionGoalLongTitle, detail: String(format: C.attentionGoalLongCleanFormat, shortDate(latest.day)), tone: .good)
        }
        let detail = String(format: C.attentionGoalLongPauseFormat, shortDate(latest.day), km(last.startMeters / WorkoutConstants.metersPerKilometer), Int(last.seconds.rounded()))
        return BriefingItem(title: C.attentionGoalLongTitle, detail: detail, tone: .warn)
    }

    private static func phases(
        _ kind: PlannedKind, plan: PlannedWorkout, target: (fast: Double, slow: Double)?, kilometers: Double, heart: (low: Double, high: Double)?, zones: PlanZones?
    ) -> [BriefingPhase] {
        let single = plan.steps.count == 1 && plan.steps[0].children.isEmpty
        guard kind != .intervals, single, let target, kilometers >= 5 else {
            return plan.steps.map { step in
                if step.isStrides {
                    return BriefingPhase(
                        when: PlanText.stridesTitle(step), length: nil, title: PlanText.stridesDetail(step), detail: TodayConstants.stridesNote,
                        zone: step.children.first.flatMap { zones?.zone($0) }
                    )
                }
                let name = step.children.isEmpty
                    ? TodayConstants.planStepNames[step.kind] ?? ""
                    : String(format: TodayConstants.planRepeatFormat, step.repeats)
                let detail = step.children.isEmpty ? PlanText.detail(step) : step.children.map(PlanText.detail).joined(separator: " + ")
                let single = (step.children.isEmpty ? [step] : step.children).lazy.compactMap(PlannedTimeEstimate.single).first
                let length = single.map { RunTimeText.step($0, repeated: !step.children.isEmpty) }
                let zone = (step.children.isEmpty ? [step] : step.children).compactMap { zones?.zone($0) }.max()
                return BriefingPhase(when: name, length: length, title: detail, detail: "", zone: zone)
            }
        }
        let total = Int(kilometers.rounded())
        let closing = max(2, Int((kilometers * C.closingShare).rounded()))
        let blockEnd = max(3, total - closing)
        var entry = String(format: C.phaseEntryFormat, clock(target.slow + C.entrySlowerSeconds), clock(target.slow))
        if let heart { entry += String(format: C.phaseEntryHeartFormat, Int((heart.low - C.heartMargin).rounded())) }
        var block = String(format: C.phaseBlockFormat, clock(mid(target)))
        if let heart { block += String(format: C.phaseBlockHeartFormat, Int(heart.high.rounded()), clock(target.slow)) }
        var close = C.phaseClose
        if let heart { close += String(format: C.phaseCloseHeartFormat, Int((heart.high + C.heartMargin).rounded()), max(blockEnd, total - 2)) }
        return [
            BriefingPhase(when: C.phaseEntryWhen, length: minutes(2 * target.slow), title: C.phaseEntryTitle, detail: entry),
            BriefingPhase(
                when: String(format: C.phaseBlockWhenFormat, blockEnd),
                length: minutes(Double(blockEnd - 2) * mid(target)),
                title: String(format: C.phaseBlockTitleFormat, clock(target.fast), clock(target.slow)),
                detail: block,
                zone: plan.steps.first.flatMap { zones?.zone($0) }
            ),
            BriefingPhase(when: String(format: C.phaseCloseWhenFormat, blockEnd, total), length: minutes(Double(total - blockEnd) * mid(target)), title: C.phaseCloseTitle, detail: close),
        ]
    }

    private static func reps(_ plan: PlannedWorkout, target: (fast: Double, slow: Double)?, maxHeart: Double?) -> [BriefingRep] {
        guard let target, let group = plan.steps.first(where: { $0.repeats > 1 && !$0.children.isEmpty && !$0.isStrides }) else { return [] }
        let count = group.repeats
        let middle = mid(target)
        let early = middle + (target.slow - middle) / 2
        let late = middle - (middle - target.fast) / 2
        let heart = { (offset: Double) in maxHeart.map { String(format: C.repsHeartFormat, Int(($0 - offset).rounded())) } }
        guard count >= 6 else {
            let half = count / 2
            return [
                BriefingRep(label: label(1, half), pace: clock(early), heartRate: heart(6), note: C.repsEarly),
                BriefingRep(label: label(half + 1, count), pace: clock(late), heartRate: heart(0), note: C.repsLate),
            ]
        }
        return [
            BriefingRep(label: label(1, 2), pace: clock(early), heartRate: heart(8), note: C.repsEarly),
            BriefingRep(label: label(3, count - 3), pace: clock(middle), heartRate: heart(4), note: C.repsMiddle),
            BriefingRep(label: label(count - 2, count), pace: clock(late), heartRate: heart(0), note: C.repsLate),
        ]
    }

    private static func expectations(_ similar: [SimilarRun], heart: (low: Double, high: Double)?) -> [BriefingStat] {
        var stats: [BriefingStat] = []
        if let heart { stats.append(BriefingStat(value: "\(Int(heart.low.rounded()))–\(Int(heart.high.rounded()))", label: C.expectHeart)) }
        let effects = similar.compactMap(\.aerobicEffect)
        if let low = effects.min(), let high = effects.max() {
            stats.append(BriefingStat(value: low == high ? decimal(low) : "\(decimal(low))–\(decimal(high))", label: C.expectEffect))
        }
        if let effect = average(effects), let hours = C.recoveryHours.last(where: { effect >= $0.effect })?.hours ?? C.recoveryHours.first?.hours {
            stats.append(BriefingStat(value: hours, label: C.expectRecovery))
        }
        return stats
    }

    private static func expectationNote(_ kind: PlannedKind) -> String {
        switch kind {
        case .long, .tempo: C.expectNoteLong
        case .intervals: C.expectNoteIntervals
        case .easy: C.expectNoteDefault
        }
    }

    private static func attention(_ kind: PlannedKind, input: BriefingInput, kilometers: Double) -> [BriefingItem] {
        var items: [BriefingItem] = []
        if let hot = hotHour(input.weather, startHour: input.startHour) {
            items.append(BriefingItem(title: C.attentionHeatTitle, detail: String(format: C.attentionHeatFormat, Int(hot.temperature.rounded()), hot.hour, heatSlowdown(hot, input: input)), tone: .warn))
        }
        if let fade = input.similar.first?.fadeSecondsPerKm, fade >= C.fadeSignificant {
            items.append(BriefingItem(title: C.attentionFadeTitle, detail: String(format: C.attentionFadeFormat, Int(fade.rounded())), tone: .warn))
        }
        if input.weekPlannedKm > 0 {
            let projected = km(input.weekPlannedKm)
            let detail = input.weekGoalKm.map { String(format: C.attentionWeekFormat, projected, km($0)) } ?? String(format: C.attentionWeekNoGoalFormat, projected)
            items.append(BriefingItem(title: C.attentionWeekTitle, detail: detail, tone: .info))
        }
        if let days = input.daysSinceHard, kind != .easy {
            let short = days < 2
            items.append(BriefingItem(
                title: C.attentionRecoveryTitle,
                detail: String(format: short ? C.attentionRecoveryShortFormat : C.attentionRecoveryGoodFormat, days),
                tone: short ? .warn : .good
            ))
        }
        if kind == .long, let item = longGoalItem(input.goals) {
            items.append(item)
        }
        if let readiness = input.readiness, readiness < C.readinessLow {
            items.insert(BriefingItem(title: C.attentionReadinessTitle, detail: String(format: C.attentionReadinessFormat, readiness), tone: .bad), at: 0)
        }
        return items
    }

    private static func planB(_ kind: PlannedKind, plan: PlannedWorkout, target: (fast: Double, slow: Double)?, kilometers: Double) -> [BriefingItem] {
        let reduced: String
        switch kind {
        case .long:
            let easy = (target?.slow ?? 300) + C.reducedEasyPaceExtra
            reduced = String(format: C.planBLongFormat, km((kilometers * C.reducedLongShare).rounded()), clock(easy))
        case .intervals:
            let count = plan.steps.first { $0.repeats > 1 && !$0.isStrides }?.repeats ?? 0
            reduced = String(format: C.planBIntervalsFormat, max(1, Int((Double(count) * C.reducedRepsShare).rounded())), count)
        case .tempo, .easy:
            reduced = C.planBDefault
        }
        return [
            BriefingItem(title: String(format: C.planBLowTitleFormat, C.readinessLow), detail: reduced, tone: .warn),
            BriefingItem(title: C.planBPainTitle, detail: C.planBPain, tone: .bad),
        ]
    }

    private static func previousNote(_ similar: [SimilarRun]) -> String? {
        guard let latest = similar.first else { return nil }
        if let fade = latest.fadeSecondsPerKm, fade >= C.fadeSignificant {
            return String(format: C.previousNoteFadeFormat, shortDate(latest.day), Int(fade.rounded()))
        }
        return C.previousNoteSteady
    }

    private static func carry(_ kind: PlannedKind, plan: PlannedWorkout) -> [String] {
        let minutes = (plan.estimatedSeconds ?? 0) / 60
        var items: [String] = []
        if minutes >= C.hydrationMinutes { items.append(C.carryHydration) }
        if minutes >= C.gelMinutes { items.append(String(format: C.carryGelFormat, max(1, Int(minutes / C.gelEveryMinutes)))) }
        items.append(C.carryWatch)
        if kind == .long { items.append(C.carryShoes) }
        return items
    }

    private static func raceNote(_ kind: PlannedKind, kilometers: Double, race: PlannedRaceContext?) -> String? {
        guard kind == .long, let race, kilometers > race.longestKilometers else { return nil }
        if kilometers >= race.longTargetKilometers, race.longestKilometers < race.longTargetKilometers {
            return String(format: C.raceLongDoneFormat, race.name, km(kilometers), km(race.longTargetKilometers))
        }
        return String(format: C.raceLongProgressFormat, race.name, km(race.longTargetKilometers))
    }

    static func bestHours(_ weather: [HourlyWeather], startHour: Int? = nil) -> [HourlyWeather] {
        let first = startHour ?? C.morningHours.lowerBound
        let last = startHour == nil ? C.morningHours.upperBound : C.lastStartHour
        return weather.filter { $0.hour >= first && $0.hour <= last }.sorted { $0.hour < $1.hour }
    }

    static func coolest(_ hours: [HourlyWeather]) -> [HourlyWeather] {
        let sorted = hours.sorted { $0.hour < $1.hour }
        guard sorted.count >= C.bestHoursCount else { return sorted }
        let windows = (0...(sorted.count - C.bestHoursCount)).map { Array(sorted[$0..<($0 + C.bestHoursCount)]) }
        return windows.min { $0.map(\.temperature).reduce(0, +) < $1.map(\.temperature).reduce(0, +) } ?? []
    }

    private static func bestHoursNote(
        _ weather: [HourlyWeather], startHour: Int?, heat: [Int: Int], comparison: HourHeatComparison?
    ) -> String? {
        guard let first = coolest(bestHours(weather, startHour: startHour)).first else { return nil }
        if !heat.isEmpty {
            let degrees = Int(first.temperature.rounded())
            let base = String(format: startHour == nil ? C.bestHoursBaseFormat : C.bestHoursAheadFormat, first.hour, degrees)
            if let comparison {
                return base + String(format: C.bestHoursSavedFormat, comparison.best, comparison.reference, comparison.saved)
            }
            guard heat.values.contains(where: { $0 > 0 }) else { return startHour == nil ? C.bestHoursCool : C.bestHoursAheadCool }
            return base
        }
        let hot = hotHour(weather, startHour: startHour)
        guard startHour != nil else {
            guard let hot else { return C.bestHoursCool }
            return String(format: C.bestHoursFormat, first.hour, Int(first.temperature.rounded()), hot.hour, C.heatSlowdown)
        }
        guard let hot else { return C.bestHoursAheadCool }
        let best = String(format: C.bestHoursAheadFormat, first.hour, Int(first.temperature.rounded()))
        return hot.hour == first.hour ? best : best + String(format: C.bestHoursAheadHeatFormat, hot.hour, C.heatSlowdown)
    }

    private static func heatSlowdown(_ hour: HourlyWeather, input: BriefingInput) -> String {
        let pace = PlannedHourHeat.referencePace(input)
        guard let seconds = PlannedHourHeat.seconds([hour], pace: pace, hotSessions: input.hotSessions)[hour.hour] else { return C.heatSlowdown }
        return seconds > 0 ? String(format: C.heatSecondsFormat, seconds) : C.heatBelowMinimum
    }

    private static func hotHour(_ weather: [HourlyWeather], startHour: Int?) -> HourlyWeather? {
        if let startHour {
            return weather.first { $0.hour == startHour && $0.temperature >= C.hotTemperature }
        }
        return weather.first { $0.hour == C.plannedHour + 1 && $0.temperature >= C.hotTemperature }
            ?? weather.first { $0.hour == C.plannedHour && $0.temperature >= C.hotTemperature }
    }

    private static func comparison(_ done: CompletedCheck?, plan: PlannedWorkout, target: (fast: Double, slow: Double)?, heart: (low: Double, high: Double)?) -> [BriefingComparison] {
        guard let done else { return [] }
        var rows: [BriefingComparison] = []
        if let meters = plan.estimatedMeters, meters > 0 {
            let planned = meters / WorkoutConstants.metersPerKilometer
            rows.append(BriefingComparison(label: C.compareDistance, planned: "\(km(planned)) km", done: "\(km(done.kilometers)) km", ok: done.kilometers >= planned * 0.9))
        }
        if let target, let pace = done.paceSecondsPerKm {
            rows.append(BriefingComparison(label: done.isBlocks ? C.compareBlocksPace : C.comparePace, planned: "\(clock(target.fast))–\(clock(target.slow))", done: clock(pace), ok: pace >= target.fast - 3 && pace <= target.slow + 3))
        }
        if let heart, let average = done.averageHeartRate {
            rows.append(BriefingComparison(label: done.isBlocks ? C.compareBlocksHeart : C.compareHeart, planned: "\(Int(heart.low.rounded()))–\(Int(heart.high.rounded()))", done: "\(Int(average.rounded()))", ok: average <= heart.high + 3))
        }
        if let fade = done.fadeSecondsPerKm {
            rows.append(BriefingComparison(label: done.isBlocks ? C.compareBlocksFade : C.compareFade, planned: C.compareSteady, done: String(format: C.compareFadeFormat, Int(max(0, fade).rounded())), ok: fade < C.fadeSignificant))
        }
        return rows
    }

    private static func comparisonNote(_ done: CompletedCheck?, plan: PlannedWorkout, target: (fast: Double, slow: Double)?, heart: (low: Double, high: Double)?) -> String? {
        let rows = comparison(done, plan: plan, target: target, heart: heart)
        guard !rows.isEmpty else { return nil }
        return rows.allSatisfy(\.ok) ? C.compareDoneNote : C.comparePartialNote
    }

    private static func watchTip(_ kind: PlannedKind, plan: PlannedWorkout, target: (fast: Double, slow: Double)?, heart: (low: Double, high: Double)?, weather: [HourlyWeather], startHour: Int?) -> String? {
        let text: String?
        if let hot = hotHour(weather, startHour: startHour) {
            text = String(format: C.watchHeatFormat, Int(hot.temperature.rounded()), hot.hour)
        } else if let heart, let target {
            let minutes = (plan.estimatedSeconds ?? 0) / 60
            let extra = minutes >= C.gelMinutes
                ? String(format: C.watchGel, max(1, Int((C.gelEveryMinutes * 60 / mid(target)).rounded())))
                : String(format: C.watchPaceFormat, clock(mid(target)))
            text = String(format: C.watchHeartFormat, Int(heart.high.rounded()), extra)
        } else {
            text = target.map { String(format: C.watchPaceFormat, clock(mid($0))) }
        }
        return text.map { String($0.prefix(C.watchTipLength)) }
    }

    private static func heartRange(_ similar: [SimilarRun]) -> (low: Double, high: Double)? {
        let values = similar.compactMap(\.averageHeartRate)
        guard let low = values.min(), let high = values.max() else { return nil }
        return low == high ? (low - 3, high + 3) : (low, high)
    }

    private static func label(_ first: Int, _ last: Int) -> String {
        if first == last { return String(format: C.repsLabelSingle, first) }
        if last == first + 1 { return String(format: C.repsLabelPair, first, last) }
        return String(format: C.repsLabelRange, first, last)
    }

    private static func sizeText(_ step: PlannedStep) -> String? {
        if let meters = step.meters {
            return meters < 3_000 ? "\(Int(meters.rounded())) m" : "\(km(meters / WorkoutConstants.metersPerKilometer)) km"
        }
        return step.seconds.map { "\(Int(($0 / 60).rounded())) min" }
    }

    private static func mid(_ target: (fast: Double, slow: Double)) -> Double { (target.fast + target.slow) / 2 }
    private static func average(_ values: [Double]) -> Double? { values.isEmpty ? nil : values.reduce(0, +) / Double(values.count) }
    private static func clock(_ seconds: Double) -> String { WorkoutFormat.clock(seconds) }
    private static func km(_ value: Double) -> String { TodayText.decimal(value, fractionDigits: value.rounded() == value ? 0 : 1) }
    private static func decimal(_ value: Double) -> String { TodayText.decimal(value, fractionDigits: 1) }
    private static func minutes(_ seconds: Double) -> String { String(format: C.lengthMinutesFormat, Int((seconds / 60).rounded())) }
    private static func shortDate(_ day: Day) -> String { day.chartDate.formatted(.dateTime.day().month(.abbreviated).locale(WorkoutConstants.locale)) }

    private static func duration(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        return hours > 0 ? "\(hours)h\(String(format: "%02d", minutes))" : "\(minutes) min"
    }
}
