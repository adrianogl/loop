import Foundation

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineReasonText

extension TrainerEngine {
    public static func reason(for workout: TrainerWorkout, manualPaces: Set<TrainerPaceKind> = []) -> TrainerReason? {
        guard workout.kind != .off else { return nil }
        let base = switch workout.kind {
        case .threshold: thresholdReason(workout, manualPaces: manualPaces)
        case .vo2max: vo2Reason(workout, manualPaces: manualPaces)
        case .long: longReason(workout, manualPaces: manualPaces)
        case .race: T.race
        case .optionalEasy where workout.variant == .fartlek: T.fartlek(fartlekSize(workout))
        default: easyReason(workout, manualPaces: manualPaces)
        }
        guard let context = workout.context, !context.isEmpty else { return base }
        return TrainerReason(purpose: base.purpose, format: "\(context) \(base.format)", pace: base.pace)
    }

    private static func mainBlocks(_ workout: TrainerWorkout) -> [TrainerQualityBlock] {
        workout.steps.filter(\.isMainWork).map { TrainerQualityBlock(repeats: $0.repeats, meters: $0.meters) }
    }

    private static func mainRests(_ workout: TrainerWorkout) -> [Double] {
        guard let first = workout.steps.firstIndex(where: \.isMainWork) else { return [] }
        let isShortReps = workout.variant == .shortReps
        return workout.steps.indices[first...].compactMap { index in
            let step = workout.steps[index]
            let opensClosing = index + 1 < workout.steps.count && workout.steps[index + 1].kind == .work && workout.steps[index + 1].method == .repetition
            return step.kind == .recovery && step.isMovingPause == isShortReps && !opensClosing ? step.restSeconds : nil
        }
    }

    private static func mainPaces(_ workout: TrainerWorkout) -> [Double] {
        workout.steps.filter(\.isMainWork).compactMap { step in step.paceLow.flatMap { low in step.paceHigh.map { (low + $0) / 2 } } }
    }

    private static func mainRest(_ workout: TrainerWorkout) -> Double? { mainRests(workout).first }

    private static func closing(_ workout: TrainerWorkout) -> TrainerReasonClosing? {
        guard let index = workout.steps.firstIndex(where: { $0.kind == .work && $0.method == .repetition }) else { return nil }
        let step = workout.steps[index]
        let main = workout.steps.first(where: \.isMainWork)
        let faster = main?.paceLow.flatMap { pace in step.paceLow.map { pace - $0 } }
        return TrainerReasonClosing(
            block: TrainerQualityBlock(repeats: step.repeats, meters: step.meters),
            restSeconds: workout.steps[index...].first { $0.kind == .recovery }?.restSeconds,
            fasterSeconds: faster.flatMap { $0 > 0 ? $0 : nil }
        )
    }

    private static func mainSeconds(_ workout: TrainerWorkout) -> Double? {
        workout.steps.first(where: \.isMainWork).flatMap { step in step.paceLow.map { $0 * step.meters / C.metersPerKilometer } }
    }

    private static func fartlekSize(_ workout: TrainerWorkout) -> TrainerQualityBlock {
        mainBlocks(workout).first ?? TrainerQualityBlock(repeats: C.fartlekRepeats, meters: C.fartlekMeters)
    }

    private static func thresholdReason(_ workout: TrainerWorkout, manualPaces: Set<TrainerPaceKind>) -> TrainerReason {
        let blocks = mainBlocks(workout)
        let rest = mainRest(workout)
        if workout.variant == .referencePace { return T.referencePace(blocks, rest: rest) }
        if workout.method == .racePace { return T.racePace(blocks, rest: rest) }
        let format = switch workout.variant {
        case .progressiveThreshold?: T.progressiveThreshold(blocks, rest: rest)
        default: T.threshold(blocks, rests: mainRests(workout))
        }
        let isFractioned = rest != nil && blocks.allSatisfy { $0.meters <= C.thresholdFractionedMeters }
        return TrainerReason(
            purpose: T.thresholdPurpose, format: format,
            pace: T.thresholdPace(isManual: manualPaces.contains(.threshold), isFractioned: isFractioned, blockPaces: mainPaces(workout))
        )
    }

