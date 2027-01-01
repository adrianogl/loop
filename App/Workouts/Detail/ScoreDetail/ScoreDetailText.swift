import FITReader
import Foundation
import LoopCore
import WorkoutAnalysis

enum ScoreDetailText {
    private typealias C = ScoreDetailConstants

    static func card(_ score: WorkoutScore, detail: ScoreDetail?, blocks: [WorkoutBlock], zones: HeartRateZones?, workoutName: String?) -> ScoreCardData {
        let detail = detail ?? ScoreDetail()
        var details: [ScorePart: ScorePartDetail] = [:]
        for item in score.items {
            details[item.part] = switch item.part {
            case .execution: execution(item, detail: detail, blocks: blocks, zones: zones)
            case .intent: intent(item, detail: detail, blocks: blocks, noun: BlockNaming.workoutNoun(blocks, workoutName: workoutName))
            case .cost: efficiency(item, detail: detail, isNamed: workoutName != nil)
            }
        }
        return ScoreCardData(lead: lead(score, detail: detail, blocks: blocks), rows: ScoreRows.rows(score), details: details, sum: sum(score), value: score.value)
    }

    static func lead(_ score: WorkoutScore, detail: ScoreDetail, blocks: [WorkoutBlock]) -> ScoreLead {
        let losses = score.items.filter { $0.part != .cost && lost($0) > 0 }
        guard let worst = losses.max(by: { lost($0) < lost($1) }) else {
            let included = Set(score.items.filter { $0.maximum > 0 }.map(\.part))
            guard included != [.cost] else { return ScoreLead(title: C.onlyEfficiency, text: side(score, isRace: detail.race != nil)) }
            let isWhole = detail.execution.allSatisfy(ScoreTableBuilder.isOnTarget) && detail.intent.allSatisfy(\.isInside)
            let title = detail.race != nil ? (included.contains(.execution) ? C.asGoal : C.asStrategy) : isWhole ? C.asPlanned : C.almostAsPlanned
            return ScoreLead(title: title, text: included.isSuperset(of: [.execution, .intent]) ? rest(score, isRace: detail.race != nil) : side(score, isRace: detail.race != nil))
        }
        let points = points(lost(worst))
        let title = switch (worst.part, detail.race != nil) {
        case (.intent, true): String(format: C.strategyLossFormat, points)
        case (.intent, false): String(format: isOnlyIncomplete(detail, blocks: blocks) ? C.incompleteLossFormat : C.heartRateLossFormat, points)
        case (_, true): String(format: C.goalLossFormat, points)
        case (_, false): blockLoss(detail.execution, blocks: blocks, points: points)
        }
        return ScoreLead(title: title, text: side(score, isRace: detail.race != nil))
    }

    static func sum(_ score: WorkoutScore) -> String {
        let included = score.items.filter { $0.maximum > 0 }
        let maximum = included.reduce(0) { $0 + $1.maximum }
        let isComplete = included.count == score.items.count
        let rounded = included.map { Int($0.points.rounded()) }
        let needsDecimals = isComplete && rounded.reduce(0, +) != score.value
        let terms = included.map { needsDecimals ? $0.points.formatted(.number.precision(.fractionLength(0 ... 1)).locale(WorkoutConstants.locale)) : "\(Int($0.points.rounded()))" }
            .joined(separator: ScoreConstants.pointsSeparator)
        guard !isComplete else { return terms }
        let isCapped = included.reduce(0) { $0 + $1.points } / maximum * 100 > Double(C.incompleteLimit)
        return String(format: C.ofMaximumFormat, terms, Int(maximum)) + (isCapped ? C.limitSuffix : "")
    }

    private static func isOnlyIncomplete(_ detail: ScoreDetail, blocks: [WorkoutBlock]) -> Bool {
        let outside = detail.intent.filter { !$0.isInside }
        return !outside.isEmpty && outside.allSatisfy { ScoreTableBuilder.isIncompletePart($0, blocks: blocks) }
    }

    private static func lost(_ item: ScoreItem) -> Int { Int(item.maximum) - Int(item.points.rounded()) }

    private static func points(_ value: Int) -> String { value == 1 ? C.onePoint : String(format: C.pointsFormat, value) }

    private static func rest(_ score: WorkoutScore, isRace: Bool) -> String? {
        guard let item = score.items.first(where: { $0.part == .cost }), item.maximum > 0, lost(item) > 0 else { return side(score, isRace: isRace) }
        let reason = switch trend(item) {
        case .orderedSame: C.restUsual
        case .orderedDescending: C.restBetter
        case .orderedAscending: C.restWorse
        }
        return lost(item) == 1 ? String(format: C.restOneFormat, reason) : String(format: C.restFormat, lost(item), reason)
    }

    private static func side(_ score: WorkoutScore, isRace: Bool) -> String? {
        guard let item = score.items.first(where: { $0.part == .cost }) else { return nil }
        guard item.maximum > 0 else {
            return item.reason == .noHeartRate ? C.withoutHeartRate : isRace ? C.withoutRaces : C.withoutHistory
        }
        if score.items.contains(where: { $0.reason == .noZones }) { return C.withoutZones }
        if lost(item) == 0 { return C.sideBest }
        return switch trend(item) {
        case .orderedSame: C.sideUsual
        case .orderedDescending: C.sideBetter
        case .orderedAscending: C.sideWorse
        }
    }

