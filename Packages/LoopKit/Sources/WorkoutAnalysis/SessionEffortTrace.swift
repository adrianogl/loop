import FITReader

private typealias C = SessionEffortReviewConstants

func clipped(_ slices: [SessionEffortSlice], from: Double, to: Double) -> [SessionEffortSlice] {
    slices.compactMap { slice in
        let start = max(slice.start, from)
        let end = min(slice.start + slice.seconds, to)
        guard end > start, slice.seconds > 0 else { return nil }
        return part(slice, from: (start - slice.start) / slice.seconds, to: (end - slice.start) / slice.seconds)
    }
}

func covering(_ slices: [SessionEffortSlice], from: Double, to: Double) -> [SessionEffortSlice] {
    slices.compactMap { slice in
        guard slice.meters > 0 else { return slice.distance >= from && slice.distance < to ? slice : nil }
        let start = max(slice.distance, from)
        let end = min(slice.distance + slice.meters, to)
        guard end > start else { return nil }
        return part(slice, from: (start - slice.distance) / slice.meters, to: (end - slice.distance) / slice.meters)
    }
}

func paceTrace(_ slices: [SessionEffortSlice], origin: Double) -> [SessionEffortPoint] {
    guard let first = slices.first, let last = slices.last else { return [] }
    let from = first.distance
    let to = last.distance + last.meters
    let window = C.paceWindowMeters
    guard to - from >= window else { return [] }
    let steps = Int(((to - from - window) / C.paceStepMeters).rounded(.down))
    let starts = (0...steps).map { from + Double($0) * C.paceStepMeters }
    var lower = 0
    let points = starts.compactMap { opening -> SessionEffortPoint? in
        while lower < slices.count - 1, slices[lower].distance + slices[lower].meters <= opening { lower += 1 }
        let upper = slices[lower...].firstIndex { $0.distance >= opening + window } ?? slices.count
        let inside = covering(Array(slices[lower..<upper]), from: opening, to: opening + window)
        guard let value = pace(inside) else { return nil }
        let middle = covering(inside, from: opening + window / 2, to: opening + window).first?.x ?? start(inside, origin: 0)
        return SessionEffortPoint(x: middle - origin, value: value)
    }
    guard let opening = points.first, let closing = points.last else { return [] }
    return [SessionEffortPoint(x: start(slices, origin: origin), value: opening.value)] + points
        + [SessionEffortPoint(x: end(slices, origin: origin), value: closing.value)]
}

func kilometerMarks(_ slices: [SessionEffortSlice], origin: Double) -> [SessionEffortMark] {
    guard let first = slices.first, let last = slices.last else { return [] }
    let kilometer = AnalysisConstants.metersPerKilometer
    let total = last.distance + last.meters - first.distance
    let count = Int((total / kilometer).rounded(.up))
    return (0..<count).compactMap { index in
        let opening = first.distance + Double(index) * kilometer
        let meters = min(kilometer, total - Double(index) * kilometer)
        let inside = covering(slices, from: opening, to: opening + meters)
        guard meters >= AnalysisConstants.minimumPartialSplit, let value = pace(inside) else { return nil }
        return SessionEffortMark(
            kind: meters < kilometer - C.wholeKilometerTolerance ? .lastPart : .kilometer, ordinal: index + 1, meters: meters,
            from: start(inside, origin: origin), to: end(inside, origin: origin), paceSeconds: value, heartRate: meanHeartRate(inside)
        )
    }
}

func lapMarks(_ main: SessionEffortBlock, slices: [SessionEffortSlice], origin: Double) -> [SessionEffortMark]? {
    let laps = main.block.laps
    let kilometer = AnalysisConstants.metersPerKilometer
    guard laps.count > 1, laps.dropLast().allSatisfy({ abs($0.distance - kilometer) < C.wholeKilometerTolerance }),
          let last = laps.last, last.distance < kilometer + C.wholeKilometerTolerance else { return nil }
    return laps.enumerated().compactMap { index, lap in
        let inside = clipped(slices, from: lap.startOffset, to: index + 1 < laps.count ? laps[index + 1].startOffset : main.end)
        guard lap.distance >= AnalysisConstants.minimumPartialSplit, lap.timerSeconds > 0, !inside.isEmpty else { return nil }
        return SessionEffortMark(
            kind: lap.distance < kilometer - C.wholeKilometerTolerance ? .lastPart : .kilometer, ordinal: index + 1, meters: lap.distance,
            from: start(inside, origin: origin), to: end(inside, origin: origin),
            paceSeconds: lap.timerSeconds / lap.distance * kilometer, heartRate: lap.avgHeartRate ?? meanHeartRate(inside)
        )
    }
}

func blockTrace(_ main: SessionEffortBlock, slices: [SessionEffortSlice], origin: Double) -> [SessionEffortPoint] {
    if main.block.distance >= C.paceTraceMinimumMeters {
        let points = paceTrace(slices, origin: origin)
        if !points.isEmpty { return points }
    }
    return [
        SessionEffortPoint(x: start(slices, origin: origin), value: main.paceSeconds),
        SessionEffortPoint(x: end(slices, origin: origin), value: main.paceSeconds),
    ]
}

func blockMark(_ main: SessionEffortBlock, slices: [SessionEffortSlice], origin: Double) -> SessionEffortMark {
    SessionEffortMark(
        kind: .block, ordinal: main.ordinal, meters: main.block.distance, from: start(slices, origin: origin), to: end(slices, origin: origin),
        paceSeconds: main.paceSeconds, heartRate: main.block.avgHeartRate
    )
}

private func part(_ slice: SessionEffortSlice, from: Double, to: Double) -> SessionEffortSlice {
    let share = to - from
    return SessionEffortSlice(
        start: slice.start + slice.seconds * from, x: slice.x + slice.seconds * from, seconds: slice.seconds * share,
        distance: slice.distance + slice.meters * from, meters: slice.meters * share, heartRate: slice.heartRate, moving: slice.moving
    )
}
