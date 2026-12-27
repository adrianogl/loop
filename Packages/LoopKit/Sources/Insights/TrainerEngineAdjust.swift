import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    public static func adjust(
        _ plan: TrainerPlan, history: TrainerHistory, today: Day, now: Date, trigger: TrainerTrigger, endsByHand: Bool = false
    ) -> TrainerPlan {
        switch trigger {
        case .created, .readiness, .workout:
            return plan
        case .request(let request) where request.category == .goalChanged || request.category == .other:
            return recreate(plan, history: history, today: today, now: now, request: request)
        case .lightWeek(let day):
            guard day >= today.isoWeekStart, plan.weeks.contains(where: { $0.start == day }) else { return plan }
            var toggled = plan
            if toggled.earlyLightWeeks[day] != nil {
                toggled.earlyLightWeeks[day] = nil
            } else if let at = toggled.lightWeeks.firstIndex(of: day) {
                toggled.lightWeeks.remove(at: at)
            } else {
                toggled.lightWeeks.append(day)
            }
            return adjustSkeleton(toggled, history: history, today: today, now: now, trigger: trigger)
        case .edited(let edit):
            return edit.days.isEmpty ? applyEdit(plan, edit: edit, history: history, today: today, now: now) : plan
        case .longModeChanged:
            var toggled = plan
            toggled.longMode = plan.longMode == .blocks ? .continuous : .blocks
            toggled.longStageStreak = 0
            toggled.longStageMisses = 0
            if toggled.longMode == .blocks {
                toggled.longStage = initialLongStage(
                    history: history, plan: plan, today: today, meters: currentLongMeters(plan.weeks, today: today)
                )
            }
            return adjustSkeleton(toggled, history: history, today: today, now: now, trigger: trigger)
        default:
            return adjustSkeleton(plan, history: history, today: today, now: now, trigger: trigger, endsByHand: endsByHand)
        }
    }

    static func chosenVolumes(_ plan: TrainerPlan, history: TrainerHistory, today: Day) -> (start: Double, peak: Double) {
        let start = plan.startMeters ?? plan.weeks.first?.skeletonMeters ?? averageWeeklyMeters(history: history, today: today)
        return (start, max(start, plan.peakMeters ?? defaultPeak(from: start)))
    }

    private static func recreate(
        _ plan: TrainerPlan, history: TrainerHistory, today: Day, now: Date, request: TrainerRequest
    ) -> TrainerPlan {
        let text = T.requestSummary(request, until: request.from)
        return rebuild(
            plan, from: plan, history: history, today: today, now: now, trigger: .request(request), summary: text,
            reasons: TrainerChangeReasons(long: text), leading: [], notify: { $0 >= request.from }
        )
    }

    static func rebuild(
        _ plan: TrainerPlan, from source: TrainerPlan, history: TrainerHistory, today: Day, now: Date, trigger: TrainerTrigger,
        summary: String, reasons: TrainerChangeReasons, leading: [TrainerChange], notify: ((Day) -> Bool)?
    ) -> TrainerPlan {
        let today = firstPlannedDay(plan, today: today)
        if let aligned = aligningCycle(plan, source: source, today: today) {
            return rebuild(
                aligned.plan, from: aligned.source, history: history, today: today, now: now, trigger: trigger, summary: summary, reasons: reasons,
                leading: leading, notify: notify
            )
        }
        let closedToday = source.cycle == nil && source.weeks.contains { $0.index <= 0 && $0.start == today.isoWeekStart }
        let from = closedToday ? today.isoWeekStart.adding(days: C.daysPerWeek) : today
        let keptWeeks = source.weeks.filter { $0.start < from.isoWeekStart || $0.index <= 0 }
        let volumes = chosenVolumes(source, history: history, today: today)
        let before = chosenVolumes(plan, history: history, today: today)
        let keepsHolds = isPlanEdit(trigger) && volumes == before && plan.target.isSameGoal(as: source.target)
        var progress = TrainerBuildProgress(
            plan: source, changesStart: volumes.start != before.start, requests: activeRequests(of: plan, today: from)
        )
        if keepsHolds {
            let firstStart = from.isoWeekStart
            progress.adjustment.fatigueWeeks = plan.fatigueWeeks.filter { $0.key >= firstStart }
            progress.adjustment.heldLongs = plan.heldLongs.merging(skippedCaps(plan)) { min($0, $1) }.filter { $0.key >= firstStart }
            progress.longCaps = progress.adjustment.heldLongs.merging(plan.cappedLongs) { min($0, $1) }
        }
        let fresh = build(
            target: source.target, structure: source.structure, strength: source.strength, history: history, today: from,
            offset: keptWeeks.filter { $0.index > 0 }.count,
            startMeters: volumes.start, peakMeters: volumes.peak, lightWeeks: source.lightWeeks,
            longMode: source.longMode, longStage: source.longStage, paceOverrides: source.paceOverrides,
            earlyLightWeeks: source.earlyLightWeeks, calmWeeks: source.calmWeeks,
            lastRecovery: keptWeeks.last { $0.isRecovery && $0.index > 0 }?.index, outAndBack: source.outAndBack, kept: keptWeeks,
            hills: source.hills, longFinish: source.longPlan.finish, longPendingFrom: source.longPlan.pendingFrom, startsOn: source.startsOn,
            earlierMeters: source.weeks.first { $0.start == from.isoWeekStart }?.earlierMeters ?? 0,
            progress: progress
        )
        let carried = plan.workouts.filter { workout in
            workout.day >= today && keptWeeks.contains { $0.start == workout.day.isoWeekStart }
        }
        let protected = protectingEdited(
            existing: plan.workouts, generated: carried + fresh.workouts, history: history, keepDone: true, notify: notify
        )
        let merged = plan.workouts.filter { $0.day < today } + protected.workouts
        let freshWeeks = withPlannedMeters(
            keptWeeks + fresh.weeks, workouts: merged, structure: source.structure, target: source.target, history: history, today: today,
            paces: fresh.paces
        )
        let oldWindow = plan.workouts.filter { $0.day >= today }
        var changes = groupingDistant(
            workoutChanges(old: oldWindow, new: protected.workouts, reasons: TrainerChangeReasons(override: reasons.override)),
            today: today, weeks: freshWeeks
        )
        if let change = skeletonChange(old: plan.weeks, new: freshWeeks, reasons: reasons, held: false) {
            changes.insert(change, at: 0)
        }
        changes = leading + changes
        changes += protected.notices
        changes += newWeekChanges(oldEnd: oldWindow.map(\.day).max(), new: protected.workouts, weeks: freshWeeks)
        var cleared = source
        if progress.changesStart { cleared.comeback = nil }
        if !keepsHolds {
            cleared.heldLongs = [:]
            cleared.cappedLongs = [:]
            cleared.fatigueWeeks = [:]
            cleared.skippedLongs = Dictionary(uniqueKeysWithValues: plan.skippedLongs.keys.map { ($0, $0) })
        }
        return finish(
            cleared, weeks: freshWeeks, workouts: merged, paces: fresh.paces, processed: plan.processedActivityIds, trigger: trigger,
            now: now, summary: summary, changes: changes
        )
    }

    private static func isPlanEdit(_ trigger: TrainerTrigger) -> Bool {
        if case .edited = trigger { return true }
        return false
    }

    static func firstPlannedDay(_ plan: TrainerPlan, today: Day) -> Day {
        max(today, plan.startsOn ?? plan.workouts.map(\.day).min() ?? today)
    }

    static func protectingEdited(
        existing: [TrainerWorkout], generated: [TrainerWorkout], history: TrainerHistory, keepDone: Bool, notify: ((Day) -> Bool)?
    ) -> (workouts: [TrainerWorkout], notices: [TrainerChange]) {
        var notices: [TrainerChange] = []
        let workouts = generated.map { item -> TrainerWorkout in
            guard let current = existing.first(where: { $0.day == item.day }) else { return item }
            if keepDone && history.runs.contains(where: { $0.day == item.day }) { return current }
            guard current.edited else { return item }
            if let notify, notify(item.day), !sameContent(current, item) {
                notices.append(TrainerChange(
                    kind: .unchanged, day: item.day, title: T.editedKeptTitle, reason: T.editedKept
                ))
            }
            return current
        }
        return (workouts, notices)
    }

    private static func adjustSkeleton(
        _ plan: TrainerPlan, history: TrainerHistory, today: Day, now: Date, trigger: TrainerTrigger, recounted: Day? = nil,
        endsByHand: Bool = false
    ) -> TrainerPlan {
        if case .weekRevisited(let index) = trigger, recounted == nil, let reopened = reopeningLong(plan, week: index, history: history) {
            return adjustSkeleton(reopened.plan, history: history, today: today, now: now, trigger: trigger, recounted: reopened.day)
        }
        if case .weekEnded(let index) = trigger, let renewed = renewingCycle(plan, closing: index, history: history, today: today) {
            return adjustSkeleton(renewed, history: history, today: today, now: now, trigger: .weekEnded(0), endsByHand: endsByHand)
        }
        let original = plan
        let actualDay = today
        let today = firstPlannedDay(plan, today: today)
        let plan = comebackPlan(plan, trigger: trigger, history: history, today: today)
        let comebackChanged = plan.comeback != original.comeback
        let paces = resolvedPaces(history: history, today: today, target: plan.target, overrides: plan.paceOverrides)
        let currentIndex = plan.weeks.first { $0.start == actualDay.isoWeekStart }?.index
            ?? plan.weeks.first { $0.start == today.isoWeekStart }?.index ?? plan.weeks.last?.index ?? 0
        var found = TrainerFindings()
        var rebuildFrom = currentIndex + 1
        var processed = plan.processedActivityIds
        var request: TrainerRequest?
        var longScope: [TrainerWorkout] = []
        var decision: TrainerSignalDecision?
        var closedWeek: TrainerWeek?
        switch trigger {
        case .weekEnded(let index):
            guard let week = plan.weeks.first(where: { $0.index == index }) else { return plan }
            closedWeek = week
            let days = (0..<C.daysPerWeek).map { week.start.adding(days: $0) }
            found = findings(
                workouts: plan.workouts.filter { days.contains($0.day) }, week: week, plan: plan, history: history, today: today, endsByHand: endsByHand
            )
            rebuildFrom = max(index + 1, plan.weeks.first { $0.start == today.isoWeekStart }?.index ?? index + 1)
            if rebuildFrom == index + 1 {
                found.signals = signals(plan: plan, history: history, week: week)
                decision = signalDecision(plan: plan, closed: week, signals: found.signals)
                if let offset = plan.comeback?.offset(of: week.start.adding(days: C.daysPerWeek)), decision != nil { decision = offset == 0 ? nil : .calm }
            }
            longScope = plan.workouts.filter { days.contains($0.day) }
            processed += history.runs.filter { days.contains($0.day) }.map(\.activityId)
        case .weekRevisited(let index):
            guard let week = plan.weeks.first(where: { $0.index == index }) else { return plan }
            closedWeek = week
            let days = (0..<C.daysPerWeek).map { week.start.adding(days: $0) }
            found = findings(workouts: plan.workouts.filter { days.contains($0.day) }, week: week, plan: plan, history: history, today: today)
            longScope = plan.workouts.filter { days.contains($0.day) }
            rebuildFrom = max(index + 1, currentIndex)
            processed += history.runs.filter { days.contains($0.day) && !processed.contains($0.activityId) }.map(\.activityId)
        case .request(let value):
            request = value
            found.fatigue = value.category == .fatigue
        case .strengthChanged, .longModeChanged:
            break
        case .lightWeek(let day):
            rebuildFrom = plan.weeks.first { $0.start == day }?.index ?? rebuildFrom
        case .created, .edited, .readiness, .workout:
            return plan
        }

        rebuildFrom = max(rebuildFrom, 1)

        let closing = plan.longMode == .blocks
            ? closeLongBlocks(plan: plan, workouts: longScope, history: history) : closeLongFinish(plan: plan, workouts: longScope, history: history)
        let longHeld = found.longFailed || found.longPaused || found.longFaded || found.longSkipped
        if case .weekRevisited = trigger, recounted == nil, !comebackChanged, !longHeld, found.skipResolved == nil, found.misses.isEmpty, closing.sentences.isEmpty {
            var marked = plan
            marked.processedActivityIds = processed
            return marked
        }
        var working = plan
        working.apply(closing.long)
        if let day = found.skipResolved { working.skippedLongs[day] = nil }
        var longDetail = working.longPlan
        if let closedWeek { longDetail.pendingFrom = max(longDetail.pendingFrom ?? closedWeek.start, closedWeek.start.adding(days: C.daysPerWeek)) }
        if longDetail.mode == .blocks { longDetail.evidence = longEvidence(history: history, plan: plan, today: today) }

        var adjustment = TrainerSkeletonAdjustment()
        let longConfirmed = closedWeek.flatMap { longHeld && !found.longSkipped ? longConfirmation(week: $0, plan: plan, history: history) : nil }
        let longIsolated = longHeld && !found.longSkipped && longConfirmed == nil
        var isolatedLongCap: Double?
        if longHeld {
            let lighter = closedWeek.map(isLighter) ?? false
            if lighter { found.longReduced = false }
            let planned = lighter ? closedWeek.flatMap { normalLong(before: $0, plan: plan) } : found.longPlanned ?? 0
            adjustment.holdProgression = !longIsolated
            if longIsolated {
                isolatedLongCap = planned
            } else {
                adjustment.longCap = planned.map { found.longReduced ? $0 - C.longReduceMeters : $0 }
            }
        }
        let firstLongCap = adjustment.longCap ?? isolatedLongCap
        let nextStart = plan.weeks.first { $0.index == rebuildFrom }?.start
        switch decision {
        case .early(let kind):
            if let nextStart { working.earlyLightWeeks[nextStart] = kind }
        case .calm:
            if let nextStart, !working.calmWeeks.contains(nextStart) { working.calmWeeks.append(nextStart) }
        case nil:
            break
        }

        let archived = plan.cycle == nil ? plan.weeks.filter { $0.index <= 0 } : []
        let kept = plan.weeks.filter { $0.index < rebuildFrom && (plan.cycle != nil || $0.index > 0) }
        let volumes = chosenVolumes(plan, history: history, today: today)
        let context = skeletonContext(
            target: plan.target, datedWeeks: plan.target.date == nil ? nil : plan.weekCount,
            openTotal: extendsOpenPlan(trigger) ? max(plan.weekCount, rebuildFrom + C.openHorizonWeeks - 1) : plan.weekCount,
            peakVolume: volumes.peak, paces: paces, lightWeeks: plan.lightWeeks, earlyLightWeeks: working.earlyLightWeeks,
            calmWeeks: working.calmWeeks, outAndBack: plan.outAndBack, hills: plan.hills, structure: plan.structure, firstDay: plan.startsOn,
            earlierMeters: plan.weeks.first { $0.index == rebuildFrom }?.earlierMeters ?? 0
        )
        let firstStart = plan.weeks.first { $0.index == rebuildFrom }?.start ?? kept.last?.start.adding(days: C.daysPerWeek) ?? today.isoWeekStart
        working.fatigueWeeks = working.fatigueWeeks.filter { $0.key >= today.isoWeekStart }
        if found.fatigue { working.fatigueWeeks[firstStart] = C.fatigueScale }
        adjustment.fatigueWeeks = working.fatigueWeeks.filter { $0.key >= firstStart }
        let skipCaps = skippedCaps(working)
        adjustment.heldLongs = working.heldLongs.merging(skipCaps) { min($0, $1) }.filter { $0.key >= firstStart }
        func skeletonAfter(comeback: TrainerComeback?) -> [TrainerWeek] {
            skeletonWeeks(
                cycle: plan.cycle, context: context, kept: kept, firstIndex: rebuildFrom, firstStart: firstStart, startMeters: volumes.start,
                runs: runCount(plan.structure), adjustment: adjustment, comeback: comeback
            ) { kept in
                derivedState(from: kept) ?? initialState(history: history, today: today, longCap: context.longCap(at: volumes.start), volume: volumes.start)
            }
        }
        let limitedWeeks = skeletonAfter(comeback: working.comeback)
        if let comeback = working.comeback, isWeekClosing(trigger), firstStart >= comeback.end,
           comebackIsOver(comeback, limited: limitedWeeks, full: skeletonAfter(comeback: nil), history: history, next: firstStart) {
            working.comeback = nil
        }
        let sized = sizedWeeks(limitedWeeks, paces: paces)
        var waved = Array(wavedLongs(
            kept + sized, from: rebuildFrom, structure: plan.structure, target: plan.target, paces: paces, mode: working.longMode
        ).dropFirst(kept.count))
        if let cap = firstLongCap, !waved.isEmpty { waved[0].longMeters = min(waved[0].longMeters, cap) }
        var rebuilt = evenLongs(longestLongs(waved, structure: plan.structure, target: plan.target, history: history, today: today, paces: paces, kept: kept), paces: paces, firstCap: firstLongCap)
        let closesTheWeekBefore = closedWeek.map { $0.index + 1 == rebuildFrom } ?? false
        working.cappedLongs = working.cappedLongs.filter { $0.key >= today.isoWeekStart && (!closesTheWeekBefore || $0.key < firstStart) }
        if let cap = isolatedLongCap, let first = rebuilt.first { working.cappedLongs[first.start] = min(working.cappedLongs[first.start] ?? cap, cap) }
        let untouchedHolds = working.heldLongs.filter { $0.key < firstStart && $0.key > today.isoWeekStart }
        var ownHolds = adjustment
        ownHolds.heldLongs = working.heldLongs.filter { $0.key >= firstStart }
        ownHolds.holdProgression = adjustment.holdProgression && !found.longSkipped
        working.heldLongs = untouchedHolds.merging(heldLong(in: rebuilt, firstStart: firstStart, adjustment: ownHolds)) { min($0, $1) }
        if found.longSkipped, let day = found.longDay {
            var skipOnly = TrainerSkeletonAdjustment()
            skipOnly.holdProgression = true
            skipOnly.longCap = adjustment.longCap
            working.skippedLongs[day] = heldLong(in: rebuilt, firstStart: firstStart, adjustment: skipOnly).keys.first ?? firstStart
        }
        let oldestSkip = today.isoWeekStart.adding(days: -C.revisitWeeksBack * C.daysPerWeek)
        working.skippedLongs = working.skippedLongs.filter { $0.key >= oldestSkip }
        let caps = working.heldLongs.merging(skippedCaps(working), uniquingKeysWith: { min($0, $1) }).merging(working.cappedLongs) { min($0, $1) }
        for (start, cap) in caps {
            if let at = rebuilt.firstIndex(where: { $0.start == start }) { rebuilt[at].longMeters = min(rebuilt[at].longMeters, cap) }
        }
        let pendingLongs = kept.filter { !givesUpLong(plan, week: $0.start, endsByHand: endsByHand && $0.start == closedWeek?.start) }
        rebuilt = cappingComebackLongs(rebuilt, comeback: working.comeback, kept: pendingLongs, history: history, today: today)
        let skeleton = labeledVo2(kept + rebuilt, from: rebuildFrom)

        let active = activeRequests(of: plan, today: today)
        let requested = request.map { shapesDetail($0.category) ? [$0] : [] } ?? []
        let requests = active + requested
        let windowStart = requested.isEmpty ? today : actualDay
        let beforeStart = plan.workouts.filter { $0.day >= windowStart && $0.day < today }
        let past = plan.workouts.filter { $0.day <= today }
        let closedStarts = Set(plan.weeks.filter { $0.index <= 0 && $0.closedNumber != nil }.map(\.start))
        let archivedStarts = Set(archived.map(\.start))
        let archivedWindow = plan.workouts.filter { $0.day >= today && archivedStarts.contains($0.day.isoWeekStart) }
        let detailed = archivedWindow + detailWorkouts(
            weeks: skeleton, structure: plan.structure, paces: paces, history: history, target: plan.target,
            today: today, past: past, requests: beforeStart.isEmpty ? requests : active, peakVolume: volumes.peak, long: longDetail, plan: plan
        )
        let shaped = beforeStart.isEmpty ? detailed : applying(requested, to: beforeStart + detailed, paces: paces, today: actualDay)
        let generatedWindow = shaped.map { generated in
            let done = history.runs.contains { $0.day == generated.day } || request == nil && closedStarts.contains(generated.day.isoWeekStart)
            return done ? plan.workouts.first { $0.day == generated.day } ?? generated : generated
        }
        let protected = protectingEdited(
            existing: plan.workouts, generated: generatedWindow, history: history, keepDone: false, notify: keepNotice(for: request)
        )
        let generatedWeeks = withPlannedMeters(
            skeleton, workouts: plan.workouts.filter { $0.day < windowStart } + protected.workouts, structure: plan.structure,
            target: plan.target, history: history, today: windowStart, paces: paces
        )
        let returns = comebackChanged || plan.comeback?.offset(of: firstStart) != nil
        let frozen = returns
            ? (weeks: generatedWeeks, workouts: protected.workouts)
            : freezingDistant(weeks: generatedWeeks, workouts: protected.workouts, plan: plan, today: today, trigger: trigger)
        let window = frozen.workouts
        let weeks = archived + frozen.weeks
        let merged = plan.workouts.filter { $0.day < windowStart } + window

        var reasons = TrainerChangeReasons()
        reasons.requests = requests.map { $0.from...end(of: $0).adding(days: C.returnSearchDays) }
        var sentences: [String] = []
        if found.longSkipped, let day = found.longDay {
            reasons.long = T.longSkipped(day: day, delays: plan.cycle == nil)
            sentences.append(reasons.long ?? "")
        } else if found.longFailed || found.longPaused, let day = found.longDay {
            let next = rebuilt.first?.longMeters
            reasons.long = T.longFailure(found, day: day, next: next, confirmation: longIsolated ? nil : longConfirmed ?? .repeated, delays: plan.cycle == nil)
            sentences.append(reasons.long ?? "")
        }
        for kind in [TrainerDayKind.threshold, .vo2max] {
            if let raise = qualityRaise(kind, past: past, history: history, today: today, plan: plan) {
                reasons.quality[kind] = T.qualityRaised(raise)
            }
            if let miss = missedQuality(kind, past: past, history: history, today: today, plan: plan) {
                let text = T.qualityMiss(miss, confirmation: qualityConfirmation(miss, past: past, history: history, today: today, plan: plan))
                reasons.quality[kind] = text
                guard found.misses.contains(miss) else { continue }
                sentences.append(text)
            }
        }
        if trigger == .strengthChanged { sentences.append(T.strengthSummary) }
        sentences += closing.sentences
        if let recounted, !longHeld {
            let text = T.longRecounted(recounted)
            if sentences.isEmpty { sentences.append(text) }
            reasons.long = reasons.long ?? text
        }
        if !closing.changes.isEmpty || (found.longFaded && reasons.long == nil) { reasons.long = closing.sentences.last }
        var longModeChange: TrainerChange?
        if trigger == .longModeChanged {
            let meters = currentLongMeters(weeks, today: today)
            let stage = working.longStage
            let blocks = longBlocks(stage: stage, meters: meters)
            let text = T.longModeChanged(to: working.longMode, stage: stage, blocks: blocks, rest: longRest(stage: stage))
            let previous: TrainerLongMode = working.longMode == .blocks ? .continuous : .blocks
            longModeChange = TrainerChange(
                kind: .changed, title: T.longModeTitle,
                before: T.longModeSummary(previous, stage: stage, blocks: blocks, rest: longRest(stage: stage)),
                after: T.longModeSummary(working.longMode, stage: stage, blocks: blocks, rest: longRest(stage: stage)),
                reason: text
            )
            reasons.long = text
            sentences.append(text)
        }
        if case .lightWeek(let day) = trigger, let marked = weeks.first(where: { $0.start == day }) {
            let flipped = zip(plan.weeks, weeks).filter { $0.0.isRecovery != $0.1.isRecovery && $0.1.start != day && $0.1.index >= rebuildFrom }
            let text = plan.lightWeeks.contains(day)
                ? T.lightWeekMarked(day, meters: marked.targetMeters, displaced: flipped.filter { !$0.1.isRecovery }.map { $0.0.start })
                : T.lightWeekCleared(day, meters: marked.targetMeters, added: flipped.filter { $0.1.isRecovery }.map { $0.1.start })
            reasons.volume = text
            sentences.append(text)
        }
        if found.fatigue {
            reasons.volume = T.fatigueSummary
            sentences.append(T.fatigueSummary)
        }
        if let decision {
            let text = T.signalWeek(found.signals, early: decision != .calm)
            reasons.volume = text
            sentences.insert(text, at: 0)
        }
        if let request, shapesDetail(request.category) || request.category == .fatigue {
            sentences = [T.requestSummary(request, until: end(of: request))]
        }
        if case .weekEnded(0) = trigger, closedWeek?.closedNumber != nil, let record = plan.cycleRecords.last, plan.cycleNumber == record.number + 1 {
            sentences.insert(record.reason, at: 0)
        }
        if closedWeek != nil, let text = comebackSentence(old: original.comeback, new: plan.comeback, weeks: weeks, next: firstStart) {
            if comebackChanged {
                sentences.insert(text, at: 0)
                reasons.override = text
            } else if sentences.isEmpty {
                sentences.append(text)
            }
        }
        if sentences.isEmpty {
            sentences = [weekEndedText(closedWeek) ?? T.skeletonFallback]
        }
        let summary = sentences.prefix(2).joined(separator: " ")

        let oldWindow = plan.workouts.filter { $0.day >= windowStart }
        var changes = groupingDistant(workoutChanges(old: oldWindow, new: window, reasons: reasons), today: today, weeks: weeks)
        let held = adjustment.holdProgression || found.fatigue || decision != nil
        if let change = skeletonChange(old: plan.weeks, new: weeks, reasons: reasons, held: held) { changes.insert(change, at: 0) }
        changes += closing.changes
        changes += protected.notices
        if let longModeChange { changes.insert(longModeChange, at: 0) }
        changes += newWeekChanges(oldEnd: oldWindow.map(\.day).max(), new: window, weeks: weeks)
        if changes.isEmpty {
            changes = [TrainerChange(kind: .unchanged, title: T.unchangedTitle, reason: sentences.joined(separator: " "))]
        }
        var result = finish(
            working, weeks: weeks, workouts: merged, paces: paces, processed: processed,
            trigger: trigger, now: now, summary: summary, changes: changes
        )
        if case .weekEnded = trigger, let last = result.versions.indices.last, let closedWeek {
            let days = Set((0..<C.daysPerWeek).map { closedWeek.start.adding(days: $0) })
            result.versions[last].closing = TrainerClosingState(original, runs: history.runs.filter { days.contains($0.day) }.map(\.activityId))
            if endsByHand { result.versions[last].closing?.endedByHand = true }
        }
        return result
    }

    private static func comebackPlan(_ plan: TrainerPlan, trigger: TrainerTrigger, history: TrainerHistory, today: Day) -> TrainerPlan {
        let closed: Int
        switch trigger {
        case .weekEnded(let index), .weekRevisited(let index): closed = index
        default: return plan
        }
        guard let week = plan.weeks.first(where: { $0.index == closed }) else { return plan }
        let next = max(week.start.adding(days: C.daysPerWeek), today.isoWeekStart)
        return updatingComeback(plan, history: history, next: next, today: today)
    }

    private static func freezingDistant(
        weeks: [TrainerWeek], workouts: [TrainerWorkout], plan: TrainerPlan, today: Day, trigger: TrainerTrigger
    ) -> (weeks: [TrainerWeek], workouts: [TrainerWorkout]) {
        guard isWeekClosing(trigger),
              let cut = weeks.first(where: { $0.start >= today.adding(days: C.detailDays) })?.start else { return (weeks, workouts) }
        let frozen = plan.weeks.filter { $0.start >= cut }
        let frozenEnd = frozen.last.map { $0.start.adding(days: C.daysPerWeek) } ?? cut
        let near = weeks.filter { $0.start < cut }
        let added = weeks.filter { $0.start >= frozenEnd }
        let kept = workouts.filter { $0.day < cut } + plan.workouts.filter { $0.day >= cut && $0.day < frozenEnd }
            + workouts.filter { $0.day >= frozenEnd }
        return (near + frozen + added, kept)
    }

    private static func skippedCaps(_ plan: TrainerPlan) -> [Day: Double] {
        var caps: [Day: Double] = [:]
        for (day, week) in plan.skippedLongs where week != day {
            guard let long = plan.workouts.first(where: { $0.day.isoWeekStart == day.isoWeekStart && $0.kind == .long }) else { continue }
            let skipped = plan.weeks.first { $0.start == day.isoWeekStart }
            guard let cap = skipped.map(isLighter) == true ? skipped.flatMap({ normalLong(before: $0, plan: plan) }) : long.totalMeters else { continue }
            caps[week] = min(caps[week] ?? cap, cap)
        }
        return caps
    }

    private static func isLighter(_ week: TrainerWeek) -> Bool { week.isRecovery || week.calm }

    private static func normalLong(before week: TrainerWeek, plan: TrainerPlan) -> Double? {
        guard let normal = plan.weeks.filter({ $0.start < week.start && !isLighter($0) && $0.phase != .taper }).max(by: { $0.start < $1.start })
        else { return nil }
        return plan.workouts.first { $0.kind == .long && $0.day.isoWeekStart == normal.start }?.totalMeters ?? normal.longMeters
    }

    private static func heldLong(in weeks: [TrainerWeek], firstStart: Day, adjustment: TrainerSkeletonAdjustment) -> [Day: Double] {
        let caps = adjustment.heldLongs.values + (adjustment.holdProgression ? [adjustment.longCap].compactMap { $0 } : [])
        let from = adjustment.holdProgression ? firstStart : adjustment.heldLongs.keys.min()
        guard let from, let cap = caps.min(),
              let target = weeks.first(where: { $0.start >= from && !$0.isRecovery && $0.phase != .taper }),
              target.phase != .general else { return [:] }
        return [target.start: cap]
    }

    private static func isWeekClosing(_ trigger: TrainerTrigger) -> Bool {
        switch trigger {
        case .weekEnded, .weekRevisited: true
        default: false
        }
    }

    private static func extendsOpenPlan(_ trigger: TrainerTrigger) -> Bool {
        if case .weekRevisited = trigger { return false }
        return true
    }

    private static func keepNotice(for request: TrainerRequest?) -> ((Day) -> Bool)? {
        guard let request, request.category == .fatigue || shapesDetail(request.category) else { return nil }
        return { day in
            day >= request.from && (!shapesDetail(request.category) || day <= end(of: request))
        }
    }

    private static func weekEndedText(_ week: TrainerWeek?) -> String? {
        week.map { week in week.number.map(T.weekClosed) ?? (week.easyOnly ? T.easyWeekClosed : T.leadWeekClosed) }
    }

    static func finish(
        _ plan: TrainerPlan, weeks: [TrainerWeek], workouts: [TrainerWorkout], paces: TrainerPaces, processed: [Int64],
        trigger: TrainerTrigger, now: Date, summary: String, changes: [TrainerChange]
    ) -> TrainerPlan {
        var result = plan
        result.weekOriginals = weekOriginals(plan, after: workouts, trigger: trigger)
        result.weeks = weeks
        result.workouts = workouts
        result.paces = paces
        result.processedActivityIds = processed
        result.versions.append(TrainerVersion(
            number: (plan.versions.last?.number ?? 0) + 1, createdAt: now, trigger: trigger, summary: summary, changes: changes
        ))
        return result
    }
}
