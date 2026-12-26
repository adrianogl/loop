import Insights
import LoopCore

extension TrainerText {
    static let optionalTag = "opcional"
    static let racePaceName = "Ritmo de prova"
    static let mediumLongName = "Média-longa"
    static let fartlekName = "Fartlek"
    static let blockSeparator = " + "
    static let progressiveUntil = "progressivo até"
    static let postponedTag = "adiado"
    static let swappedStatus = "trocado"
    static let doneMark = " ✓"
    static let blocksOnTarget = "blocos no alvo"
    static let otherDaySeparator = " · "

    static func dayLine(
        _ workout: TrainerWorkout, strength: [TrainerStrengthLine] = [], longStage: Int? = nil, estimate: RunTimeRange? = nil,
        postponed: TrainerLongPostponeRole? = nil, run: TrainerRun? = nil, hosted: TrainerWorkout? = nil
    ) -> TrainerDayLine {
        let otherDay = otherDayNote(workout, run: run, hosted: hosted)
        guard workout.kind != .off else {
            let detail = switch postponed {
            case .freed(let postpone): postponedTo(postpone)
            case .movedFrom(let move): TrainerAdjustText.movedTo(move)
            default: otherDay ?? ""
            }
            return TrainerDayLine(title: restTitle, detail: detail, tags: tags(workout, strength: strength, stage: nil, moved: false))
        }
        let pauses = TrainerEngine.plannedPauses(of: workout) > 0
        let moved = postponed?.isMovedHere ?? false
        return TrainerDayLine(
            title: ["\(dayName(workout))", distance(workout.totalMeters), estimate.map(RunTimeText.range)].compactMap { $0 }.joined(separator: " · "),
            detail: otherDay ?? dayDetail(workout, pauses: pauses),
            tags: tags(workout, strength: strength, stage: pauses ? longStage : nil, moved: moved)
        )
    }

    static func otherDayNote(_ workout: TrainerWorkout, run: TrainerRun?, hosted: TrainerWorkout?) -> String? {
        if let hosted {
            return "O \(hostedName(hosted)) de \(TrainerAdjustText.weekdayName(hosted.day)) foi feito aqui"
        }
        guard let run, run.day != workout.day else { return nil }
        var parts = ["Feito \(TrainerAdjustText.preposition(run.day)) \(TrainerAdjustText.weekdayName(run.day))", distance(run.meters)]
        if let onTarget = run.activeOnTarget, let total = run.activeTotal, total > 0, onTarget == total { parts.append(blocksOnTarget) }
        return parts.joined(separator: otherDaySeparator)
    }

    static func otherDayStatus(_ text: String, day: Day) -> String {
        let short = weekdayShort(day)
        guard text.hasSuffix(doneMark) else { return "\(text) \(short)" }
        return "\(text.dropLast(doneMark.count)) \(short)\(doneMark)"
    }

    private static func hostedName(_ workout: TrainerWorkout) -> String {
        switch workout.kind {
        case .vo2max where workout.method != .goalPace: kindName(.vo2max)
        default: dayName(workout).lowercased()
        }
    }

    static func postponedTo(_ postpone: TrainerLongPostpone) -> String {
        "Longão adiado para \(TrainerAdjustText.weekdayName(postpone.to))"
    }

    static func dayName(_ workout: TrainerWorkout) -> String {
        switch workout.kind {
        case .easy where workout.variant == .mediumLong: mediumLongName
        case .easy where workout.variant == .hillSprints: TrainerHillsText.runName
        case .optionalEasy where workout.variant == .fartlek: fartlekName
        case .optionalEasy, .easy: kindName(.easy)
        case .threshold where workout.method == .racePace: racePaceName
        case .vo2max where workout.method == .goalPace: goalPaceLabel
        default: kindName(workout.kind)
        }
    }

    private static func barePace(low: Double?, high: Double?) -> String? {
        paceRange(low: low, high: high)?.replacingOccurrences(of: "/km", with: "")
    }

    static func daySummary(_ workout: TrainerWorkout) -> String? {
        guard workout.kind != .off else { return nil }
        let main = workout.steps.filter(\.isMainWork)
        if let target = mainTarget(workout), !main.isEmpty {
            return groupedBlocks(main).map { "\(blockCount($0.count)) \(distance($0.meters))" }.joined(separator: blockSeparator) + " " + target.pace + "."
        }
        let detail = dayDetail(workout, pauses: TrainerEngine.plannedPauses(of: workout) > 0)
        guard !detail.isEmpty, detail != paceRange(low: workout.paceLow, high: workout.paceHigh) else { return nil }
        return detail + "."
    }

    static func mainNumber(_ workout: TrainerWorkout) -> DSStatItem? {
        let meters = workout.steps.filter(\.isMainWork).reduce(0) { $0 + $1.meters * Double($1.repeats) }
        guard meters > 0, let target = mainTarget(workout) else { return nil }
        return DSStatItem(value: distance(meters), caption: target.caption)
    }

    static func paceNumber(_ workout: TrainerWorkout) -> DSStatItem? {
        let work = workout.steps.filter(\.isMainWork)
        if !work.isEmpty, let target = mainTarget(workout) {
            guard let pace = barePace(low: work.compactMap(\.paceLow).min(), high: work.compactMap(\.paceHigh).max()) else { return nil }
            return DSStatItem(value: pace, caption: PlannedRunPageText.paceCaption(target.caption))
        }
        let steady = workout.steps.filter { $0.kind == .steady }
        let pace = barePace(low: workout.paceLow, high: workout.paceHigh) ?? barePace(low: steady.compactMap(\.paceLow).min(), high: steady.compactMap(\.paceHigh).max())
        return pace.map { DSStatItem(value: $0, caption: TrainerDayScreenConstants.paceLabel) }
    }

