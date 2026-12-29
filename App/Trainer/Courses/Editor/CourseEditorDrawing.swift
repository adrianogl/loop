import FITReader

struct CourseEditorDrawing {
    private typealias C = CourseEditorConstants

    var taps: [CourseEditorTap] = []
    private(set) var stale: Set<Int> = []

    func index(of id: Int) -> Int? {
        taps.firstIndex { $0.id == id }
    }

    func place(at index: Int) -> Coordinate {
        guard index > 0 else { return taps.dropFirst().first?.leg?.points.first ?? taps[index].point }
        return taps[index].leg?.points.last ?? taps[index].point
    }

    func isStale(_ id: Int) -> Bool {
        stale.contains(id)
    }

    var nextLeg: Int? {
        taps.dropFirst().first { $0.leg == nil || stale.contains($0.id) }?.id
    }

    var fixedStart: Coordinate? {
        taps.lazy.compactMap { $0.closing?.points.last }.first
    }

    func fixedEnd(of index: Int) -> Coordinate? {
        guard index < taps.count - 1 else { return taps[index].closing?.points.first }
        let next = taps[index + 1]
        return stale.contains(next.id) ? nil : next.leg?.points.first
    }

    mutating func store(_ leg: CourseEditorLeg, for id: Int) {
        guard let index = index(of: id) else { return }
        taps[index].leg = leg
        stale.remove(id)
    }

    mutating func removeLast() -> CourseEditorTap? {
        guard let removed = taps.popLast() else { return nil }
        stale.remove(removed.id)
        return removed
    }

    mutating func setFreehand(_ isFreehand: Bool, leg id: Int) {
        guard let index = index(of: id), index > 0, taps[index].isFreehand != isFreehand || taps[index].leg?.isStraight == true else { return }
        taps[index].isClosingFreehand = taps[index].closesFreehand
        taps[index].isFreehand = isFreehand
        stale.insert(id)
    }

    mutating func setClosingFreehand(_ isFreehand: Bool) {
        guard let index = taps.indices.last else { return }
        taps[index].isClosingFreehand = isFreehand
        taps[index].closing = nil
    }

    mutating func move(_ id: Int, to place: Coordinate) -> Bool {
        guard let index = index(of: id) else { return false }
        let neighbors = [index - 1, index + 1].filter(taps.indices.contains)
        guard neighbors.allSatisfy({ CourseEditorGeometry.meters(self.place(at: $0), place) >= C.sameTapMeters }) else { return false }
        let from = index > 0 ? self.place(at: index - 1) : nil
        let to = index < taps.count - 1 ? self.place(at: index + 1) : nil
        taps[index].point = place
        if index == 0 { dropClosings() }
        taps[index].closing = nil
        if let from { reroute(index, from: from, to: place) }
        if let to { reroute(index + 1, from: place, to: to) }
        return true
    }

    mutating func remove(_ id: Int) {
        guard let index = index(of: id) else { return }
        let next = index + 1
        if index == 0, taps.count > 1 {
            taps[next].point = place(at: next)
            taps[next].leg = nil
            stale.remove(taps[next].id)
            dropClosings()
        } else if next < taps.count {
            taps[next].isClosingFreehand = taps[next].closesFreehand
            taps[next].isFreehand = taps[next].isFreehand && taps[index].isFreehand
            reroute(next, from: place(at: index - 1), to: place(at: next))
        }
        taps.remove(at: index)
        stale.remove(id)
    }

    mutating func split(_ id: Int, at place: Coordinate, newId: Int) -> Bool {
        guard let index = index(of: id), index > 0, !stale.contains(id), let leg = taps[index].leg,
              let halves = CourseEditorGeometry.split(leg, at: place) else { return false }
        let point = CourseEditorTap(id: newId, point: halves.first.points[halves.first.points.count - 1], isFreehand: taps[index].isFreehand, leg: halves.first)
        taps[index].leg = halves.second
        taps.insert(point, at: index)
        return true
    }

    mutating func splitClosing(at place: Coordinate, newId: Int) -> Bool {
        guard let last = taps.last, let closing = last.closing, let halves = CourseEditorGeometry.split(closing, at: place) else { return false }
        taps.append(CourseEditorTap(
            id: newId, point: halves.first.points[halves.first.points.count - 1], isFreehand: last.closesFreehand, leg: halves.first, closing: halves.second
        ))
        return true
    }

    private mutating func reroute(_ index: Int, from: Coordinate, to: Coordinate) {
        guard taps[index].leg != nil else { return }
        taps[index].leg = CourseEditorLeg(points: [from, to])
        stale.insert(taps[index].id)
    }

    private mutating func dropClosings() {
        for index in taps.indices { taps[index].closing = nil }
    }
}
