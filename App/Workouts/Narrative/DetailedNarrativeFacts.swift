import FITReader
import Foundation
import Insights
import WorkoutAnalysis

enum DetailedNarrativeFacts {
    private typealias C = DetailedNarrativeFactsConstants
    private typealias L = DetailedNarrativeConstants

    static func request(_ source: DetailedNarrativeSource, key: String = "", backfill: Bool = false) -> DetailedNarrativeRequest {
        let general = opening(source) + (source.analysis.work == nil ? running(source) : []) + context(source)
        return DetailedNarrativeRequest(
            key: key,
            facts: Array(general.prefix(L.maxFacts)),
            blocks: source.blocks.prefix(L.maxBlocks).map { block in
                DetailedNarrativeRequest.Block(id: block.id, title: block.title, facts: Array(facts(block, source: source).prefix(L.maxBlockFacts)))
            }.filter { !$0.facts.isEmpty },
            backfill: backfill
        )
    }

    private static func opening(_ source: DetailedNarrativeSource) -> [String] {
        let analysis = source.analysis
        var facts = [
            String(format: C.kindFormat, DetailedKindNoun.of(analysis.kind).singular),
            String(format: C.distanceFormat, kilometers(analysis.current.kilometers)),
        ]
        if let planned = analysis.plannedMeters { facts.append(String(format: C.plannedFormat, kilometers(planned / WorkoutConstants.metersPerKilometer))) }
        if let work = DetailedNarrativeWork(source.blocks) {
            facts.append(String(format: C.workFormat, work.noun, kilometers(work.meters / WorkoutConstants.metersPerKilometer), WorkoutFormat.clock(analysis.current.pace ?? work.pace)))
            if work.hasTarget, work.count > 1 { facts.append(String(format: C.workOnTargetFormat, work.noun, work.onTarget, work.count)) }
            if let heartRate = analysis.current.heartRate { facts.append(String(format: C.workHeartRateFormat, work.noun, whole(heartRate))) }
        } else {
            if let pace = analysis.current.pace { facts.append(String(format: C.paceFormat, WorkoutFormat.clock(pace))) }
            if let heartRate = analysis.current.heartRate { facts.append(String(format: C.heartRateFormat, whole(heartRate))) }
        }
        if let climb = source.climb { facts.append(String(format: C.climbFormat, whole(climb))) }
        return facts
    }

    private static func running(_ source: DetailedNarrativeSource) -> [String] {
        let analysis = source.analysis
        func list(_ prefix: String, _ value: (DetailedSplit) -> String?) -> [String] {
            chunks(prefix, items: analysis.splits.compactMap { split in value(split).map { String(format: C.kilometerFormat, split.km, $0) } })
        }
        func relief(_ meters: Double) -> String? {
            whole(meters) >= C.minimumClimb ? "\(whole(meters))" : nil
        }
        var facts = list(C.kilometerPacePrefix) { WorkoutFormat.clock($0.paceSeconds) }
        facts += list(C.kilometerHeartRatePrefix) { $0.heartRate.map { "\(whole($0))" } }
        facts += list(C.kilometerClimbPrefix) { relief($0.climb) }
        facts += list(C.kilometerDescentPrefix) { relief($0.descent) }
        let pauses = zip(analysis.pauseSeconds, analysis.pauseKilometers).map { String(format: C.pauseFormat, WorkoutFormat.clock($0), Int($1) + 1) }
        facts += pauses.isEmpty ? [C.noPauses] : chunks(C.pausesPrefix, items: pauses)
        if let drift = analysis.kpis.driftPercent { facts.append(whole(drift) >= 1 ? String(format: C.driftFormat, whole(drift)) : C.driftNone) }
        return facts
    }

    private static func context(_ source: DetailedNarrativeSource) -> [String] {
        var facts: [String] = []
        if let temperature = source.temperature { facts.append(String(format: C.temperatureFormat, whole(temperature))) }
        if let score = source.score { facts.append(String(format: C.scoreFormat, score)) }
        if let readiness = source.readiness { facts.append(String(format: C.readinessFormat, readiness)) }
        if let previous = source.previous { facts += comparison(previous, source: source) }
        facts += source.earlier.map(earlier)
        if let gain = source.longestGainKilometers { facts.append(String(format: C.longestFormat, source.analysis.windowDays, kilometers(gain))) }
        if let load = source.weekLoad { facts.append(weekLoad(load)) }
        facts += source.goals.flatMap { goal($0, source: source) }
        return facts.filter { $0.count <= L.maxFactLength }
    }

