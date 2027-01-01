import FITReader
import Foundation
import LoopCore
import WorkoutAnalysis

enum ScoreTableBuilder {
    private typealias C = ScoreDetailConstants

    static func execution(_ facts: [ScoreExecutionFact], blocks: [WorkoutBlock], zones: HeartRateZones?) -> ScoreTable? {
        let facts = facts.filter { blocks.indices.contains($0.block) }
        guard !facts.isEmpty else { return nil }
        let isGrouped = facts.count > C.maxListedBlocks
        let groups = isGrouped
            ? grouped(facts.map { ($0.block, isOnTarget($0)) }) { a, b in
                blocks[a].prescribed?.target == blocks[b].prescribed?.target && size(blocks[a]) == size(blocks[b])
            }
            : facts.map { ScoreFactRow(positions: [$0.block], isOnTarget: isOnTarget($0)) }
        let effort = effortRepIndices(blocks)
        let status = Dictionary(uniqueKeysWithValues: facts.map { ($0.block, $0.status) })
        let order = Dictionary(uniqueKeysWithValues: facts.enumerated().map { ($0.element.block, $0.offset + 1) })
        let rows = groups.enumerated().map { index, group in
            let first = group.positions[0]
            let block = blocks[first]
            let name = group.positions.count > 1
                ? String(format: C.groupFormat, group.positions.count, size(block))
                : isGrouped ? String(format: C.numberedFormat, order[first] ?? 1, size(block)) : size(block)
            let isEffort = effort.contains(first)
            let done = isEffort ? averageTime(group.positions.map { blocks[$0] }) : done(group.positions.map { blocks[$0] })
            let mark = group.isOnTarget ? nil : status[first].flatMap(mark)
            let value = status[first] == .notExecuted ? C.missing : [done, mark].compactMap { $0 }.joined(separator: " ")
            return ScoreTableRow(id: index, name: name, values: [isEffort ? C.effortTarget : target(block, zones: zones), value], isOnTarget: group.isOnTarget)
        }
        let isPace = facts.contains { hasPaceTarget(blocks[$0.block]) }
        let hasShort = minorBlockIndices(blocks).contains { blocks[$0].status != .notExecuted }
        return ScoreTable(columns: C.executionColumns, rows: rows, note: [
            isPace ? C.executionNote : C.heartRateExecutionNote,
            facts.contains { effort.contains($0.block) } ? C.effortNote : "",
            hasShort ? C.shortNote : "",
            facts.contains { $0.status == .inTarget && isSlowedByWind(blocks[$0.block]) } ? C.headwindNote : "",
            facts.contains { $0.status == .inTarget && blocks[$0.block].status == .faster } ? C.descentNote : "",
        ].joined())
    }

    static func race(_ fact: ScoreRaceFact, isOnTarget: Bool) -> ScoreTable? {
        guard let target = fact.targetPace, let pace = fact.pace else { return nil }
        let value = WorkoutFormat.clock(pace)
        return ScoreTable(
            columns: C.raceColumns,
            rows: [ScoreTableRow(id: 0, name: C.race, values: [WorkoutFormat.clock(target), isOnTarget ? value : "\(value) \(C.slow)"], isOnTarget: isOnTarget)],
            note: C.raceNote
        )
    }

