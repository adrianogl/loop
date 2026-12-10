import TrainingCore

public func predictionSeries(distance: Double, efforts: [Effort], from: Day, to: Day) -> [(Day, Double)] {
    guard from <= to else { return [] }
    return predictions(distance: distance, efforts: efforts, on: (0...from.days(until: to)).map { from.adding(days: $0) })
}

public func predictions(distance: Double, efforts: [Effort], on days: [Day]) -> [(Day, Double)] {
    let candidates = efforts.enumerated().compactMap { predictionCandidate($0.element, index: $0.offset, target: distance) }
    var windows = Dictionary(grouping: candidates, by: \.effort.kind).map { kind, group in
        (kind: kind, window: PredictionKindWindow(candidates: group.sorted { ($0.effort.day, $0.index) < ($1.effort.day, $1.index) }))
    }
    var series: [(Day, Double)] = []
    for day in days.sorted() {
        var best: [Effort] = []
        for position in windows.indices {
            let found = windows[position].kind == .race
                ? windows[position].window.firstReplacing(on: day, target: distance)
                : windows[position].window.minimum(on: day)
            if let found { best.append(found) }
        }
        if let seconds = weightedPrediction(best, target: distance, on: day) { series.append((day, seconds)) }
    }
    return series
}

private func predictionCandidate(_ effort: Effort, index: Int, target: Double) -> PredictionCandidate? {
    guard effort.distance > 0, effort.seconds > 0 else { return nil }
    let endurance = RaceConstants.distanceWeightFactors.first { target >= $0.minimumMeters }?.factors[effort.kind] ?? 1
    guard (RaceConstants.kindWeight[effort.kind] ?? 0) * endurance > 0 else { return nil }
    return PredictionCandidate(
        effort: effort,
        index: index,
        predicted: riegel(seconds: effort.seconds, from: effort.distance, to: target),
        window: effort.kind == .race ? RaceConstants.raceEffortWindowDays : RaceConstants.effortWindowDays
    )
}

private func weightedPrediction(_ best: [Effort], target: Double, on day: Day) -> Double? {
    var weighted = 0.0
    var totalWeight = 0.0
    for effort in best.sorted(by: { ($1.day, $0.kind.rawValue) < ($0.day, $1.kind.rawValue) }) {
        guard let weight = predictionWeight(effort, on: day, target: target) else { continue }
        weighted += weight * riegel(seconds: effort.seconds, from: effort.distance, to: target)
        totalWeight += weight
    }
    return totalWeight > 0 ? weighted / totalWeight : nil
}

private func isActive(_ candidate: PredictionCandidate, on day: Day) -> Bool {
    Double(candidate.effort.day.days(until: day)) < candidate.window
}

private func ranksBefore(_ lhs: PredictionCandidate, _ rhs: PredictionCandidate) -> Bool {
    if lhs.predicted != rhs.predicted { return lhs.predicted < rhs.predicted }
    if lhs.effort.day != rhs.effort.day { return lhs.effort.day > rhs.effort.day }
    return lhs.index < rhs.index
}

extension PredictionKindWindow {
    mutating func minimum(on day: Day) -> Effort? {
        while next < candidates.count, candidates[next].effort.day <= day {
            let candidate = candidates[next]
            while queue.count > head, ranksBefore(candidate, queue[queue.count - 1]) { queue.removeLast() }
            queue.append(candidate)
            next += 1
        }
        while head < queue.count, !isActive(queue[head], on: day) { head += 1 }
        if head > PredictionSeriesConstants.queueCompactionThreshold, head * 2 > queue.count {
            queue.removeFirst(head)
            head = 0
        }
        return head < queue.count ? queue[head].effort : nil
    }

    mutating func firstReplacing(on day: Day, target: Double) -> Effort? {
        while next < candidates.count, candidates[next].effort.day <= day { next += 1 }
        while oldest < next, !isActive(candidates[oldest], on: day) { oldest += 1 }
        var best: PredictionCandidate?
        for candidate in candidates[oldest..<next].sorted(by: { $0.index < $1.index }) {
            if let current = best,
               !replaces(candidate.effort, predicted: candidate.predicted, current: current.effort, currentPredicted: current.predicted, target: target) {
                continue
            }
            best = candidate
        }
        return best?.effort
    }
}
