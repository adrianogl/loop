import FITReader
import WorkoutAnalysis

private typealias C = DetailedKilometersConstants

public extension DetailedAnalysis {
    func kilometers(paces: TrainerPaces?) -> [DetailedKilometer] {
        let spans = blockSpans(work?.blocks ?? [])
        let reference = work?.paceSeconds ?? current.pace
        let mainZone = reference.flatMap { pace in paces.map { TrainerZones.zone(forPace: pace, paces: $0) } } ?? defaultZone
        let breaks = Set(spans.filter { $0.kind == .recovery }.compactMap { span in
            splits.max { overlap(span, $0) < overlap(span, $1) }.flatMap { overlap(span, $0) > 0 ? $0.km : nil }
        })
        return splits.map { split in
            let segment = spans
                .filter { $0.kind != .recovery && overlap($0, split) > 0 }
                .max { overlap($0, split) < overlap($1, split) }?.kind.segment
            let isSlow = split.paceSeconds - (reference ?? split.paceSeconds) >= C.breakSlowdownSeconds
            return DetailedKilometer(
                split: split, segment: segment, zone: segment == .warmup || segment == .cooldown ? TrainerZonesConstants.easy : mainZone,
                hasBreak: segment == .work && isSlow && breaks.contains(split.km),
                isClimb: split.climb > split.descent && split.paceSeconds - split.levelPace >= C.climbEffectSeconds
            )
        }
    }

    private var defaultZone: Int {
        switch kind {
        case .easy, .long: TrainerZonesConstants.easy
        case .race: TrainerZonesConstants.marathon
        case .tempo: TrainerZonesConstants.threshold
        case .intervals: TrainerZonesConstants.fast
        }
    }
}

private struct BlockSpan {
    let kind: BlockKind
    let start: Double
    let end: Double
}

private func blockSpans(_ blocks: [WorkoutBlock]) -> [BlockSpan] {
    blocks.compactMap { block in
        guard let first = block.laps.first, let last = block.laps.last else { return nil }
        return BlockSpan(kind: block.kind, start: first.startOffset, end: last.startOffset + last.timerSeconds)
    }
}

private func overlap(_ span: BlockSpan, _ split: DetailedSplit) -> Double {
    min(span.end, split.endSeconds) - max(span.start, split.startSeconds)
}

private extension BlockKind {
    var segment: DetailedSegment? {
        switch self {
        case .warmup: .warmup
        case .active: .work
        case .cooldown: .cooldown
        case .recovery: nil
        }
    }
}
