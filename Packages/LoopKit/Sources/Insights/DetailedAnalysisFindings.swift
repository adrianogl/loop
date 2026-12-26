import FITReader
import Foundation
import Metrics
import LoopCore
import WorkoutAnalysis

private typealias C = DetailedAnalysisConstants
private typealias K = DetailedEvidenceKey
private typealias T = DetailedAnalysisText

struct StartGroups: Equatable {
    var fastFaded = 0
    var fastTotal = 0
    var slowFaded = 0
    var slowTotal = 0
    var threshold = 0.0

    var fastRate: Double { fastTotal > 0 ? Double(fastFaded) / Double(fastTotal) : 0 }
    var slowRate: Double { slowTotal > 0 ? Double(slowFaded) / Double(slowTotal) : 0 }
}

func detailedFindings(_ context: DetailedContext) -> [DetailedFinding] {
    let ordered: [DetailedFinding?] = [
        completionFinding(context), rhythmFinding(context), driftFinding(context), readinessFinding(context), weekLoadFinding(context),
        startPaceFinding(context), heartRateAtPaceFinding(context), pausesFinding(context), repetitionsFinding(context), goalFinding(context),
    ]
    return Array(ordered.compactMap { $0 }.prefix(C.maxFindings))
}

func startGroups(_ context: DetailedContext) -> StartGroups? {
    guard context.kind == .long, let start = context.current.startPace else { return nil }
    var groups = StartGroups(threshold: start + C.startMargin)
    for run in context.similar {
        guard let runStart = run.startPace else { continue }
        let faded = run.fadeKm.map { $0 < C.earlyFadeKm } ?? false
        if runStart < groups.threshold {
            groups.fastTotal += 1
            if faded { groups.fastFaded += 1 }
        } else {
            groups.slowTotal += 1
            if faded { groups.slowFaded += 1 }
        }
    }
    return groups.fastTotal > 0 && groups.slowTotal > 0 ? groups : nil
}

func readinessGroups(_ context: DetailedContext) -> (low: [Double], high: [Double], today: Int)? {
    guard let today = context.readiness[context.current.day.iso] else { return nil }
    var low: [Double] = []
    var high: [Double] = []
    for (run, percent) in zip(context.similar, context.similarPercents) {
        guard let percent, let score = context.readiness[run.day.iso] else { continue }
        if score < C.lowReadiness { low.append(percent) } else { high.append(percent) }
    }
    return low.isEmpty || high.isEmpty ? nil : (low, high, today)
}

func weekLoad(_ context: DetailedContext) -> DetailedWeekLoad? {
    let today = context.current.day
    let recentStart = today.adding(days: -C.recentDays)
    let baselineStart = recentStart.adding(days: -C.baselineWeeks * C.recentDays)
    var last = 0.0
    var baseline = 0.0
    var hadIntervals = false
    var activityIds: [Int64] = []
    for record in context.runs {
        let day = PreparedRun.day(of: record)
        let kilometers = (record.distance ?? 0) / C.metersPerKilometer
        if day >= recentStart && day < today {
            last += kilometers
            activityIds.append(record.activityId)
            if classifyRun(record, longGoalKm: context.longGoalKm, raceGoalKms: context.raceGoalKms) == .intervals { hadIntervals = true }
        } else if day >= baselineStart && day < recentStart {
            baseline += kilometers
            activityIds.append(record.activityId)
        }
    }
    let averageKm = baseline / Double(C.baselineWeeks)
    guard last > 0, averageKm > 0 else { return nil }
    return DetailedWeekLoad(
        lastKilometers: last, averageKilometers: averageKm, percent: (last / averageKm - 1) * 100, hadIntervals: hadIntervals,
        days: C.recentDays, averageWeeks: C.baselineWeeks, activityIds: activityIds
    )
}

private func bars(_ rows: [(label: String, value: String, amount: Double, isCurrent: Bool)], full: Double? = nil) -> [DetailedBar] {
    let top = full ?? rows.map(\.amount).max() ?? 0
    return rows.map { DetailedBar(label: $0.label, value: $0.value, share: top > 0 ? min(max($0.amount / top, 0), 1) : 0, isCurrent: $0.isCurrent) }
}

private func kilometersText(_ value: Double) -> String {
    String(format: T.kilometersFormat, DetailedFormat.kilometers(value))
}