    private static func vo2Reason(_ workout: TrainerWorkout, manualPaces: Set<TrainerPaceKind>) -> TrainerReason {
        let blocks = mainBlocks(workout)
        let rest = mainRest(workout)
        if workout.method == .goalPace {
            let isLongRace = workout.steps.first(where: \.isMainWork)?.zone == TrainerZonesConstants.marathon
            return T.goalPace(blocks, rest: rest, pace: mainPaces(workout).first, isLongRace: isLongRace)
        }
        if workout.variant == .hills { return T.hills(blocks) }
        let isManual = manualPaces.contains(.vo2max)
        if workout.variant == .shortReps { return T.shortReps(blocks, rest: rest, isManual: isManual) }
        return T.vo2(
            blocks, rests: mainRests(workout), workSeconds: mainSeconds(workout), hasStrides: workout.steps.contains(where: \.isStrides),
            closing: closing(workout), isManual: isManual
        )
    }

    private static func easyReason(_ workout: TrainerWorkout, manualPaces: Set<TrainerPaceKind>) -> TrainerReason {
        let pace = T.easyPace(isManual: manualPaces.contains(.easy))
        switch workout.variant {
        case .mediumLong?: return TrainerReason(purpose: T.mediumLongPurpose, format: T.mediumLongFormat, pace: pace)
        case .strides?: return TrainerReason(purpose: T.easyPurpose, format: T.easyStridesFormat, pace: "\(pace) \(T.stridesPace)")
        case .hillSprints?: return TrainerReason(purpose: T.easyPurpose, format: T.hillRunFormat, pace: "\(pace) \(T.hillRunPace)")
        default: break
        }
        guard workout.kind == .optionalEasy else { return TrainerReason(purpose: T.easyPurpose, format: T.easyFormat, pace: pace) }
        return TrainerReason(purpose: T.optionalPurpose, format: T.optionalFormat, pace: pace)
    }

    private static func longReason(_ workout: TrainerWorkout, manualPaces: Set<TrainerPaceKind>) -> TrainerReason {
        let easy = T.longPace(isManual: manualPaces.contains(.long))
        let pauses = plannedPauses(of: workout)
        if pauses > 0 {
            return TrainerReason(
                purpose: T.longPurpose, format: T.longBlocks(count: pauses + 1, rest: workout.steps.compactMap(\.restSeconds).first), pace: T.longEasyPace(isManual: manualPaces.contains(.long))
            )
        }
        let strong = workout.steps.dropFirst().filter { $0.kind == .steady && $0.zone == TrainerZonesConstants.marathon }
        let strongMeters = strong.reduce(0) { $0 + $1.meters * Double($1.repeats) }
        if workout.variant == .racePaceLong {
            return TrainerReason(purpose: T.longRacePurpose, format: T.longRace(mainBlocks(workout)), pace: "\(easy) \(T.longRacePace)")
        }
        if workout.variant == .marathonBlocksLong {
            return TrainerReason(purpose: T.longMarathonPurpose, format: T.longMarathonBlocks(mainBlocks(workout)), pace: "\(easy) \(T.longMarathonPace)")
        }
        guard strongMeters > 0 else { return TrainerReason(purpose: T.longPurpose, format: T.longSteady, pace: T.longEasyPace(isManual: manualPaces.contains(.long))) }
        let isGoal = workout.variant == nil
        let isProgressive = isGoal || workout.variant == .progressiveLong
        return TrainerReason(
            purpose: T.longStrongPurpose, format: T.longStrong(meters: strongMeters, isProgressive: isProgressive),
            pace: "\(easy) \(isGoal ? T.longGoalPace : T.longStrongPace)"
        )
    }
}