    static func intent(_ facts: [ScoreIntentFact], blocks: [WorkoutBlock], noun: BlockName?) -> ScoreTable? {
        let facts = facts.filter { blocks.indices.contains($0.block) }
        guard !facts.isEmpty else { return nil }
        let byBlock = Dictionary(uniqueKeysWithValues: facts.map { ($0.block, $0) })
        let active = facts.filter { blocks[$0.block].kind == .active }
        let isGrouped = active.count > C.maxListedParts
        let order = Dictionary(uniqueKeysWithValues: active.enumerated().map { ($0.element.block, $0.offset + 1) })
        let groups = isGrouped
            ? grouped(facts.map { ($0.block, $0.isInside) }) { a, b in
                blocks[a].kind == .active && blocks[b].kind == .active && byBlock[a]?.minimum == byBlock[b]?.minimum && byBlock[a]?.maximum == byBlock[b]?.maximum
            }
            : facts.map { ScoreFactRow(positions: [$0.block], isOnTarget: $0.isInside) }
        let rows = groups.enumerated().compactMap { index, group -> ScoreTableRow? in
            guard let fact = byBlock[group.positions[0]] else { return nil }
            let members = group.positions.compactMap { byBlock[$0] }
            let seconds = members.reduce(0) { $0 + $1.weight }
            let heartRate = seconds > 0 ? Int((members.reduce(0) { $0 + Double($1.heartRate) * $1.weight } / seconds).rounded()) : fact.heartRate
            let mark = fact.isInside ? nil : intentMark(fact, status: blocks[group.positions[0]].status)
            return ScoreTableRow(
                id: index, name: partName(group, blocks: blocks, order: order, activeCount: active.count, noun: noun), values: [limit(fact), ["\(heartRate)", mark].compactMap { $0 }.joined(separator: " ")],
                isOnTarget: fact.isInside
            )
        }
        return ScoreTable(columns: C.intentColumns, rows: rows, note: intentNote(facts, blocks: blocks))
    }

    static func efficiency(_ fact: ScoreEfficiencyFact, isRace: Bool, isNamed: Bool) -> ScoreTable {
        let current = ScoreTableRow(
            id: 0, name: C.current, values: [WorkoutFormat.clock(fact.pace), beats(fact.heartRate), beats(fact.heartRate)], isCurrent: true
        )
        let runs = fact.runs.enumerated().map { index, run in
            ScoreTableRow(
                id: index + 1, name: ComparisonText.shortDate(TrainerWeekBoard.date(run.day)),
                values: [WorkoutFormat.clock(run.pace), beats(run.heartRate), beats(run.heartRateAtCurrentPace)]
            )
        }
        let note = isRace ? C.usualRaceNote : String(format: C.usualNoteFormat, isNamed ? C.sameName : C.sameDistance)
        return ScoreTable(columns: C.efficiencyColumns, rows: [current] + runs, note: note + (fact.isWindAdjusted ? C.windNote : ""))
    }

    static func isOnTarget(_ fact: ScoreExecutionFact) -> Bool { fact.credit >= 1 && fact.status != .incomplete }

    static func isIncompletePart(_ fact: ScoreIntentFact, blocks: [WorkoutBlock]) -> Bool {
        fact.lossReason == .heartRateTargetMissed && blocks.indices.contains(fact.block) && blocks[fact.block].status == .incomplete
    }

    private static func intentMark(_ fact: ScoreIntentFact, status: BlockStatus) -> String? {
        if fact.lossReason == .heartRateTargetMissed { return mark(status) }
        return fact.maximum.map { fact.heartRate > $0 } == true ? C.high : C.low
    }

    private static func isSlowedByWind(_ block: WorkoutBlock) -> Bool {
        guard (block.windFactor ?? 0) > 0, case let .speed(low, _)? = block.prescribed?.target, low > 0, let speed = block.avgSpeed, speed > 0 else { return false }
        return (WorkoutConstants.metersPerKilometer / speed).rounded() > (WorkoutConstants.metersPerKilometer / low).rounded()
    }

    static func hasPaceTarget(_ block: WorkoutBlock) -> Bool {
        if case .speed? = block.prescribed?.target { return true }
        return false
    }

    private static func grouped(_ facts: [(position: Int, isOnTarget: Bool)], matches: (Int, Int) -> Bool) -> [ScoreFactRow] {
        var groups: [ScoreFactRow] = []
        for fact in facts {
            if fact.isOnTarget, let index = groups.firstIndex(where: { $0.isOnTarget && matches($0.positions[0], fact.position) }) {
                groups[index] = ScoreFactRow(positions: groups[index].positions + [fact.position], isOnTarget: true)
            } else {
                groups.append(ScoreFactRow(positions: [fact.position], isOnTarget: fact.isOnTarget))
            }
        }
        return groups
    }