private func completionFinding(_ context: DetailedContext) -> DetailedFinding? {
    guard let planned = context.current.plannedMeters, let percent = context.currentPercent, percent < C.completeRatio else { return nil }
    let doneKm = context.current.meters / C.metersPerKilometer
    let plannedKm = planned / C.metersPerKilometer
    var evidence = [
        DetailedEvidence(key: K.percent, value: percent), DetailedEvidence(key: K.doneKm, value: doneKm), DetailedEvidence(key: K.plannedKm, value: plannedKm),
    ]
    let mean = average(context.knownSimilarPercents)
    if let mean { evidence.append(DetailedEvidence(key: K.average, value: mean)) }
    return DetailedFinding(
        kind: .completion, tone: percent >= C.acceptableRatio ? .info : .fix, title: String(format: T.completionTitle, DetailedFormat.whole(percent)),
        text: mean.map { String(format: T.completionAverage, DetailedFormat.whole($0)) } ?? "",
        bars: bars([(T.completionDone, kilometersText(doneKm), doneKm, true), (T.completionPlanned, kilometersText(plannedKm), plannedKm, false)]),
        evidence: evidence
    )
}

private func kmLabel(_ first: Int, _ last: Int) -> String {
    first == last ? String(format: T.kmSingle, first) : String(format: T.kmRange, first, last)
}

private func rhythmFinding(_ context: DetailedContext) -> DetailedFinding? {
    guard C.fadeKinds.contains(context.kind), context.current.work == nil else { return nil }
    let splits = context.current.splits
    if let km = context.current.fadeKm { return fadeFinding(context, km: km) }
    guard splits.count >= C.rhythmMinimumKm else { return nil }
    let half = splits.count / 2
    guard let first = average(splits.prefix(half).map(\.paceSeconds))?.rounded(),
          let second = average(splits.dropFirst(half).map(\.paceSeconds))?.rounded() else { return nil }
    let held = Int(second - first) <= C.rhythmStep
    var sentences: [String] = []
    if let drift = context.current.drift, DetailedFormat.whole(drift) < 1, held { sentences.append(T.rhythmDriftNone) }
    var evidence = [DetailedEvidence(key: K.baselinePace, value: first), DetailedEvidence(key: K.secondHalfPace, value: second)]
    if !context.similar.isEmpty {
        let noun = DetailedKindNoun.of(context.kind)
        let fell = context.similar.filter { $0.fadeKm != nil }.count
        evidence += [DetailedEvidence(key: K.fellRuns, value: Double(fell)), DetailedEvidence(key: K.similarRuns, value: Double(context.similar.count))]
        sentences.append(String(
            format: T.rhythmSimilar, noun.form("Nos", "Nas"), noun.form("os", "as"), noun.plural, fell, context.similar.count, fell == 1 ? T.fell : T.fellPlural
        ))
    }
    return DetailedFinding(
        kind: .fadeKm, tone: held ? .good : .info, title: held ? T.rhythmTitle : T.rhythmSlowTitle, text: sentences.joined(separator: " "),
        bars: bars([
            (kmLabel(1, half), DetailedFormat.pace(first), first, false), (kmLabel(half + 1, splits.count), DetailedFormat.pace(second), second, true),
        ]),
        evidence: evidence
    )
}

private func fadeFinding(_ context: DetailedContext, km: Int) -> DetailedFinding? {
    let splits = context.current.splits
    let paces = splits.map(\.levelPace)
    guard let baseline = median(Array(paces[0..<(km - 1)])), let before = average(splits.prefix(km - 1).map(\.paceSeconds)),
          let after = average(splits.dropFirst(km - 1).map(\.paceSeconds)) else { return nil }
    let slowdown = paces[km - 1] - baseline
    let leveled = splits.contains { $0.levelPace != $0.paceSeconds }
    var text = String(format: leveled ? T.fadeLevelText : T.fadeText, DetailedFormat.whole(slowdown))
    var evidence = [
        DetailedEvidence(key: K.fadeKm, value: Double(km)), DetailedEvidence(key: K.baselinePace, value: baseline), DetailedEvidence(key: K.slowdown, value: slowdown),
    ]
    if let similar = median(context.similar.compactMap { $0.fadeKm.map(Double.init) }) {
        text += String(format: T.fadeSimilar, DetailedFormat.whole(similar))
        evidence.append(DetailedEvidence(key: K.similarFadeKm, value: similar))
    }
    return DetailedFinding(
        kind: .fadeKm, tone: .fix, title: String(format: T.fadeTitle, km), text: text,
        bars: bars([
            (kmLabel(1, km - 1), DetailedFormat.pace(before), before, false), (kmLabel(km, splits.count), DetailedFormat.pace(after), after, true),
        ]),
        evidence: evidence
    )
}

