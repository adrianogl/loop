import LoopCore

public func predictionSeries(distance: Double, efforts: [Effort], from: Day, to: Day) -> [(Day, Double)] {
    guard from <= to else { return [] }
    return predictions(distance: distance, efforts: efforts, on: (0...from.days(until: to)).map { from.adding(days: $0) })
}

public func predictions(distance: Double, efforts: [Effort], on days: [Day]) -> [(Day, Double)] {
    predictionSteps(distance: distance, efforts: efforts, on: days).map { ($0.day, $0.seconds) }
}

func predictionSteps(distance: Double, efforts: [Effort], on days: [Day]) -> [PredictionStep] {
    let candidates = efforts.enumerated().compactMap { predictionCandidate($0.element, index: $0.offset, target: distance) }
    var windows = Dictionary(grouping: candidates, by: \.effort.kind).map { kind, group in
        (kind: kind, window: PredictionKindWindow(candidates: group.sorted { ($0.effort.start, $0.index) < ($1.effort.start, $1.index) }))
    }
    var steps: [PredictionStep] = []
    for day in days.sorted() {
        var best: [Effort] = []
        for position in windows.indices {
            let found = windows[position].kind == .race
                ? windows[position].window.firstReplacing(on: day, target: distance)
                : windows[position].window.minimum(on: day)
            if let found { best.append(found) }
        }
        best.sort { ($1.day, $0.kind.rawValue) < ($0.day, $1.kind.rawValue) }
        if let seconds = blendedPrediction(best, target: distance, on: day) { steps.append(PredictionStep(day: day, seconds: seconds, best: best)) }
    }
    return steps
}

private func predictionCandidate(_ effort: Effort, index: Int, target: Double) -> PredictionCandidate? {
    guard effort.distance > 0, effort.seconds > 0 else { return nil }
    let endurance = RaceConstants.distanceWeightFactors.first { target >= $0.minimumMeters }?.factors[effort.kind] ?? 1
    guard (RaceConstants.kindWeight[effort.kind] ?? 0) * endurance > 0 else { return nil }
    return PredictionCandidate(
        effort: effort,
        index: index,
        predicted: raceEquivalent(seconds: effort.seconds, from: effort.distance, to: target),
        window: effort.kind == .race ? RaceConstants.raceEffortWindowDays : RaceConstants.effortWindowDays
    )
}

private func isActive(_ candidate: PredictionCandidate, on day: Day) -> Bool {
    candidate.effort.isActive(on: day) && Double(candidate.effort.day.days(until: day)) < candidate.window
}

private func ranksBefore(_ lhs: PredictionCandidate, _ rhs: PredictionCandidate) -> Bool {
    if lhs.predicted != rhs.predicted { return lhs.predicted < rhs.predicted }
    if lhs.effort.day != rhs.effort.day { return lhs.effort.day > rhs.effort.day }
    return lhs.index < rhs.index
}

extension PredictionKindWindow {
    mutating func minimum(on day: Day) -> Effort? {
        while next < candidates.count, candidates[next].effort.start <= day {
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
        while next < candidates.count, candidates[next].effort.start <= day { next += 1 }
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
