import Foundation
import GarminAPI
import Insights
import Storage
import LoopCore
import WorkoutAnalysis

enum PlannedBriefingBuilder {
    private typealias C = PlannedBriefingConstants

    static func briefing(_ input: BriefingInput) -> PlannedBriefing {
        let plan = input.plan
        let kind = input.loop?.isLong == true ? .long : kind(plan)
        let target = paceTarget(plan)
        let kilometers = (plan.estimatedMeters ?? 0) / WorkoutConstants.metersPerKilometer
        let heart = heartRange(input.similar)
        let maxHeart = average(input.similar.filter(\.isHeartRateComparable).compactMap(\.maxHeartRate))
        let phases = phases(kind, plan: plan, target: target, kilometers: kilometers, heart: heart, zones: input.zones)
        let reps = kind == .intervals ? reps(plan, target: target, maxHeart: maxHeart) : []
        return PlannedBriefing(
            kind: kind,
            stats: stats(plan, target: target, kilometers: kilometers, similar: input.similar, goal: timeGoal(kind, goals: input.goals), estimate: input.completed == nil ? input.loop?.time ?? PlannedTimeEstimate.total(plan, fallback: input.easyBand) : nil),
            summary: summary(kind, plan: plan, target: target, kilometers: kilometers, input: input),
            tags: tags(input, kind: kind, target: target),
            phases: phases,
            reps: reps,
            repsNote: kind == .intervals && target != nil ? C.repsNote : nil,
            progression: progression(reps: reps, entry: phases.first { $0.when == C.phaseEntryWhen }, heart: heart),
            expectations: expectations(input.similar, heart: heart),
            expectationNote: input.similar.isEmpty ? nil : expectationNote(kind),
            context: context(input),
            expected: input.completed == nil ? expected(input, kind: kind, target: target) : nil,
            attention: attention(kind, input: input, kilometers: kilometers),
            planB: planB(kind, input: input, target: target, kilometers: kilometers),
            previous: Array(input.similar.prefix(C.similarLimit)),
            previousNote: previousNote(input.similar),
            carry: carry(kind, plan: plan),
            raceNote: isRaceDay(input) ? nil : raceNote(kind, kilometers: kilometers, race: input.race),
            course: input.course,
            comparison: comparison(input.completed, plan: plan, target: target, heart: heart),
            comparisonNote: comparisonNote(input.completed, plan: plan, target: target, heart: heart),
            watchTip: watchTip(input.gel, target: target, heart: heart)
        )
    }