    private static func mainTarget(_ workout: TrainerWorkout) -> (pace: String, caption: String)? {
        switch workout.kind {
        case .threshold where workout.method == .racePace: ("no ritmo de prova", "no ritmo de prova")
        case .threshold where workout.variant == .referencePace: ("no ritmo-alvo", "no ritmo-alvo")
        case .threshold: ("no pace de limiar", "no limiar")
        case .vo2max where workout.method == .goalPace: ("no pace da meta", "no pace da meta")
        case .vo2max where workout.variant == .shortReps: ("em tiros curtos", "em tiros curtos")
        case .vo2max where workout.variant == .hills: ("em subida", "em subida")
        case .easy where workout.variant == .hillSprints: ("em subida", "em subida")
        case .vo2max: ("no pace de VO2", "em VO2")
        default: nil
        }
    }

    private static func dayDetail(_ workout: TrainerWorkout, pauses: Bool) -> String {
        let main = workout.steps.filter(\.isMainWork)
        if pauses {
            let split = workout.steps.allSatisfy { $0.kind == .steady || $0.kind == .recovery } && TrainerEngine.blockParts(of: workout).contains { $0.count > 1 }
            let blocks = split
                ? TrainerEngine.blocksSummary(of: workout)
                : pauseBlocks(workout).map { $0.count > 1 ? "\(blockCount($0.count)) \(distance($0.meters))" : distance($0.meters) }.joined(separator: blockSeparator)
            let steady = workout.steps.filter { $0.kind == .steady }
            let pace = barePace(low: steady.compactMap(\.paceLow).min(), high: steady.compactMap(\.paceHigh).max())
            return pace.map { "\(blocks) a \($0)" } ?? blocks
        }
        if (workout.kind == .threshold || workout.kind == .vo2max), !main.isEmpty {
            let blocks = groupedBlocks(main).map { "\(blockCount($0.count)) \(distance($0.meters))" }.joined(separator: blockSeparator)
            return barePace(low: workout.paceLow, high: workout.paceHigh).map { "\(blocks) a \($0)" } ?? blocks
        }
        if workout.kind == .long, let finish = longFinishDetail(workout) { return finish }
        return paceRange(low: workout.paceLow, high: workout.paceHigh) ?? ""
    }

    private static func longFinishDetail(_ workout: TrainerWorkout) -> String? {
        guard workout.steps.allSatisfy({ $0.kind == .steady }), let parts = TrainerEngine.blockParts(of: workout).first, parts.count > 1,
              let first = parts.first, let last = parts.last,
              let easy = barePace(low: first.paceLow, high: first.paceHigh), let fast = barePace(low: last.paceLow, high: last.paceHigh) else { return nil }
        let finishMeters = parts.dropFirst().reduce(0) { $0 + $1.meters }
        let target = last.paceLow.flatMap { low in last.paceHigh.map { pace(((low + $0) / 2).rounded()).replacingOccurrences(of: "/km", with: "") } } ?? fast
        let finish = parts.count > 2 ? "\(distance(finishMeters)) \(progressiveUntil) \(target)" : "\(distance(finishMeters)) a \(fast)"
        return "\(distance(first.meters)) a \(easy)\(blockSeparator)\(finish)"
    }

    private static func groupedBlocks(_ steps: [TrainerStep]) -> [(count: Int, meters: Double)] {
        var groups: [(count: Int, meters: Double)] = []
        for step in steps {
            if let last = groups.last, last.meters == step.meters {
                groups[groups.count - 1].count += step.repeats
            } else {
                groups.append((step.repeats, step.meters))
            }
        }
        return groups
    }

    private static func blockCount(_ count: Int) -> String {
        "\(count) ×"
    }

    private static func pauseBlocks(_ workout: TrainerWorkout) -> [(count: Int, meters: Double)] {
        var sizes: [Double] = []
        var current = 0.0
        for step in workout.steps {
            if step.kind == .recovery, step.restSeconds != nil {
                sizes.append(current)
                current = 0
            } else {
                current += step.meters * Double(step.repeats)
            }
        }
        sizes.append(current)
        var groups: [(count: Int, meters: Double)] = []
        for size in sizes {
            if let last = groups.last, last.meters == size {
                groups[groups.count - 1].count += 1
            } else {
                groups.append((1, size))
            }
        }
        return groups
    }

    private static func tags(_ workout: TrainerWorkout, strength: [TrainerStrengthLine], stage: Int?, moved: Bool) -> [TrainerDayTag] {
        var result: [TrainerDayTag] = []
        if workout.kind == .optionalEasy { result.append(TrainerDayTag(text: optionalTag, style: .plain)) }
        if let closing = workout.steps.first(where: { $0.kind == .work && $0.method == .repetition }) {
            result.append(TrainerDayTag(text: "+ \(closing.repeats) × \(distance(closing.meters))", style: .plain))
        }
        if let stage { result.append(TrainerDayTag(text: "etapa \(stage) de \(TrainerEngine.longStageCount)", style: .plain)) }
        if moved {
            result.append(TrainerDayTag(text: postponedTag, style: .attention))
        } else if workout.edited, workout.kind != .off {
            result.append(TrainerDayTag(text: editedStatus, style: .plain))
        }
        result.append(contentsOf: strength.map { TrainerDayTag(text: strengthTag($0), style: .strength) })
        return result
    }
}