private func driftFinding(_ context: DetailedContext) -> DetailedFinding? {
    guard C.driftKinds.contains(context.kind), let drift = context.current.drift else { return nil }
    let mean = average(context.similar.compactMap(\.drift))
    var evidence = [DetailedEvidence(key: K.drift, value: drift)]
    if let mean { evidence.append(DetailedEvidence(key: K.driftAverage, value: mean)) }
    guard DetailedFormat.whole(drift) >= 1 else {
        guard context.current.splits.count < C.rhythmMinimumKm || context.current.fadeKm != nil else { return nil }
        return DetailedFinding(kind: .hrDrift, tone: .good, title: T.driftNoneTitle, text: T.driftNoneText, evidence: evidence)
    }
    let rows = mean.map { mean in
        bars([
            (T.driftCurrent, String(format: T.percentFormat, DetailedFormat.whole(drift)), drift, true),
            (T.driftAverage, String(format: T.percentFormat, DetailedFormat.whole(mean)), mean, false),
        ])
    }
    return DetailedFinding(
        kind: .hrDrift, tone: drift >= C.driftFixPercent ? .fix : .info, title: String(format: T.driftTitle, DetailedFormat.whole(drift)),
        text: String(format: T.driftText, C.driftNormalPercent), bars: rows ?? [], evidence: evidence
    )
}

private func startPaceFinding(_ context: DetailedContext) -> DetailedFinding? {
    guard let start = context.current.startPace, let groups = startGroups(context) else { return nil }
    let noun = DetailedKindNoun.of(context.kind)
    let weighs = groups.fastRate > groups.slowRate
    let fadedEarly = context.current.fadeKm.map { $0 < C.earlyFadeKm } ?? false
    let threshold = DetailedFormat.pace(groups.threshold)
    func fell(_ count: Int) -> String {
        count == 0 ? T.none : "\(count) " + (count == 1 ? T.fell : T.fellPlural)
    }
    let fast = groups.fastTotal == 1
        ? String(format: T.startFastOne, noun.form("O", "A"), noun.singular, threshold, groups.fastFaded == 1 ? T.didFall : T.didNotFall, C.earlyFadeKm)
        : String(
            format: T.startFast, noun.form("Dos", "Das"), groups.fastTotal, noun.plural, "começaram", threshold,
            groups.fastFaded == 0 ? T.none + " " + T.didFall : fell(groups.fastFaded), C.earlyFadeKm
        )
    let slow = groups.slowTotal == 1
        ? String(format: T.startSlowOne, groups.slowFaded == 1 ? T.didFall : T.didNotFall)
        : String(format: T.startSlow, groups.slowTotal, groups.slowFaded == 0 ? T.none + " " + T.didFall : fell(groups.slowFaded))
    return DetailedFinding(
        kind: .startPace, tone: weighs && fadedEarly ? .fix : .info,
        title: weighs ? (fadedEarly ? T.startFastTitle : (context.current.fadeKm == nil ? T.startHeldTitle : String(format: T.startHeldUntilTitle, C.earlyFadeKm))) : String(format: T.startTitle, C.startKm),
        text: String(format: T.startText, C.startKm, DetailedFormat.pace(start)) + fast + slow,
        evidence: [
            DetailedEvidence(key: K.startPace, value: start),
            DetailedEvidence(key: K.fastFaded, value: Double(groups.fastFaded)),
            DetailedEvidence(key: K.fastTotal, value: Double(groups.fastTotal)),
            DetailedEvidence(key: K.slowFaded, value: Double(groups.slowFaded)),
            DetailedEvidence(key: K.slowTotal, value: Double(groups.slowTotal)),
        ]
    )
}

