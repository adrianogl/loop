import FITReader

private typealias C = CadenceLockConstants

func withoutCadenceLock(_ samples: [FITSample], blocks: [WorkoutBlock]) -> [FITSample] {
    let spans = activeSpans(blocks).filter { !$0.block.strides && ($0.block.avgSpeed ?? 0) > 0 }
    guard spans.count > 1 else { return samples }
    let indices = spans.map { span in
        samples.indices.filter {
            samples[$0].heartRate != nil && samples[$0].t >= span.range.lowerBound && samples[$0].t < span.range.upperBound
        }
    }
    let peaks = indices.map { $0.compactMap { samples[$0].heartRate }.max() }
    var cleaned = samples
    for position in spans.indices {
        let isComparable = { (other: Int) in peaks[other] != nil && isSameEffort(spans[other].block, spans[position].block) }
        let neighbors = [spans[..<position].indices.last(where: isComparable), spans[(position + 1)...].indices.first(where: isComparable)]
        guard let neighborPeak = neighbors.compactMap({ $0 }).compactMap({ peaks[$0] }).max() else { continue }
        let block = indices[position]
        for stretch in stretches(block, where: { (samples[$0].heartRate ?? 0) >= neighborPeak + C.neighborMargin })
        where followsCadence(samples, stretch: block[stretch]) && jumps(samples, block: block, stretch: stretch) {
            for index in block[stretch] { cleaned[index].heartRate = nil }
        }
    }
    return cleaned
}

private func isSameEffort(_ first: WorkoutBlock, _ second: WorkoutBlock) -> Bool {
    guard let firstSpeed = first.avgSpeed, let secondSpeed = second.avgSpeed, secondSpeed > 0, second.distance > 0 else { return false }
    return abs(first.distance / second.distance - 1) <= C.sameDistanceShare && abs(firstSpeed / secondSpeed - 1) <= C.sameSpeedShare
}

private func stretches(_ indices: [Int], where matches: (Int) -> Bool) -> [Range<Int>] {
    var result: [Range<Int>] = []
    var start: Int?
    for position in indices.indices {
        if matches(indices[position]) {
            start = start ?? position
        } else if let first = start {
            result.append(first..<position)
            start = nil
        }
    }
    if let first = start { result.append(first..<indices.endIndex) }
    return result
}

private func followsCadence(_ samples: [FITSample], stretch: ArraySlice<Int>) -> Bool {
    let block = Array(stretch)
    let locked = stretches(block) { index in
        guard let heartRate = samples[index].heartRate, let cadence = samples[index].cadence else { return false }
        return abs(Double(heartRate) - cadence) <= C.cadenceTolerance
    }
    let share = Double(locked.reduce(0) { $0 + $1.count }) / Double(block.count)
    return share >= C.minimumLockedShare
        && locked.contains { samples[block[$0.upperBound - 1]].t - samples[block[$0.lowerBound]].t >= C.minimumSeconds }
}

private func jumps(_ samples: [FITSample], block: [Int], stretch: Range<Int>) -> Bool {
    let first = samples[block[stretch.lowerBound]]
    let last = samples[block[stretch.upperBound - 1]]
    let before = block[..<stretch.lowerBound].map { samples[$0] }.filter { first.t - $0.t <= C.jumpSeconds }
    let after = block[stretch.upperBound...].map { samples[$0] }.filter { $0.t - last.t <= C.jumpSeconds }
    return before.contains { (first.heartRate ?? 0) - ($0.heartRate ?? 0) >= C.jump }
        || after.contains { (last.heartRate ?? 0) - ($0.heartRate ?? 0) >= C.jump }
}