    private static func trend(_ item: ScoreItem) -> ComparisonResult {
        switch item.reason {
        case .moreEfficient, .moreEfficientThanRaces: .orderedDescending
        case .lessEfficient, .lessEfficientThanRaces: .orderedAscending
        default: .orderedSame
        }
    }

    private static func blockLoss(_ facts: [ScoreExecutionFact], blocks: [WorkoutBlock], points: String) -> String {
        let off = facts.filter { $0.credit < 1 }
        let kinds = Set(off.map { lossKind($0.status) })
        guard let kind = kinds.first, let one = C.oneBlockLossFormats[kind], let many = C.blocksLossFormats[kind] else {
            return String(format: C.mixedLossFormat, max(off.count, 1), points)
        }
        guard kinds.count == 1 else { return String(format: C.mixedLossFormat, off.count, points) }
        return off.count == 1 ? String(format: one, points) : String(format: many, off.count, points)
    }

    private static func lossKind(_ status: BlockStatus) -> String {
        switch status {
        case .incomplete: "incomplete"
        case .notExecuted: "missing"
        case .aboveTarget, .belowTarget: "heartRate"
        case .slower, .faster, .inTarget, .noTarget: "off"
        }
    }

    private static func execution(_ item: ScoreItem, detail: ScoreDetail, blocks: [WorkoutBlock], zones: HeartRateZones?) -> ScorePartDetail {
        guard item.maximum > 0 else { return ScorePartDetail() }
        if let race = detail.race {
            return ScorePartDetail(sentence: lost(item) == 0 ? C.raceOnGoal : C.raceSlower, table: ScoreTableBuilder.race(race, isOnTarget: lost(item) == 0))
        }
        let table = ScoreTableBuilder.execution(detail.execution, blocks: blocks, zones: zones)
        let off = detail.execution.enumerated().filter { !ScoreTableBuilder.isOnTarget($0.element) }
        guard let first = off.first else {
            let isPace = detail.execution.contains { blocks.indices.contains($0.block) && ScoreTableBuilder.hasPaceTarget(blocks[$0.block]) }
            let isEffort = detail.execution.allSatisfy { $0.status == .noTarget }
            let sentence = isEffort ? String(format: C.effortDoneFormat, detail.execution.count) : isPace ? C.onPace : C.onHeartRate
            return ScorePartDetail(sentence: sentence, table: table)
        }
        let total = detail.execution.count
        guard total > 1 else { return ScorePartDetail(sentence: String(format: C.singleFormat, verb(first.element.status)), table: table) }
        let count = String(format: C.someOnTargetFormat, total - off.count, total)
        guard off.count == 1 else { return ScorePartDetail(sentence: count, table: table) }
        let which = first.offset == total - 1
            ? String(format: C.lastFormat, verb(first.element.status)) : String(format: C.ordinalFormat, first.offset + 1, verb(first.element.status))
        return ScorePartDetail(sentence: "\(count) \(which)", table: table)
    }

    private static func verb(_ status: BlockStatus) -> String {
        switch status {
        case .slower, .inTarget, .noTarget: C.slowerVerb
        case .faster: C.fasterVerb
        case .aboveTarget: C.aboveVerb
        case .belowTarget: C.belowVerb
        case .incomplete: C.incompleteVerb
        case .notExecuted: C.missingVerb
        }
    }

    private static func intent(_ item: ScoreItem, detail: ScoreDetail, blocks: [WorkoutBlock], noun: BlockName?) -> ScorePartDetail {
        guard item.maximum > 0 else { return ScorePartDetail() }
        if let race = detail.race {
            return ScorePartDetail(sentence: String(format: C.raceStrategyFormat, race.kilometersNearStrategy, race.kilometers))
        }
        let sentence = switch item.reason {
        case .easyTooHard: C.aboveLimit
        case .hardTooEasy: C.belowLimit
        case .heartRateTargetMissed: isOnlyIncomplete(detail, blocks: blocks) ? C.incompletePart : C.outsideRange
        default: C.insideLimits
        }
        return ScorePartDetail(sentence: sentence, table: ScoreTableBuilder.intent(detail.intent, blocks: blocks, noun: noun))
    }

    private static func efficiency(_ item: ScoreItem, detail: ScoreDetail, isNamed: Bool) -> ScorePartDetail {
        let isRace = detail.race != nil
        guard item.maximum > 0 else {
            return ScorePartDetail(sentence: item.reason == .noHeartRate ? nil : isRace ? C.nextRace : C.nextTime)
        }
        guard let fact = detail.efficiency else { return ScorePartDetail() }
        let beats = { (value: Double) in Int(value.rounded()) }
        return ScorePartDetail(
            sentence: String(format: C.usualFormat, beats(fact.usualHeartRate), beats(fact.heartRate)),
            scale: ScoreScale(position: item.points / item.maximum, ends: [
                ScoreScaleEnd(value: String(format: C.heartRateFormat, beats(fact.zeroPointsHeartRate)), caption: C.zeroPoints),
                ScoreScaleEnd(value: String(format: C.heartRateFormat, beats(fact.usualHeartRate)), caption: C.usual),
                ScoreScaleEnd(value: String(format: C.heartRateFormat, beats(fact.fullPointsHeartRate)), caption: C.fullPoints),
            ]),
            table: ScoreTableBuilder.efficiency(fact, isRace: isRace, isNamed: isNamed)
        )
    }
}
