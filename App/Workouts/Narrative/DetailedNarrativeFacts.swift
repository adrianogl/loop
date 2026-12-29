import FITReader
import Foundation
import Insights
import WorkoutAnalysis

enum DetailedNarrativeFacts {
    private typealias C = DetailedNarrativeFactsConstants
    private typealias L = DetailedNarrativeConstants

    static func request(_ source: DetailedNarrativeSource) -> DetailedNarrativeRequest {
        let general = opening(source) + (source.analysis.work == nil ? running(source) : []) + context(source)
        return DetailedNarrativeRequest(
            facts: Array(general.prefix(L.maxFacts)),
            blocks: source.blocks.prefix(L.maxBlocks).map { block in
                DetailedNarrativeRequest.Block(
                    id: block.id, title: block.title, facts: Array(facts(block, source: source).prefix(L.maxBlockFacts)),
                    parts: DetailedBlockParts.parts(block, blocks: source.workoutBlocks).map(\.title)
                )
            }.filter { !$0.facts.isEmpty && !$0.parts.isEmpty }
        )
    }

    private static func opening(_ source: DetailedNarrativeSource) -> [String] {
        let analysis = source.analysis
        var facts = [
            String(format: C.kindFormat, DetailedKindNoun.of(analysis.kind).singular),
            String(format: C.distanceFormat, kilometers(analysis.current.totalKilometers ?? analysis.current.kilometers)),
        ]
        let strides = analysis.strides.flatMap { strides in DetailedNarrativeSource.stridesWord(analysis).map { (strides: strides, word: $0, of: (strides.isHills ? C.ofHills : C.ofStrides)) } }
        if let strides { facts.append(String(format: C.distanceBeforeFormat, strides.of, kilometers(analysis.current.kilometers))) }
        if let planned = analysis.plannedMeters { facts.append(String(format: C.plannedFormat, kilometers(planned / WorkoutConstants.metersPerKilometer))) }
        if let work = DetailedNarrativeWork(source.blocks) {
            facts.append(String(format: C.workFormat, BlockNaming.capitalized(work.part), kilometers(work.meters / WorkoutConstants.metersPerKilometer), WorkoutFormat.clock(analysis.current.pace ?? work.pace)))
            if work.hasTarget, work.count > 1 { facts.append(String(format: C.workOnTargetFormat, work.noun, work.onTarget, work.count)) }
            facts.append(String(format: C.workSecondsFormat, work.part, WorkoutFormat.clock(work.seconds)))
            if let heartRate = analysis.current.heartRate { facts.append(String(format: C.workHeartRateFormat, work.part, whole(heartRate))) }
        } else {
            if let pace = analysis.current.pace {
                facts.append(strides.map { String(format: C.paceBeforeFormat, $0.of, WorkoutFormat.clock(pace)) } ?? String(format: C.paceFormat, WorkoutFormat.clock(pace)))
            }
            if let heartRate = analysis.current.heartRate {
                facts.append(strides.map { String(format: C.heartRateBeforeFormat, $0.of, whole(heartRate)) } ?? String(format: C.heartRateFormat, whole(heartRate)))
            }
            if let strides { facts.append(String(format: C.finalStridesFormat, BlockNaming.capitalized(strides.word), DetailedKilometerText.stridesTitle(strides.strides))) }
        }
        if let purpose = source.purpose { facts.append(String(format: C.purposeFormat, purpose)) }
        if let seconds = source.seconds { facts.append(String(format: C.secondsFormat, WorkoutFormat.clock(seconds))) }
        if let seconds = source.effect?.highZoneSeconds { facts.append(String(format: C.highZonesFormat, WorkoutFormat.clock(seconds))) }
        if let effect = source.effect?.aerobic { facts.append(String(format: C.effectFormat, TodayText.decimal(effect, fractionDigits: 1), DetailedWorkedText.level(effect))) }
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
        if let halves = DetailedNarrativeRunning.halves(analysis) {
            facts.append(String(format: C.halvesPaceFormat, WorkoutFormat.clock(Double(halves.first)), WorkoutFormat.clock(Double(halves.second))))
        }
        facts += list(C.kilometerHeartRatePrefix) { $0.heartRate.map { "\(whole($0))" } }
        facts += ends(analysis.splits)
        facts += list(C.kilometerClimbPrefix) { relief($0.climb) }
        facts += list(C.kilometerDescentPrefix) { relief($0.descent) }
        let pauses = zip(analysis.pauseSeconds, analysis.pauseKilometers).map { String(format: C.pauseFormat, WorkoutFormat.clock($0), Int($1) + 1) }
        facts += pauses.isEmpty ? [C.noPauses] : chunks(C.pausesPrefix, items: pauses)
        if let drift = analysis.kpis.driftPercent { facts.append(whole(drift) >= 1 ? String(format: C.driftFormat, whole(drift)) : C.driftNone) }
        return facts
    }