private func readinessFinding(_ context: DetailedContext) -> DetailedFinding? {
    guard let groups = readinessGroups(context), let low = average(groups.low), let high = average(groups.high) else { return nil }
    let gap = DetailedFormat.whole(low) - DetailedFormat.whole(high)
    let isLow = groups.today < C.lowReadiness
    let title = gap < -C.readinessStep ? T.readinessLowTitle : gap > C.readinessStep ? T.readinessHighTitle : T.readinessSameTitle
    var text = String(format: T.readinessText, groups.today)
    if groups.low.count == 1 {
        text += String(format: T.readinessFewOne, C.lowReadiness)
    } else if groups.low.count <= C.fewReadinessRuns {
        text += String(format: T.readinessFew, groups.low.count, C.lowReadiness)
    }
    return DetailedFinding(
        kind: .readiness, tone: isLow && gap < -C.readinessStep ? .fix : .info, title: title, text: text,
        bars: bars([
            (String(format: T.readinessBelow, C.lowReadiness), String(format: T.percentFormat, DetailedFormat.whole(low)), low, isLow),
            (String(format: T.readinessAbove, C.lowReadiness), String(format: T.percentFormat, DetailedFormat.whole(high)), high, !isLow),
        ], full: C.completionCap),
        evidence: [
            DetailedEvidence(key: K.lowMean, value: low),
            DetailedEvidence(key: K.highMean, value: high),
            DetailedEvidence(key: K.lowCount, value: Double(groups.low.count)),
            DetailedEvidence(key: K.highCount, value: Double(groups.high.count)),
            DetailedEvidence(key: K.readiness, value: Double(groups.today)),
        ]
    )
}

private func weekLoadFinding(_ context: DetailedContext) -> DetailedFinding? {
    guard let load = weekLoad(context) else { return nil }
    let percent = load.percent.rounded()
    let title = switch load.level {
    case .heavy: T.weekHeavyTitle
    case .warm: T.weekWarmTitle
    case .slightlyWarm: T.weekWarmLightTitle
    case .even: T.weekEvenTitle
    case .slightlyCool: T.weekCoolLightTitle
    case .cool: T.weekCoolTitle
    }
    let versus = percent == 0 ? T.weekEqual : String(format: percent > 0 ? T.weekAbove : T.weekBelow, Int(abs(percent)))
    return DetailedFinding(
        kind: .weekLoad, tone: load.percent >= C.heavyWeekPercent ? .fix : .info, title: title,
        text: versus + (load.hadIntervals ? T.weekIntervals : "") + ".",
        bars: bars([
            (String(format: T.weekLast, C.recentDays), kilometersText(load.lastKilometers), load.lastKilometers, true),
            (String(format: T.weekAverage, C.baselineWeeks), kilometersText(load.averageKilometers), load.averageKilometers, false),
        ]),
        evidence: [
            DetailedEvidence(key: K.weekKm, value: load.lastKilometers),
            DetailedEvidence(key: K.weekAverageKm, value: load.averageKilometers),
            DetailedEvidence(key: K.percent, value: load.percent),
            DetailedEvidence(key: K.hadIntervals, value: load.hadIntervals ? 1 : 0),
        ]
    )
}

private func heartRateAtPaceFinding(_ context: DetailedContext) -> DetailedFinding? {
    guard C.hrAtPaceKinds.contains(context.kind) else { return nil }
    let runs = context.similar.compactMap { run in
        run.averagePace.flatMap { pace in run.averageHeartRate.map { (day: run.day, pace: pace, heartRate: $0) } }
    }
    guard runs.count >= C.hrAtPaceMinimumRuns, let reference = median(runs.map(\.pace)),
          let origin = runs.first?.day, let end = runs.last?.day else { return nil }
    let span = origin.days(until: end)
    guard span > 0, let fit = linearFit(runs.map { (x: Double(origin.days(until: $0.day)), y: $0.heartRate) }) else { return nil }
    let first = fit.intercept
    let last = first + fit.slope * Double(span)
    let delta = last.rounded() - first.rounded()
    let tone: DetailedTone = delta <= -C.heartRateStep ? .good : delta >= C.heartRateStep ? .fix : .info
    func label(_ day: Day) -> String { String(format: T.hrAtPaceDate, day.day, day.month) }
    return DetailedFinding(
        kind: .hrAtPace, tone: tone, title: tone == .good ? T.hrAtPaceImprovedTitle : tone == .fix ? T.hrAtPaceWorseTitle : T.hrAtPaceStableTitle,
        text: String(format: T.hrAtPaceText, DetailedFormat.pace(reference), span),
        bars: bars([
            (label(origin), String(format: T.heartRateFormat, DetailedFormat.whole(first)), first, false),
            (label(end), String(format: T.heartRateFormat, DetailedFormat.whole(last)), last, false),
        ]),
        evidence: [
            DetailedEvidence(key: K.referencePace, value: reference),
            DetailedEvidence(key: K.firstBpm, value: first),
            DetailedEvidence(key: K.lastBpm, value: last),
            DetailedEvidence(key: K.deltaBpm, value: delta),
            DetailedEvidence(key: K.spanDays, value: Double(span)),
        ]
    )
}

