import Storage

private typealias C = BlockFormatConstants

public func isHeartRateComparable(_ first: ActivityRecord, _ second: ActivityRecord) -> Bool {
    switch (blockWork(first), blockWork(second)) {
    case (nil, nil): true
    case let (first?, second?): isHeartRateComparable(first.blocks, second.blocks)
    default: false
    }
}

public func isHeartRateComparable(_ first: [WorkoutBlock], _ second: [WorkoutBlock]) -> Bool {
    guard let first = blockFormat(first), let second = blockFormat(second),
          first.pauseSeconds > 0 || second.pauseSeconds > 0,
          min(first.meters, second.meters) < C.steadyBlockMeters
    else { return true }
    return max(first.meters, second.meters) / min(first.meters, second.meters) <= C.maximumSizeRatio
        && abs(first.pauseSeconds - second.pauseSeconds) <= C.pauseToleranceSeconds
}

private func blockFormat(_ blocks: [WorkoutBlock]) -> BlockFormat? {
    let active = blocks.indices.filter { index in
        let block = blocks[index]
        return block.kind == .active && !block.strides && block.prescribed != nil && block.distance >= C.minimumBlockMeters
    }
    guard let first = active.first, let last = active.last else { return nil }
    let sizes = active.map { prescribedMeters(blocks[$0]) }
    let pauses = blocks[first...last].filter { $0.kind == .recovery }.map(pauseSeconds)
    return BlockFormat(
        meters: sizes.reduce(0) { $0 + $1 * $1 } / sizes.reduce(0, +),
        pauseSeconds: active.count > 1 ? pauses.reduce(0, +) / Double(active.count - 1) : 0
    )
}

private func prescribedMeters(_ block: WorkoutBlock) -> Double {
    if case let .distance(meters)? = block.prescribed?.duration, meters > 0 { return meters }
    return block.distance
}

private func pauseSeconds(_ block: WorkoutBlock) -> Double {
    if case let .time(seconds)? = block.prescribed?.duration { return seconds }
    return block.seconds
}