    private static func size(_ block: WorkoutBlock) -> String {
        block.prescribed.flatMap { BlockNaming.durationText($0.duration) } ?? WorkoutFormat.blockDistance(block.distance)
    }

    private static func averageTime(_ blocks: [WorkoutBlock]) -> String {
        let seconds = blocks.reduce(0) { $0 + $1.seconds }
        return seconds > 0 ? WorkoutFormat.clock(seconds / Double(blocks.count)) : C.missingValue
    }

    private static func done(_ blocks: [WorkoutBlock]) -> String {
        let seconds = blocks.reduce(0) { $0 + $1.seconds }
        guard let first = blocks.first, seconds > 0 else { return C.missingValue }
        guard hasPaceTarget(first) else {
            let measured = blocks.filter { $0.avgHeartRate != nil }
            let time = measured.reduce(0) { $0 + $1.seconds }
            return time > 0 ? beats(measured.reduce(0) { $0 + Double($1.avgHeartRate ?? 0) * $1.seconds } / time) : C.missingValue
        }
        if blocks.count == 1, let speed = first.avgSpeed, speed > 0 { return WorkoutFormat.clock(WorkoutConstants.metersPerKilometer / speed) }
        let meters = blocks.reduce(0) { $0 + $1.distance }
        return meters > 0 ? WorkoutFormat.clock(seconds / meters * WorkoutConstants.metersPerKilometer) : C.missingValue
    }

    private static func target(_ block: WorkoutBlock, zones: HeartRateZones?) -> String {
        guard let target = block.prescribed?.target else { return C.missingValue }
        if case let .speed(low, high) = target {
            let paces = [high, low].filter { $0 > 0 }.map { WorkoutFormat.clock(WorkoutConstants.metersPerKilometer / $0) }
            return paces.count == 2 && paces[0] != paces[1] ? String(format: C.rangeFormat, paces[0], paces[1]) : paces.first ?? C.missingValue
        }
        guard let range = heartRateRange(target, zones: zones) else { return C.missingValue }
        return limit(low: range.low, high: range.high)
    }

    private static func limit(_ fact: ScoreIntentFact) -> String { limit(low: fact.minimum, high: fact.maximum) }

    private static func limit(low: Int?, high: Int?) -> String {
        switch (low, high) {
        case let (low?, high?): String(format: C.heartRateRangeFormat, low, high)
        case let (low?, nil): String(format: C.minimumFormat, low)
        case let (nil, high?): String(format: C.maximumFormat, high)
        case (nil, nil): C.missingValue
        }
    }

    private static func mark(_ status: BlockStatus) -> String? {
        switch status {
        case .slower: C.slow
        case .faster: C.fast
        case .aboveTarget: C.high
        case .belowTarget: C.low
        case .incomplete: C.incomplete
        case .notExecuted: C.missing
        case .inTarget, .noTarget: nil
        }
    }

    private static func partName(_ group: ScoreFactRow, blocks: [WorkoutBlock], order: [Int: Int], activeCount: Int, noun: BlockName?) -> String {
        if group.positions.count > 1 { return String(format: C.groupBlocksFormat, group.positions.count) }
        let position = group.positions[0]
        switch blocks[position].kind {
        case .warmup: return C.warmup
        case .cooldown: return C.cooldown
        case .active, .recovery: return activeCount == 1 ? noun.map { BlockNaming.capitalized($0.text) } ?? C.singleBlock : String(format: C.blockFormat, order[position] ?? 1)
        }
    }

    private static func intentNote(_ facts: [ScoreIntentFact], blocks: [WorkoutBlock]) -> String? {
        if facts.contains(where: { blocks[$0.block].kind != .active }) { return C.halfWeightNote }
        if facts.allSatisfy({ $0.lossReason == .hardTooEasy }) { return C.minimumNote }
        if facts.allSatisfy({ $0.lossReason == .easyTooHard }) { return C.maximumNote }
        return nil
    }

    private static func beats(_ value: Double) -> String { "\(Int(value.rounded()))" }
}
