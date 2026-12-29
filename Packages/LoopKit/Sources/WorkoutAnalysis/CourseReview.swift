import FITReader

public func courseTargets(_ blocks: [WorkoutBlock], adjustment: CourseAdjustment) -> [Int: CourseTarget] {
    var result: [Int: CourseTarget] = [:]
    var position = 0.0
    for (index, block) in blocks.enumerated() {
        guard let step = block.prescribed, case let .distance(meters) = step.duration, meters > 0 else { continue }
        let middle = position + meters / 2
        position += meters
        if let target = adjustment.targets.first(where: { $0.startMeters <= middle && middle < $0.endMeters }) {
            result[index] = target
        }
    }
    return result
}

public func reviewCourse(_ blocks: [WorkoutBlock], adjustment: CourseAdjustment) -> CourseReview {
    let rows = courseTargets(blocks, adjustment: adjustment).sorted { $0.key < $1.key }.compactMap { position, target -> CourseReviewRow? in
        let block = blocks[position]
        guard case let .speed(low, high) = block.prescribed?.target else { return nil }
        return CourseReviewRow(
            position: position, target: target,
            fastest: high > 0 ? AnalysisConstants.metersPerKilometer / high : nil,
            slowest: low > 0 ? AnalysisConstants.metersPerKilometer / low : nil,
            pace: block.avgSpeed.flatMap { $0 > 0 ? AnalysisConstants.metersPerKilometer / $0 : nil },
            status: block.status
        )
    }
    let executed = rows.filter { $0.status != .notExecuted }
    let highlight = executed
        .filter { $0.target.terrain == .climb && $0.pace != nil && $0.fastest != nil && $0.slowest != nil }
        .max { $0.target.paceShift < $1.target.paceShift }
    return CourseReview(rows: rows, inTarget: executed.filter { $0.status == .inTarget }.count, total: executed.count, highlight: highlight)
}

func courseForgiven(_ blocks: [WorkoutBlock], adjustment: CourseAdjustment?) -> Set<Int> {
    guard let adjustment else { return [] }
    return Set(courseTargets(blocks, adjustment: adjustment).filter { $0.value.terrain == .descent && blocks[$0.key].status == .faster }.keys)
}

func courseDescentFaster(_ blocks: [WorkoutBlock], adjustment: CourseAdjustment?) -> [Finding] {
    guard let adjustment else { return [] }
    let targets = courseTargets(blocks, adjustment: adjustment)
    let descents = targets.filter { $0.value.terrain == .descent }.sorted { $0.key < $1.key }
    let legStarts = Dictionary(grouping: adjustment.targets, by: \.lap).compactMapValues { $0.map(\.startMeters).min() }
    var ordinals: [Int: Int] = [:]
    var seen: [Int: Int] = [:]
    for (position, target) in descents {
        seen[target.lap, default: 0] += 1
        ordinals[position] = seen[target.lap]
    }
    return descents.compactMap { position, target in
        let block = blocks[position]
        guard block.status == .faster, let speed = block.avgSpeed, speed > 0, let ordinal = ordinals[position] else { return nil }
        var facts = [
            FindingFact.pace: AnalysisConstants.metersPerKilometer / speed,
            FindingFact.ordinal: Double(ordinal),
        ]
        if let leg = target.leg {
            facts[FindingFact.courseLeg] = leg.fact
        } else {
            facts[FindingFact.lap] = Double(target.lap + 1)
        }
        if case let .speed(low, high) = block.prescribed?.target {
            facts[FindingFact.targetLow] = low > 0 ? low : nil
            facts[FindingFact.targetHigh] = high > 0 ? high : nil
        }
        let next = descents.first { sameDescentOnNextLap(target, $0.value, legStarts: legStarts) }
        if target.leg == nil, let next, let nextSpeed = blocks[next.key].avgSpeed, nextSpeed > 0, blocks[next.key].status != .faster {
            facts[FindingFact.nextLapPace] = AnalysisConstants.metersPerKilometer / nextSpeed
            facts[FindingFact.nextCourseLeg] = next.value.leg?.fact
        }
        return Finding(group: .attention, kind: .courseDescentFaster, blockOrdinal: position, facts: facts)
    }
}

private func sameDescentOnNextLap(_ target: CourseTarget, _ next: CourseTarget, legStarts: [Int: Double]) -> Bool {
    guard next.lap == target.lap + 1, target.leg != .back, next.leg != .back,
          let start = legStarts[target.lap], let nextStart = legStarts[next.lap] else { return false }
    let offset = (next.startMeters - nextStart) - (target.startMeters - start)
    return abs(offset) <= AnalysisConstants.sameDescentMeters && abs(next.grade - target.grade) <= AnalysisConstants.sameDescentGrade
}