    static func kind(_ plan: PlannedWorkout) -> PlannedKind {
        let repeats = plan.steps.contains { step in
            step.repeats > 1 && !step.isAccelerations && step.children.contains { $0.kind == .active || $0.kind == .other }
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
        for step in plan.steps.filter({ !$0.isAccelerations }).flatMap(\.flattened) where step.kind == .active || step.kind == .other {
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
            let group = plan.steps.first { $0.repeats > 1 && !$0.children.isEmpty && !$0.isAccelerations }
            let size = group?.children.first { $0.kind == .active || $0.kind == .other }.flatMap(sizeText) ?? ""
            text = String(format: C.summaryIntervalsFormat, group?.repeats ?? 0, size, target.map { clock(mid($0)) } ?? "—")
        case .tempo:
            text = String(format: C.summaryTempoFormat, target.map { clock(mid($0)) } ?? "—")
        case .easy:
            text = C.summaryEasy
            if let strides = plan.steps.first(where: \.isAccelerations),
               let size = strides.children.first(where: { $0.kind == .active || $0.kind == .other }).flatMap(sizeText) {
                text += String(format: C.summaryAccelerationsFormat, strides.repeats, size)
            }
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

    static func timeGoal(_ kind: PlannedKind, goals: [GoalSnapshot]) -> GoalSnapshot? {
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
            return plan.steps.enumerated().map { index, step in
                if step.isStrides {
                    return BriefingPhase(
                        when: PlanText.stridesTitle(step, workout: plan.title), length: nil, title: PlanText.stridesDetail(step, workout: plan.title),
                        detail: TrainerHillsText.isHillRun(plan.title) ? TrainerHillsText.note
                            : index == plan.steps.count - 1 ? TodayConstants.stridesClosingNote : TodayConstants.stridesNote,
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

    static func reps(_ plan: PlannedWorkout, target: (fast: Double, slow: Double)?, maxHeart: Double?) -> [BriefingRep] {
        guard let target, let group = plan.steps.first(where: { $0.repeats > 1 && !$0.children.isEmpty && !$0.isAccelerations }) else { return [] }
        let count = group.repeats
        let middle = mid(target)
        let early = middle + (target.slow - middle) / 2
        let late = middle - (middle - target.fast) / 2
        let beats = { (offset: Double) in maxHeart.map { Int(($0 - offset).rounded()) } }
        let rep = { (label: String, pace: Double, offset: Double, note: String) in
            BriefingRep(label: label, pace: clock(pace), heartRate: beats(offset).map { String(format: C.repsHeartFormat, $0) }, note: note, heartBeats: beats(offset), paceSeconds: pace)
        }
        guard count >= 6 else {
            let half = count / 2
            return [
                rep(label(1, half), early, 6, C.repsEarly),
                rep(label(half + 1, count), late, 0, C.repsLate),
            ]
        }
        return [
            rep(label(1, 2), early, 8, C.repsEarly),
            rep(label(3, count - 3), middle, 4, C.repsMiddle),
            rep(label(count - 2, count), late, 0, C.repsLate),
        ]
    }

    private static func progression(reps: [BriefingRep], entry: BriefingPhase?, heart: (low: Double, high: Double)?) -> String? {
        if let first = reps.first, let last = reps.last {
            if reps.count > 2 {
                let middle = reps[1]
                let pace = String(format: C.progressionMiddleFormat, first.pace, middle.pace, last.pace)
                guard let low = first.heartBeats, let mid = middle.heartBeats, let high = last.heartBeats else { return pace }
                return pace + " " + String(format: C.progressionHeartMiddleFormat, low, mid, high)
            }
            let pace = first.pace == last.pace ? String(format: C.progressionSteadyFormat, first.pace) : String(format: C.progressionPaceFormat, first.pace, last.pace)
            guard let low = first.heartBeats, let high = last.heartBeats else { return pace }
            return pace + " " + String(format: C.progressionHeartFormat, low, high)
        }
        let average = heart.map { String(format: C.progressionAverageFormat, Int($0.low.rounded()), Int($0.high.rounded())) }
        let parts = [entry?.detail, average].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    private static func context(_ input: BriefingInput) -> [BriefingStat] {
        var stats: [BriefingStat] = []
        if input.completed == nil, input.plan.day == input.today.iso, let readiness = input.readiness {
            stats.append(BriefingStat(value: "\(readiness)", label: C.readinessCaption))
        }
        if input.completed == nil, !isRaceDay(input), let days = input.race?.days, days > 0 {
            stats.append(BriefingStat(value: days == 1 ? C.raceDay : String(format: C.raceDaysFormat, days), label: C.raceCaption))
        }
        return stats
    }

    private static func expected(_ input: BriefingInput, kind: PlannedKind, target: (fast: Double, slow: Double)?) -> PlannedExpected? {
        var rows: [BriefingStat] = []
        let effects = input.similar.compactMap(\.aerobicEffect)
        if let range = effectRange(effects) { rows.append(BriefingStat(value: range, label: C.expectedEffect)) }
        if let hours = recovery(effects) { rows.append(BriefingStat(value: hours, label: C.expectedRecovery)) }
        if let load = average(input.similar.compactMap(\.load)) { rows.append(BriefingStat(value: "\(Int(load.rounded()))", label: C.expectedLoad)) }
        var note: String?
        if let goal = timeGoal(kind, goals: input.goals), let pace = goal.targetPaceSecondsPerKm {
            rows.append(BriefingStat(value: clock(pace), label: String(format: C.expectedGoalFormat, km(goal.distanceKm))))
            note = target.map { goalNote(goalGap(mid($0), goalPace: pace)) }
        }
        return rows.isEmpty ? nil : PlannedExpected(rows: rows, goalNote: note)
    }

    static func goalGap(_ pace: Double, goalPace: Double) -> Int { Int((pace - goalPace).rounded()) }

    private static func goalNote(_ gap: Int) -> String {
        guard abs(gap) >= Int(C.goalPaceTolerance) else { return C.goalOnPace }
        return String(format: gap > 0 ? C.goalSlowerFormat : C.goalFasterFormat, abs(gap))
    }

    static func effectBounds(_ effects: [Double]) -> ClosedRange<Double>? {
        guard let low = effects.min(), let high = effects.max() else { return nil }
        return low...high
    }

    private static func effectRange(_ effects: [Double]) -> String? {
        effectBounds(effects).map(effectText)
    }

    static func effectText(_ bounds: ClosedRange<Double>) -> String {
        let (low, high) = (decimal(bounds.lowerBound), decimal(bounds.upperBound))
        return low == high ? low : "\(low)–\(high)"
    }

    private static func recovery(_ effects: [Double]) -> String? {
        guard let effect = average(effects) else { return nil }
        return C.recoveryHours.last { effect >= $0.effect }?.hours ?? C.recoveryHours.first?.hours
    }

    private static func expectations(_ similar: [SimilarRun], heart: (low: Double, high: Double)?) -> [BriefingStat] {
        var stats: [BriefingStat] = []
        if let heart { stats.append(BriefingStat(value: "\(Int(heart.low.rounded()))–\(Int(heart.high.rounded()))", label: C.expectHeart)) }
        let effects = similar.compactMap(\.aerobicEffect)
        if let range = effectRange(effects) { stats.append(BriefingStat(value: range, label: C.expectEffect)) }
        if let hours = recovery(effects) { stats.append(BriefingStat(value: hours, label: C.expectRecovery)) }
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
                detail: short
                    ? String(format: recoveryFormat(input.loop), days == 0 ? C.sameDay : C.dayBefore)
                    : String(format: C.attentionRecoveryGoodFormat, days),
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

    private static func recoveryFormat(_ loop: BriefingLoopDay?) -> String {
        guard let loop else { return C.attentionRecoveryShortFormat }
        return loop.canChange ? C.attentionRecoveryChangeFormat : C.attentionRecoveryReducedFormat
    }

    private static func planB(_ kind: PlannedKind, input: BriefingInput, target: (fast: Double, slow: Double)?, kilometers: Double) -> [BriefingItem] {
        let reduced: String
        switch kind {
        case .long:
            let easy = input.loop == nil ? nil : input.easyBand.map { "\(clock($0.fastest))–\(clock($0.slowest))" }
            let pace = easy ?? clock((target?.slow ?? 300) + C.reducedEasyPaceExtra)
            reduced = String(format: C.planBLongFormat, km((kilometers * C.reducedLongShare).rounded()), pace)
        case .intervals:
            let count = input.plan.steps.first { $0.repeats > 1 && !$0.isAccelerations }?.repeats ?? 0
            reduced = String(format: C.planBIntervalsFormat, max(1, Int((Double(count) * C.reducedRepsShare).rounded())), count)
        case .tempo:
            reduced = C.planBTempo
        case .easy:
            reduced = C.planBEasy
        }
        return [
            BriefingItem(title: String(format: C.planBLowTitleFormat, C.readinessLow), detail: reduced, tone: .warn),
            BriefingItem(title: C.planBPainTitle, detail: input.loop == nil ? C.planBPain : C.planBPainLoop, tone: .bad),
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
        items.append(C.carryWatch)
        if kind == .long { items.append(C.carryShoes) }
        return items
    }

    private static func isRaceDay(_ input: BriefingInput) -> Bool {
        guard let race = input.race, let day = Day(iso: input.plan.day) else { return false }
        return input.today.days(until: day) == race.days
    }

    private static func raceNote(_ kind: PlannedKind, kilometers: Double, race: PlannedRaceContext?) -> String? {
        guard kind == .long, let race, kilometers > race.longestKilometers else { return nil }
        if kilometers >= race.longTargetKilometers, race.longestKilometers < race.longTargetKilometers {
            return String(format: C.raceLongDoneFormat, race.name, km(kilometers), km(race.longTargetKilometers))
        }
        return String(format: C.raceLongProgressFormat, race.name, km(race.longTargetKilometers))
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

    private static func watchTip(_ gel: GelPlan?, target: (fast: Double, slow: Double)?, heart: (low: Double, high: Double)?) -> String? {
        let text: String?
        if let heart, let target {
            let extra = gel?.gels.first.map { String(format: C.watchGel, GelPlanText.kilometer($0.km)) } ?? String(format: C.watchPaceFormat, clock(mid(target)))
            text = String(format: C.watchHeartFormat, Int(heart.high.rounded()), extra)
        } else {
            text = target.map { String(format: C.watchPaceFormat, clock(mid($0))) }
        }
        return text.map { String($0.prefix(C.watchTipLength)) }
    }

    static func heartRange(_ similar: [SimilarRun]) -> (low: Double, high: Double)? {
        let values = similar.filter(\.isHeartRateComparable).compactMap(\.averageHeartRate)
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

    static func mid(_ target: (fast: Double, slow: Double)) -> Double { (target.fast + target.slow) / 2 }
    static func average(_ values: [Double]) -> Double? { values.isEmpty ? nil : values.reduce(0, +) / Double(values.count) }
    private static func clock(_ seconds: Double) -> String { WorkoutFormat.clock(seconds) }
    static func km(_ value: Double) -> String { TodayText.decimal(value, fractionDigits: value.rounded() == value ? 0 : 1) }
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