    private static func ends(_ splits: [DetailedSplit]) -> [String] {
        let rates = splits.compactMap(\.heartRate)
        guard rates.count == splits.count, splits.count >= DetailedHeartRateConstants.minimumSplits else { return [] }
        let part = splits.count / NarrativeDraftConstants.thirds
        func mean(_ values: ArraySlice<Double>) -> Int { whole(values.reduce(0, +) / Double(values.count)) }
        return [String(format: C.endsHeartRateFormat, part, mean(rates.prefix(part)), part, mean(rates.suffix(part)))]
    }

    private static func context(_ source: DetailedNarrativeSource) -> [String] {
        var facts: [String] = []
        if let temperature = source.temperature { facts.append(String(format: C.temperatureFormat, whole(temperature))) }
        if let score = source.score { facts.append(String(format: C.scoreFormat, score)) }
        if let readiness = source.readiness { facts.append(String(format: C.readinessFormat, readiness)) }
        let latest = source.compared.first { !$0.isOtherFormat }
        if let latest { facts += comparison(latest, source: source) }
        facts += source.compared.filter { $0 != latest }.map { earlier($0, source: source) } + averages(source)
        if let gain = source.longestGainKilometers { facts.append(String(format: C.longestFormat, source.analysis.windowDays, kilometers(gain))) }
        if let load = source.weekLoad { facts.append(weekLoad(load)) }
        facts += source.goals.flatMap { goal($0, source: source) }
        if let notice = source.heartRateNotice { facts.append(String(format: C.heartRateNoticeFormat, notice)) }
        if let next = source.nextWorkout { facts.append(String(format: C.nextWorkoutFormat, next)) }
        return facts.filter { $0.count <= L.maxFactLength }
    }

    private static func earlier(_ run: DetailedComparedRun, source: DetailedNarrativeSource) -> String {
        let days = days(run, source: source)
        if !run.isOtherFormat, let heartRate = run.heartRate { return String(format: C.earlierHeartRateFormat, days, run.format, WorkoutFormat.clock(run.pace), whole(heartRate)) }
        return String(format: run.isOtherFormat ? C.earlierOtherFormat : C.earlierFormat, days, run.format, WorkoutFormat.clock(run.pace))
    }

    private static func days(_ run: DetailedComparedRun, source: DetailedNarrativeSource) -> String {
        let count = run.day.days(until: source.analysis.current.day)
        return count == 0 ? C.earlierSameDay : count == 1 ? C.earlierDayOne : String(format: C.earlierDaysFormat, count)
    }

    private static func averages(_ source: DetailedNarrativeSource) -> [String] {
        let count = source.analysis.compared.count
        guard count > 1, let averages = source.averages else { return [] }
        var facts: [String] = []
        if let pace = averages.metric(.pace), let mean = pace.average, let gap = pace.difference.map(whole) {
            facts.append(String(format: C.averagePaceFormat, count, WorkoutFormat.clock(mean)))
            if gap != 0 { facts.append(String(format: C.averagePaceGapFormat, paceGap(gap), gap < 0 ? C.faster : C.slower)) }
        }
        if let heartRate = averages.metric(.heartRate), let mean = heartRate.average, let gap = heartRate.difference.map(whole) {
            facts.append(String(format: C.averageHeartRateFormat, whole(mean)))
            if gap != 0 { facts.append(String(format: C.averageHeartRateGapFormat, abs(gap), gap < 0 ? C.lower : C.higher)) }
        }
        return facts
    }

    private static func weekLoad(_ load: DetailedWeekLoad) -> String {
        let percent = whole(load.percent)
        let versus = percent == 0 ? C.weekLoadEqual : String(format: percent > 0 ? C.weekLoadAbove : C.weekLoadBelow, abs(percent))
        return String(format: C.weekLoadFormat, kilometers(load.lastKilometers), load.days, kilometers(load.averageKilometers), load.averageWeeks, versus)
    }