    private static func earlier(_ run: DetailedEarlierRun) -> String {
        let days = run.daysBefore == 0 ? C.earlierSameDay : run.daysBefore == 1 ? C.earlierDayOne : String(format: C.earlierDaysFormat, run.daysBefore)
        return String(format: run.isOtherFormat ? C.earlierOtherFormat : C.earlierFormat, days, run.format, WorkoutFormat.clock(run.pace))
    }

    private static func weekLoad(_ load: DetailedWeekLoad) -> String {
        let percent = whole(load.percent)
        let versus = percent == 0 ? C.weekLoadEqual : String(format: percent > 0 ? C.weekLoadAbove : C.weekLoadBelow, abs(percent))
        return String(format: C.weekLoadFormat, kilometers(load.lastKilometers), load.days, kilometers(load.averageKilometers), load.averageWeeks, versus)
    }

    private static func goal(_ goal: DetailedTimeGoal, source: DetailedNarrativeSource) -> [String] {
        var facts = [String(format: C.goalFormat, GoalsText.distanceLabel(goal.kilometers), WorkoutFormat.clock(goal.pace))]
        guard let pace = source.analysis.current.pace else { return facts }
        let gap = whole(pace) - whole(goal.pace)
        let part = DetailedNarrativeWork(source.blocks).map { String(format: C.goalWorkFormat, $0.noun) } ?? C.goalWhole
        facts.append(gap == 0 ? String(format: C.goalSameFormat, part) : String(format: C.goalGapFormat, part, abs(gap), gap < 0 ? C.goalFast : C.goalSlow))
        if gap > 0, [.easy, .long].contains(source.analysis.kind) { facts.append(C.goalEasyNote) }
        return facts
    }

    private static func comparison(_ previous: DetailedRunPoint, source: DetailedNarrativeSource) -> [String] {
        let current = source.analysis.current
        guard let before = previous.pace, let now = current.pace else { return [] }
        var facts = [String(format: C.previousFormat, previous.day.days(until: current.day), WorkoutFormat.clock(before))]
        let pace = whole(now) - whole(before)
        facts.append(pace == 0 ? C.previousPaceSame : String(format: C.previousPaceFormat, abs(pace), pace < 0 ? C.faster : C.slower))
        if let old = previous.heartRate, let new = current.heartRate {
            let beats = whole(new) - whole(old)
            facts.append(beats == 0 ? C.previousHeartRateSame : String(format: C.previousHeartRateFormat, abs(beats), beats < 0 ? C.lower : C.higher))
        }
        return facts
    }

    private static func facts(_ block: DetailedBlock, source: DetailedNarrativeSource) -> [String] {
        guard block.role == .series else { return easy(block) }
        var facts = [block.size.map { String(format: C.repeatsFormat, block.reps.count, block.reps.count > 1 ? block.pluralNoun : block.noun, $0) }
            ?? String(format: C.repeatsUnsizedFormat, block.reps.count, block.reps.count > 1 ? block.pluralNoun : block.noun)]
        if let target = DetailedBlockText.target(block) {
            facts.append(String(format: C.targetFormat, target))
            facts.append(String(format: C.onTargetFormat, block.reps.filter(\.isOnTarget).count, block.reps.count))
        }
        if let pace = block.pace { facts.append(String(format: C.averageFormat, WorkoutFormat.clock(pace))) }
        if let heartRate = block.heartRate { facts.append(String(format: C.heartRateFormat, heartRate)) }
        let blocks = source.workoutBlocks
        if block.reps.count > 1 {
            facts += chunks(C.repeatPacePrefix, items: block.reps.compactMap { rep in rep.pace.map { ordinal(rep.id, WorkoutFormat.clock($0)) } })
            facts += halves(block) + places(block)
            facts += chunks(C.repeatHeartRatePrefix, items: block.reps.compactMap { rep in rep.heartRate.map { ordinal(rep.id, "\($0)") } })
            facts += chunks(C.restPrefix, items: block.reps.compactMap { rep in rest(after: rep.position, blocks: blocks).map { ordinal(rep.id, WorkoutFormat.clock($0)) } })
            facts += recoveryDrop(block, drops: source.analysis.recoveryDrops)
        } else if let position = block.reps.first?.position, blocks[position].laps.count > 1 {
            facts += chunks(C.lapPacePrefix, items: blocks[position].laps.enumerated().compactMap { index, lap in
                guard let speed = lap.avgSpeed, speed > 0 else { return nil }
                return ordinal(index + 1, WorkoutFormat.clock(WorkoutConstants.metersPerKilometer / speed))
            })
        }
        return facts + unfinished(block, blocks: blocks)
    }

