import FITReader

private typealias C = BlockRoleConstants

func plannedMeters(_ block: WorkoutBlock) -> Double {
    guard let step = block.prescribed else { return block.distance }
    switch (step.duration, step.target) {
    case let (.distance(meters), _) where meters > 0:
        return meters
    case let (.time(seconds), .speed(low, high)) where seconds > 0 && low + high > 0:
        return seconds * (high > 0 && low > 0 ? (low + high) / 2 : max(low, high))
    default:
        return block.distance
    }
}

private func sizeUnknown(_ block: WorkoutBlock) -> Bool {
    guard block.status == .notExecuted || block.status == .incomplete else { return false }
    if case let .distance(meters)? = block.prescribed?.duration, meters > 0 { return false }
    if case .time? = block.prescribed?.duration, case .speed? = block.prescribed?.target { return false }
    return true
}

public func minorBlockIndices(_ blocks: [WorkoutBlock]) -> Set<Int> {
    let active = blocks.indices.filter { blocks[$0].kind == .active }
    guard let longestIndex = active.max(by: { plannedMeters(blocks[$0]) < plannedMeters(blocks[$1]) }) else { return [] }
    let longest = plannedMeters(blocks[longestIndex])
    let minor = active.filter { index in
        if sizeUnknown(blocks[index]) { return false }
        let meters = plannedMeters(blocks[index])
        if meters <= C.shortRepMaxMeters { return true }
        return meters < longest * C.minorShareOfLongest && !isFaster(blocks[index], than: blocks[longestIndex])
    }
    return minor.count == active.count ? [] : Set(minor)
}

private func isFaster(_ block: WorkoutBlock, than other: WorkoutBlock) -> Bool {
    guard case let .speed(_, high)? = block.prescribed?.target, case let .speed(_, otherHigh)? = other.prescribed?.target else { return false }
    return high > otherHigh
}

public func blockTarget(_ blocks: [WorkoutBlock]) -> BlockTarget? {
    let minor = minorBlockIndices(blocks)
    let active = blocks.indices.filter { blocks[$0].kind == .active && !minor.contains($0) }.map { blocks[$0] }
    let countsUnmeasured = active.contains(where: isUnmeasuredUndone)
    let main = active.filter { countsUnmeasured || $0.status != .noTarget }
    guard !main.isEmpty else { return nil }
    let onTarget = main.filter { isOnTarget($0) || $0.status == .noTarget }
    let meters = main.reduce(0) { $0 + plannedMeters($1) }
    let onMeters = onTarget.reduce(0) { $0 + plannedMeters($1) }
    return BlockTarget(onTarget: onTarget.count, total: main.count, onTargetMeters: onMeters, meters: meters)
}

public func blocksOffTarget(onTarget: Int?, total: Int?, onTargetMeters: Double?, meters: Double?) -> Bool {
    if let onTargetMeters, let meters, meters > 0 { return onTargetMeters / meters < C.mainOnTargetShare }
    guard let onTarget, let total else { return false }
    return onTarget < total
}

private func isUnmeasuredUndone(_ block: WorkoutBlock) -> Bool {
    guard block.status == .notExecuted || block.status == .incomplete else { return false }
    guard let step = block.prescribed else { return true }
    if case .open = step.target { return true }
    return false
}

public func effortRepIndices(_ blocks: [WorkoutBlock]) -> Set<Int> {
    let candidates = blocks.indices.filter { index in
        let block = blocks[index]
        return block.kind == .active && !block.strides && block.prescribed?.target == .open
    }
    let byStep = Dictionary(grouping: candidates) { blocks[$0].prescribed?.index }
    return Set(byStep.values.filter { reps in
        let done = reps.map { blocks[$0] }.filter { $0.status != .notExecuted }
        guard reps.count > 1, let step = done.first?.prescribed else { return false }
        return isShortRep(step, seconds: done.reduce(0) { $0 + $1.seconds }, meters: done.reduce(0) { $0 + $1.distance }, reps: done.count)
    }.joined())
}

func isShortRep(_ step: PrescribedStep, seconds: Double, meters: Double, reps: Int) -> Bool {
    guard reps > 0, seconds > 0 else { return false }
    let full: Double = switch step.duration {
    case let .time(prescribed): prescribed
    case let .distance(prescribed): meters > 0 ? seconds / meters * prescribed : .infinity
    case .open, .repeatSteps: seconds / Double(reps)
    }
    return full < C.heartRateMinimumSeconds
}

private func isOnTarget(_ block: WorkoutBlock) -> Bool {
    block.status == .inTarget || block.status == .faster
}

func fasterCredit(_ block: WorkoutBlock) -> Double {
    guard case let .speed(_, high)? = block.prescribed?.target, high > 0, let speed = block.avgSpeed, speed > 0 else { return 1 }
    let excess = speed / high - 1
    guard excess > C.fasterTolerance else { return 1 }
    return max(0, 1 - (excess - C.fasterTolerance) / (C.fasterZeroCredit - C.fasterTolerance))
}

public func meetsTarget(_ block: WorkoutBlock) -> Bool {
    block.status == .inTarget || isFasterWithinTolerance(block)
}

public func isFasterWithinTolerance(_ block: WorkoutBlock) -> Bool {
    block.status == .faster && fasterCredit(block) == 1
}