private func pausesFinding(_ context: DetailedContext) -> DetailedFinding? {
    guard context.kind == .long, let continuity = context.current.continuity else { return nil }
    let longest = continuity.longestContinuousMeters / C.metersPerKilometer
    let evidence = [
        DetailedEvidence(key: K.pauses, value: Double(continuity.pauses.count)),
        DetailedEvidence(key: K.longestKm, value: longest),
    ]
    guard let first = continuity.pauses.first else {
        return DetailedFinding(
            kind: .pauses, tone: .good, title: T.pausesNoneTitle,
            text: String(format: T.pausesNoneText, DetailedFormat.kilometers(continuity.totalMeters / C.metersPerKilometer)), evidence: evidence
        )
    }
    let start = DetailedFormat.kilometers(first.startMeters / C.metersPerKilometer)
    let longestText = DetailedFormat.kilometers(longest)
    let marks = continuity.pauses.map { Int($0.startMeters / C.metersPerKilometer) + 1 }.reduce(into: [Int]()) { if $0.last != $1 { $0.append($1) } }
    let text = if continuity.pauses.count == 1 {
        String(format: T.pausesOneText, start, longestText)
    } else if marks.count <= C.pausesListed, marks.count > 1 {
        String(
            format: T.pausesListText, continuity.pauses.count,
            marks.map(String.init).formatted(.list(type: .and).locale(WorkoutFormat.locale)), longestText
        )
    } else {
        String(format: T.pausesText, continuity.pauses.count, start, longestText)
    }
    return DetailedFinding(kind: .pauses, tone: .fix, title: T.pausesTitle, text: text, evidence: evidence)
}

private func repetitionsFinding(_ context: DetailedContext) -> DetailedFinding? {
    guard context.kind == .intervals,
          let structure = context.current.record.structureData.flatMap({ try? JSONDecoder().decode(WorkoutStructure.self, from: $0) }) else { return nil }
    let stridesSteps = Set(buildBlocks(structure, zones: nil).filter(\.strides).compactMap(\.prescribed?.index))
    let laps = structure.laps.filter { lap in lap.stepIndex.map { !stridesSteps.contains($0) } ?? true }
    let paces = laps
        .filter { $0.intensity == .active && $0.distance > 0 && $0.timerSeconds > 0 }
        .map { $0.timerSeconds / ($0.distance / C.metersPerKilometer) }
    guard paces.count >= C.minimumReps, let spread = standardDeviation(paces) else { return nil }
    let samples = SampleStore.samples(context.current.record)
    let drops = laps.filter { $0.intensity == .recovery }.compactMap { heartRateDrop(from: $0.startOffset, to: $0.startOffset + $0.timerSeconds, samples: samples) }
    var text = String(format: T.repsText, paces.count, DetailedFormat.whole(spread))
    var evidence = [
        DetailedEvidence(key: K.repetitions, value: Double(paces.count)),
        DetailedEvidence(key: K.spread, value: spread),
    ]
    if let drop = average(drops) {
        text += String(format: T.repsRecovery, DetailedFormat.whole(drop))
        evidence.append(DetailedEvidence(key: K.recoveryDrop, value: drop))
    }
    return DetailedFinding(kind: .repsConsistency, tone: .info, title: T.repsTitle, text: text, evidence: evidence)
}

func recoveryDrops(_ blocks: [WorkoutBlock], samples: [FITSample]) -> [Int: Double] {
    blocks.indices.reduce(into: [:]) { result, index in
        guard blocks[index].kind == .recovery, index > blocks.startIndex, let first = blocks[index].laps.first, let last = blocks[index].laps.last else { return }
        result[index - 1] = heartRateDrop(from: first.startOffset, to: last.startOffset + last.timerSeconds, samples: samples)
    }
}

private func heartRateDrop(from start: Double, to end: Double, samples: [FITSample]) -> Double? {
    let rates = samples.filter { $0.t >= start && $0.t < end }.sorted { $0.t < $1.t }.compactMap(\.heartRate)
    guard let first = rates.first, let last = rates.last else { return nil }
    return Double(first - last)
}

private func goalFinding(_ context: DetailedContext) -> DetailedFinding? {
    guard let goal = context.goals.first else { return nil }
    return DetailedFinding(
        kind: .goal, tone: goal.isMet ? .good : .info, title: String(format: T.goalTitle, goal.title),
        text: ([goal.status.map { $0.prefix(1).uppercased() + $0.dropFirst() + T.goalStatusEnd }].compactMap { $0 } + goal.lines).joined(separator: " "), evidence: []
    )
}