    private static func halves(_ block: DetailedBlock) -> [String] {
        let paces = block.reps.filter(\.isFinished).compactMap(\.pace)
        guard paces.count == block.reps.count, paces.count >= C.minimumHalfRepeats else { return [] }
        let half = paces.count / 2
        func mean(_ part: ArraySlice<Double>) -> String { WorkoutFormat.clock(part.reduce(0, +) / Double(part.count)) }
        return [String(format: C.halvesFormat, half, mean(paces.prefix(half)), half + 1, paces.count, mean(paces.dropFirst(half)))]
    }

    private static func places(_ block: DetailedBlock) -> [String] {
        DetailedTargetPlace.allCases.flatMap { place -> [String] in
            let reps = block.reps.filter { $0.place == place }
            guard let prefix = C.placePrefixes[place] else { return [] }
            return chunks(prefix, items: reps.map { String(format: C.placeItemFormat, $0.id) })
        }
    }

    private static func recoveryDrop(_ block: DetailedBlock, drops: [Int: Double]) -> [String] {
        let known = block.reps.compactMap { drops[$0.position] }
        guard !known.isEmpty else { return [] }
        let mean = whole(known.reduce(0, +) / Double(known.count))
        return mean > 0 ? [String(format: C.recoveryDropFormat, mean)] : []
    }

    private static func easy(_ block: DetailedBlock) -> [String] {
        var facts: [String] = []
        if block.meters > 0, let pace = block.pace {
            facts.append(String(format: C.easyFormat, WorkoutFormat.blockDistance(block.meters), WorkoutFormat.clock(pace)))
        }
        if let heartRate = block.heartRate { facts.append(String(format: C.heartRateFormat, heartRate)) }
        if let strides = block.strides { facts.append(String(format: C.stridesFormat, strides)) }
        return facts
    }

    private static func unfinished(_ block: DetailedBlock, blocks: [WorkoutBlock]) -> [String] {
        block.reps.compactMap { rep in
            let part = blocks[rep.position]
            guard part.status == .incomplete || part.status == .notExecuted, case let .distance(meters)? = part.prescribed?.duration else { return nil }
            return String(format: C.unfinishedFormat, rep.id, WorkoutFormat.blockDistance(part.distance), WorkoutFormat.blockDistance(meters))
        }
    }

    private static func rest(after position: Int, blocks: [WorkoutBlock]) -> Double? {
        guard blocks.indices.contains(position + 1), blocks[position + 1].kind == .recovery, blocks[position + 1].seconds > 0 else { return nil }
        return blocks[position + 1].seconds
    }

    private static func chunks(_ prefix: String, items: [String]) -> [String] {
        items.reduce(into: [String]()) { result, item in
            if let last = result.last, last.count + C.itemSeparator.count + item.count < L.maxFactLength {
                result[result.count - 1] = last + C.itemSeparator + item
            } else {
                result.append(prefix + item)
            }
        }
    }

    private static func ordinal(_ value: Int, _ text: String) -> String { String(format: C.ordinalFormat, value, text) }
    private static func whole(_ value: Double) -> Int { Int(value.rounded()) }
    private static func kilometers(_ value: Double) -> String { TodayText.decimal(value, fractionDigits: 1) }
}