    private static func goal(_ goal: DetailedTimeGoal, source: DetailedNarrativeSource) -> [String] {
        var facts = [String(format: C.goalFormat, DetailedGoalText.name(goal), WorkoutFormat.clock(goal.pace))]
        guard let pace = source.analysis.current.pace else { return facts }
        let gap = whole(pace) - whole(goal.pace)
        let part = DetailedNarrativeWork(source.blocks).map(\.part) ?? C.goalWhole
        facts.append(gap == 0 ? String(format: C.goalSameFormat, part) : String(format: C.goalGapFormat, part, WorkoutFormat.paceGap(gap), gap < 0 ? C.goalFast : C.goalSlow))
        if gap > 0, [.easy, .long].contains(source.analysis.kind) { facts.append(C.goalEasyNote) }
        return facts
    }

    private static func comparison(_ previous: DetailedComparedRun, source: DetailedNarrativeSource) -> [String] {
        let current = source.analysis.current
        guard let now = current.pace else { return [] }
        let before = previous.pace
        var facts = [String(format: C.previousFormat, days(previous, source: source), previous.format, WorkoutFormat.clock(before))]
        if let main = source.blocks.mainSeries, let repeats = previous.repeats, previous.size == main.size, repeats != main.reps.count {
            let gap = main.reps.count - repeats
            facts.append(String(format: gap > 0 ? C.previousMoreFormat : C.previousFewerFormat, abs(gap), abs(gap) == 1 ? main.noun : main.pluralNoun))
        }
        let pace = whole(now) - whole(before)
        facts.append(pace == 0 ? C.previousPaceSame : String(format: C.previousPaceFormat, paceGap(pace), pace < 0 ? C.faster : C.slower))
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
            facts += (block.reps.count >= NarrativeDraftConstants.longSeriesRepeats ? thirds(block) : halves(block)) + range(block) + places(block)
            facts += chunks(C.repeatHeartRatePrefix, items: block.reps.compactMap { rep in rep.heartRate.map { ordinal(rep.id, "\($0)") } })
            facts += chunks(C.restPrefix, items: block.reps.compactMap { rep in rest(after: rep.position, blocks: blocks).map { ordinal(rep.id, WorkoutFormat.clock($0)) } })
            facts += chunks(C.offPlanRestPrefix, items: DetailedBlockParts.rests(block, blocks: blocks).filter(\.isOffPlan).map { rest in
                String(format: C.offPlanRestFormat, rest.after, WorkoutFormat.clock(rest.seconds), WorkoutFormat.clock(rest.planned ?? 0))
            })
            facts += chunks(C.repeatSecondsPrefix, items: block.reps.compactMap { rep in
                blocks.indices.contains(rep.position) && blocks[rep.position].seconds > 0 ? ordinal(rep.id, WorkoutFormat.clock(blocks[rep.position].seconds)) : nil
            })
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

    private static func thirds(_ block: DetailedBlock) -> [String] {
        let thirds = DetailedSeriesMath.thirds(block)
        let facts = thirds.map { third in
            third.heartRate.map { String(format: C.thirdHeartRateFormat, third.first, third.last, WorkoutFormat.clock(third.pace), $0) }
                ?? String(format: C.thirdFormat, third.first, third.last, WorkoutFormat.clock(third.pace))
        }
        guard let first = thirds.first?.heartRate, let last = thirds.last?.heartRate else { return facts }
        return facts + [first == last ? C.thirdSame : String(format: C.thirdGapFormat, last > first ? C.rose : C.dropped, abs(last - first))]
    }

    private static func range(_ block: DetailedBlock) -> [String] {
        guard let all = DetailedSeriesMath.spread(block.reps) else { return [] }
        let whole = String(format: C.rangeFormat, all)
        guard let regular = DetailedSeriesMath.regular(block), regular.skipsFirst, let others = DetailedSeriesMath.spread(regular.reps) else { return [whole] }
        return [whole, String(format: C.rangeWithoutFirstFormat, regular.reps.count, others)]
    }

    private static func recoveryDrop(_ block: DetailedBlock, drops: [Int: Double]) -> [String] {
        DetailedSeriesMath.recoveryDrop(block, drops: drops).map { [String(format: C.recoveryDropFormat, $0)] } ?? []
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

    private static func paceGap(_ gap: Int) -> String { abs(gap) < DetailedNarrativeFallbackConstants.secondsPerMinute ? String(format: C.secondsPerKilometerFormat, abs(gap)) : WorkoutFormat.paceGap(gap) }
    private static func ordinal(_ value: Int, _ text: String) -> String { String(format: C.ordinalFormat, value, text) }
    private static func whole(_ value: Double) -> Int { Int(value.rounded()) }
    private static func kilometers(_ value: Double) -> String { TodayText.decimal(value, fractionDigits: 1) }
}
